import json
from functools import lru_cache
from pathlib import Path
from typing import Annotated, Any

from pydantic import SecretStr, field_validator
from pydantic_settings import BaseSettings, NoDecode, SettingsConfigDict
from sqlalchemy.engine import URL

BACKEND_ROOT = Path(__file__).resolve().parents[3]
PROJECT_ROOT = BACKEND_ROOT.parent


class Settings(BaseSettings):
    app_name: str = "WanderMind API"
    environment: str = "development"
    debug: bool = False
    api_prefix: str = "/api/v1"
    database_url: str | None = None
    postgres_host: str = "localhost"
    postgres_port: int = 5432
    postgres_db: str = "wandermind"
    postgres_user: str = "wandermind"
    postgres_password: str = "wandermind"
    cors_origins: Annotated[list[str], NoDecode] = ["*"]
    cos_region: str | None = None
    cos_bucket: str | None = None
    cos_public_base_url: str | None = None
    cos_secret_id: SecretStr | None = None
    cos_secret_key: SecretStr | None = None
    llm_model: str | None = None

    model_config = SettingsConfigDict(
        env_file=PROJECT_ROOT / ".env",
        env_file_encoding="utf-8",
        extra="ignore",
    )

    @field_validator("cors_origins", mode="before")
    @classmethod
    def parse_cors_origins(cls, value: Any) -> list[str]:
        """Treat an unset or empty CORS configuration as allowing every origin."""
        if value is None:
            return ["*"]

        if isinstance(value, list):
            origins = [str(origin).strip() for origin in value if str(origin).strip()]
            return origins or ["*"]

        if isinstance(value, str):
            raw_value = value.strip()
            if not raw_value or raw_value == "*":
                return ["*"]

            try:
                parsed_value = json.loads(raw_value)
            except json.JSONDecodeError:
                origins = [origin.strip() for origin in raw_value.split(",") if origin.strip()]
                return origins or ["*"]

            if isinstance(parsed_value, str):
                return [parsed_value.strip()] if parsed_value.strip() else ["*"]
            if isinstance(parsed_value, list):
                origins = [
                    str(origin).strip() for origin in parsed_value if str(origin).strip()
                ]
                return origins or ["*"]

        raise ValueError("CORS_ORIGINS must be empty, '*', a JSON list, or a comma-separated list")

    @property
    def resolved_database_url(self) -> str | URL:
        if self.database_url:
            return self.database_url
        return URL.create(
            drivername="postgresql+asyncpg",
            username=self.postgres_user,
            password=self.postgres_password,
            host=self.postgres_host,
            port=self.postgres_port,
            database=self.postgres_db,
        )


@lru_cache
def get_settings() -> Settings:
    return Settings()
