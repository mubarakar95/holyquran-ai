# Build from the repository root:  docker build -f ai/Dockerfile -t holyquran-ai-service .
# The image contains the downloaded translations, so don't publish it publicly.
FROM python:3.12-slim
COPY --from=ghcr.io/astral-sh/uv:0.13 /uv /usr/local/bin/uv
WORKDIR /app
COPY ai/pyproject.toml ai/uv.lock ./
RUN uv sync --locked --no-dev --no-install-project
COPY ai/src ./src
COPY ai/scripts ./scripts
RUN uv sync --locked --no-dev && .venv/bin/python scripts/fetch_translations.py
COPY assets/data/quran-text.json ./quran-text.json
ENV ARABIC_FILE=/app/quran-text.json
USER nobody
EXPOSE 8000
CMD [".venv/bin/uvicorn", "--factory", "quran_ai.api:create_app", "--host", "0.0.0.0", "--port", "8000"]
