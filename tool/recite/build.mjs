import { build } from "esbuild";
import { copyFile, mkdir } from "node:fs/promises";

const out = "../../assets/recite";
await mkdir(out, { recursive: true });

await build({
  entryPoints: ["bridge.js"],
  bundle: true,
  format: "esm",
  platform: "browser",
  target: "safari16.4",
  minify: true,
  legalComments: "inline",
  // The WASM-only runtime: half the size, and the WebGPU one can't run these models.
  alias: { "onnxruntime-web/all": "onnxruntime-web/wasm" },
  outfile: `${out}/recite.js`,
});

await copyFile("index.html", `${out}/index.html`);
for (const file of ["ort-wasm-simd-threaded.wasm", "ort-wasm-simd-threaded.mjs"]) {
  await copyFile(`node_modules/onnxruntime-web/dist/${file}`, `${out}/${file}`);
}
