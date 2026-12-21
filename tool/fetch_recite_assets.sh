#!/bin/sh
# Builds the on-device recitation checker into assets/recite/. The app runs
# without it, but the Recite button then says the checker is not installed.
set -eu
cd "$(dirname "$0")/recite"

npm ci --no-fund --no-audit
node build.mjs

out=../../assets/recite
model="$out/model.onnx"
url=https://github.com/yazinsai/tilawa/releases/download/models-v2/tilawa-v2-full-c16-l128-int8-1.onnx
sha=755f72bd74d7a1867823ad1a5849c04439454a0fbf571713a49168a01c157f8a

matches() { echo "$sha  $1" | shasum -a 256 -c - >/dev/null 2>&1; }

if ! matches "$model"; then
  curl -fL -o "$model.part" "$url"
  matches "$model.part" || { echo "Model checksum mismatch" >&2; exit 1; }
  mv "$model.part" "$model"
fi
echo "Recitation checker ready."
