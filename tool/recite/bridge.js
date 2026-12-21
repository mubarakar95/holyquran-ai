// Runs the Tilawa recitation checker inside a hidden web view. Dart sends
// microphone audio in; word positions and mistakes go back out.
import { createTilawa } from "@tilawa/core/web";
import reference from "@tilawa/core/assets/ref-v3.json" with { type: "json" };
import { loadMuaalem, startTake } from "./muaalem.js";

const post = (message) => window.Recite.postMessage(JSON.stringify(message));

// The model is already on the device, so nothing needs caching.
const noStorage = {
  get: async () => null,
  put: async () => {},
  delete: async () => {},
  keys: async () => [],
};

// Each ayah's words as the checker spells them in sound, to size a skipped span.
const sounds = reference.ayahs.map((ayah) => ({ surah: ayah.s, ayah: ayah.a, words: ayah.p.split("|") }));
const ayahIndex = new Map(sounds.map((ayah, i) => [`${ayah.surah}:${ayah.ayah}`, i]));

// A mistake names its first word only. `expected` spells all of them, so walk
// forward from there until it is used up.
function lastWord(from, expected) {
  let rest = (expected ?? "").replaceAll("|", "");
  let end = from;
  let word = from.word - 1;
  for (let i = ayahIndex.get(`${from.surah}:${from.ayah}`) ?? sounds.length; rest && i < sounds.length; i++, word = 0) {
    const { surah, ayah, words } = sounds[i];
    for (; rest && word < words.length; word++) {
      if (!rest.startsWith(words[word])) return end;
      rest = rest.slice(words[word].length);
      end = { surah, ayah, word: word + 1 };
    }
  }
  return end;
}

let tilawa = null;
let loading = null;
let session = null;
let sessionId = 0;

function load() {
  loading ??= createTilawa({
    tier: "full",
    assetBase: `${location.origin}/`,
    wasmPaths: `${location.origin}/`,
    storage: noStorage,
    reference,
  }).then((t) => {
    tilawa = t;
    post({ type: "ready", backend: t.model.backend });
  }).catch((error) => {
    loading = null;
    post({ type: "error", message: String(error?.message ?? error) });
  });
  return loading;
}

function forward(id, event) {
  if (id !== sessionId) return;
  if (event.type === "position") {
    post({
      type: "position",
      state: event.state,
      expected: event.expected,
      heard: event.observed[0]?.word ?? null,
    });
  } else if (event.type === "checker" && (event.state !== "suspected" || event.due)) {
    post({
      type: "mistake",
      id: event.id,
      state: event.state,
      kind: event.errorClass,
      location: event.location,
      end: lastWord(event.location, event.expected),
    });
  }
}

// Tajweed: the Quran Muaalem model listens to the same audio, when the app
// has downloaded it. It loads once, alongside the word checker, and a take's
// audio waits in `early` until it is ready.
let muaalem = null;
let muaalemLoading = null;
let take = null;
let early = null;

function loadTajweed() {
  muaalemLoading ??= (async () => {
    const started = performance.now();
    const vocab = await (await fetch(`${location.origin}/vocab.json`)).json();
    muaalem = await loadMuaalem({
      wasm: `${location.origin}/`,
      processor: `${location.origin}/muaalem/processor.tflite`,
      model: `${location.origin}/muaalem/model.tflite`,
      vocab,
    });
    console.log(`Tajweed model ready in ${Math.round(performance.now() - started)} ms`);
  })().catch((error) => {
    muaalemLoading = null;
    post({ type: "tajweed", error: String(error?.message ?? error) });
  });
  return muaalemLoading;
}

function beginTajweed(id) {
  take = null;
  early = [];
  loadTajweed().then(() => {
    if (id !== sessionId || !early) return;
    if (!muaalem) return void (early = null);
    take = startTake(muaalem);
    for (const samples of early) take.push(samples);
    early = null;
  });
}

async function finishTajweed(id) {
  await muaalemLoading;
  if (id !== sessionId) return;
  if (!take) return post({ type: "tajweed", error: "The tajweed model did not load." });
  try {
    const started = performance.now();
    const heard = await take.finish();
    console.log(`Tajweed take finished ${Math.round(performance.now() - started)} ms after stop`);
    post({ type: "tajweed", heard });
  } catch (error) {
    post({ type: "tajweed", error: String(error?.message ?? error) });
  }
  take = null;
}

async function start(surah, fromAyah, toAyah, tajweed = false) {
  await load();
  if (!tilawa) return;
  session?.dispose();
  const id = ++sessionId;
  take = null;
  early = null;
  if (tajweed) beginTajweed(id);
  session = tilawa.startMemorization({ surah, fromAyah, toAyah }, { confirm: { after: "next-word" } });
  session.subscribe((event) => forward(id, event));
  post({ type: "listening" });
}

// 16 kHz mono, 16-bit little-endian, base64.
function push(base64) {
  if (!session || session.state !== "active") return;
  const bytes = Uint8Array.from(atob(base64), (c) => c.charCodeAt(0));
  const pcm = new Int16Array(bytes.buffer, 0, bytes.length >> 1);
  const samples = new Float32Array(pcm.length);
  for (let i = 0; i < pcm.length; i++) samples[i] = pcm[i] / 32768;
  if (take) take.push(samples);
  else early?.push(samples);
  session.pushAudio(samples, 16000).catch((error) => post({ type: "error", message: String(error) }));
}

async function stop() {
  if (!session) return post({ type: "done", mistakes: [] });
  const ending = session;
  const tajweed = take || early ? finishTajweed(sessionId) : null;
  await ending.end();
  post({
    type: "done",
    mistakes: ending.mistakes().map((m) => ({
      id: m.id,
      kind: m.errorClass,
      location: m.location,
      end: lastWord(m.location, m.expected),
    })),
  });
  await tajweed;
}

window.recite = { load, start, push, stop, loadTajweed };
post({ type: "loaded" });
