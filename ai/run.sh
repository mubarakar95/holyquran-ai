#!/bin/sh
# Put your key in ai/.env, then:   sh run.sh
#   sh run.sh eval    score the 30 evaluation questions with your key
#   sh run.sh test    run the tests (no key needed)
set -e
cd "$(dirname "$0")"
command -v uv >/dev/null || { echo "Install uv first: https://docs.astral.sh/uv/"; exit 1; }
[ -f .env ] || cp .env.example .env
[ -f data/en.pickthall.json ] && [ -f data/ml.karakunnu.json ] || uv run python scripts/fetch_translations.py
case "${1:-serve}" in
  test) exec uv run pytest -q ;;
esac
grep -qE '^GEMINI_API_KEY=.+' .env || [ -n "$GEMINI_API_KEY" ] || { echo "Add GEMINI_API_KEY to ai/.env"; exit 1; }
case "${1:-serve}" in
  eval) exec uv run python -m quran_ai.evaluate ;;
  index) exec uv run python -m quran_ai.vectors ;;
  serve)
    # Listens on this computer only, so using your key for local calls is safe.
    echo "Service on http://127.0.0.1:8000  (API docs: /docs)"
    USE_SERVER_KEY=true exec uv run uvicorn --factory quran_ai.api:create_app --host 127.0.0.1 --port 8000 ;;
  *) echo "Usage: sh run.sh [serve|test|eval|index]"; exit 1 ;;
esac
