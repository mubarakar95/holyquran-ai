// Runs the Quran Muaalem phoneme model (obadx/muaalem-fastconformer-base-v1,
// QML 1.0) on 16 kHz audio as it arrives, and returns the sounds it heard in
// quran-transcript's phonetic alphabet. The app compares them with the
// expected sounds in Dart.
//
// The model is streaming: a log-mel processor turns each 0.535 s of audio into
// 55 mel frames, and the encoder takes 57 frames at a time (5 carried over, 52
// new) with caches kept between calls. Constants follow the model card's
// LITERT_STREAMING.md.
import { loadLiteRt, loadAndCompile, Tensor } from "@litertjs/core";

const HOP = 160;
const FRONT_PAD = 120;
const CHUNK = 8560; // audio samples per processor call
const STRIDE = 8320; // CHUNK less 240 samples of overlap
const PROCESSOR_SAMPLES = CHUNK + FRONT_PAD;
const PROCESSOR_FRAMES = 55;
const MELS = 80;
const FIRST_FRAMES = 49;
const STEP_FRAMES = 52;
const OVERLAP_FRAMES = 5;
const MODEL_FRAMES = 57;
const WARMUP_FRAMES = MODEL_FRAMES - FIRST_FRAMES;
const PHONEMES_OUTPUT = 4; // outputs follow the levels in alphabetical order

const preEncodeLength = (frames) => Math.floor((Math.floor(frames / 2) + 1) / 2) + 1;

let runtime = null;

/// Loads the runtime and both models. `files` maps names to URLs or bytes.
export async function loadMuaalem({ wasm, processor, model, vocab }) {
  runtime ??= loadLiteRt(wasm);
  await runtime;
  const [proc, asr] = await Promise.all([
    loadAndCompile(processor, { accelerator: "wasm" }),
    loadAndCompile(model, { accelerator: "wasm" }),
  ]);
  const letters = [];
  for (const [letter, id] of Object.entries(vocab.phonemes)) letters[id] = letter;
  return { processor: proc, model: asr, letters, inputs: asr.getInputDetails() };
}

/// One take. `push` audio as it comes; `finish` returns the sounds heard.
export function startTake(muaalem) {
  const { processor, model, letters, inputs } = muaalem;
  let audio = new Float32Array(0);
  let audioOffset = 0; // samples dropped from the front of `audio`
  let length = 0; // all samples pushed
  let chunksDone = 0;
  const frames = []; // mel frames, each Float32Array(80)
  let steps = 0;
  let caches = inputs.slice(1).map((d) => {
    const size = d.shape.reduce((a, b) => a * b, 1);
    return new Tensor(d.dtype === "int32" ? new Int32Array(size) : new Float32Array(size), Array.from(d.shape));
  });
  const ids = [];
  let work = Promise.resolve();
  let failed = null;

  async function runProcessor(index, last) {
    const start = index * STRIDE - audioOffset;
    const buffer = new Float32Array(PROCESSOR_SAMPLES);
    buffer.set(audio.subarray(Math.max(0, start), Math.min(audio.length, start + CHUNK)), FRONT_PAD);
    const input = new Tensor(buffer, [1, PROCESSOR_SAMPLES]);
    const size = new Tensor(new Int32Array([PROCESSOR_SAMPLES]), [1]);
    const outs = await processor.run([input, size]);
    const mel = outs[0].toTypedArray();
    const from = index === 0 ? 0 : 2;
    const to = last ? PROCESSOR_FRAMES : PROCESSOR_FRAMES - 1;
    for (let t = from; t < to; t++) {
      const frame = new Float32Array(MELS);
      for (let b = 0; b < MELS; b++) frame[b] = mel[b * PROCESSOR_FRAMES + t];
      frames.push(frame);
    }
    for (const t of [input, size, ...outs]) t.delete();
    // Keep only the audio the next chunk still needs.
    const keep = (index + 1) * STRIDE - audioOffset;
    if (keep > 0) {
      audio = audio.slice(keep);
      audioOffset += keep;
    }
  }

  async function runModel() {
    const mel = new Float32Array(MELS * MODEL_FRAMES);
    const first = steps === 0 ? 0 : FIRST_FRAMES - OVERLAP_FRAMES + STEP_FRAMES * (steps - 1);
    const pad = steps === 0 ? WARMUP_FRAMES : 0;
    for (let t = pad; t < MODEL_FRAMES; t++) {
      const frame = frames[first + t - pad];
      if (!frame) continue;
      for (let b = 0; b < MELS; b++) mel[b * MODEL_FRAMES + t] = frame[b];
    }
    const input = new Tensor(mel, [1, MELS, MODEL_FRAMES]);
    const outs = await model.run([input, ...caches]);
    const logits = outs[PHONEMES_OUTPUT].toTypedArray();
    const vocab = letters.length;
    for (let f = 0; f < logits.length / vocab; f++) {
      let best = 0;
      for (let v = 1; v < vocab; v++) if (logits[f * vocab + v] > logits[f * vocab + best]) best = v;
      ids.push(best);
    }
    const next = outs.slice(outs.length - caches.length);
    for (const t of [input, ...caches, ...outs.slice(0, outs.length - caches.length)]) t.delete();
    caches = next;
    steps++;
  }

  const framesFor = (step) => FIRST_FRAMES + STEP_FRAMES * step;

  async function catchUp() {
    while ((chunksDone * STRIDE + CHUNK) <= length) await runProcessor(chunksDone++, false);
    while (frames.length >= framesFor(steps)) await runModel();
  }

  return {
    push(samples) {
      const joined = new Float32Array(audio.length + samples.length);
      joined.set(audio);
      joined.set(samples, audio.length);
      audio = joined;
      length += samples.length;
      work = work.then(catchUp).catch((error) => { failed ??= error; });
    },

    /// Seconds of audio not yet through the model.
    behind() {
      return Math.max(0, length / 16000 - (steps * STEP_FRAMES * HOP) / 16000);
    },

    async finish() {
      await work;
      if (failed) throw failed;
      const chunks = Math.max(1, Math.floor((length - CHUNK) / STRIDE) + 2);
      while (chunksDone < chunks) await runProcessor(chunksDone, ++chunksDone === chunks);
      const total = Math.floor((length + FRONT_PAD) / HOP) + 1;
      frames.length = Math.min(frames.length, total);
      while (framesFor(steps - 1) < total) await runModel();
      for (const t of caches) t.delete();
      let heard = "";
      let previous = -1;
      for (const id of ids.slice(0, preEncodeLength(total))) {
        if (id !== previous && id > 1) heard += letters[id] ?? "";
        previous = id;
      }
      return heard;
    },
  };
}
