from pathlib import Path

from pydantic_settings import BaseSettings, SettingsConfigDict

ROOT = Path(__file__).resolve().parents[2]  # the ai/ folder


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=ROOT / ".env", extra="ignore")

    gemini_api_key: str = ""
    # Use the key above for callers who send none. Only safe when the server is
    # reachable by its owner alone, so it is off unless run.sh turns it on.
    use_server_key: bool = False
    # Tried in order when one is busy or out of quota.
    gemini_models: str = "gemini-3.8-flash,gemini-3.7-flash,gemini-3.5-flash,gemini-3.1-flash-lite,gemini-3.5-flash-lite"
    embedding_model: str = "gemini-embedding-001"
    # Optional PostgreSQL with pgvector. Without it, search is by keywords only.
    database_url: str = ""
    requests_per_minute: int = 20
    data_dir: Path = ROOT / "data"
    arabic_file: Path = ROOT.parent / "assets" / "data" / "quran-text.json"

    @property
    def models(self) -> list[str]:
        return [m.strip() for m in self.gemini_models.split(",") if m.strip()]
