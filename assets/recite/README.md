# On-device recitation checker

The files here are built, not committed (about 112 MB). Create them with:

    tool/fetch_recite_assets.sh

Needs Node 20 or later.

## Credits

- Listener model `tilawa-v2-full` and engine: [Tilawa](https://github.com/yazinsai/tilawa).
  Model CC BY 4.0, code MIT.
- Quran reference text: [Tanzil](https://tanzil.net), phonemized with quran-transcript (MIT).
- Runtime: ONNX Runtime Web (MIT).
- Tajweed model runtime: LiteRT.js, `@litertjs/core` (Apache 2.0). The tajweed model itself is not here: the app
  downloads it on first use (see `assets/tajweed/` for its licence and notice).
