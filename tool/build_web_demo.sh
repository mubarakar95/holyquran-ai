#!/bin/sh
# Builds the app for the demo page of the website, https://www.holyquran.si/demo.
#   sh tool/build_web_demo.sh "<website folder>/public/app"
# Left out: the recitation checker, which runs only on a phone, and the mushaf's
# pages, which are fetched one by one from the app's page server.
set -e
out=${1:?where to put it}
cd "$(dirname "$0")/.."
flutter build web --release --base-href /app/ --pwa-strategy=none --no-web-resources-cdn --no-wasm-dry-run
from=build/web
rm -rf $from/assets/assets/recite $from/assets/assets/tajweed $from/assets/assets/data/qvp \
  $from/assets/assets/data/tajweed-reference.json $from/canvaskit/skwasm* $from/canvaskit/wimp*
find $from -name '*.symbols' -delete
# A browser cannot lend the app its own font, and Flutter would fetch only one weight of Roboto.
kit="$(flutter --version --machine | python3 -c 'import json,sys; print(json.load(sys.stdin)["flutterRoot"])')/bin/cache/artifacts/material_fonts"
python3 - "$kit" $from/assets <<'PY'
import json, shutil, sys
kit, assets = sys.argv[1:]
manifest = json.load(open(f"{assets}/FontManifest.json"))
fonts = []
for name, weight in (("Regular", 400), ("Medium", 500), ("Bold", 700)):
    shutil.copy(f"{kit}/Roboto-{name}.ttf", f"{assets}/fonts/")
    fonts.append({"asset": f"fonts/Roboto-{name}.ttf", "weight": weight})
manifest.append({"family": "Roboto", "fonts": fonts})
json.dump(manifest, open(f"{assets}/FontManifest.json", "w"))
PY
mkdir -p "$out"
rsync -a --delete $from/ "$out/"
du -sh "$out"
