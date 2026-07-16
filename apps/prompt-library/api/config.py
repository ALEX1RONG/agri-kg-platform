# Purpose: env config for Prompt Library API (host/port/db — no hardcoding).
# Module: apps.prompt-library.api
# Public: settings

from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=None, extra="ignore")

    bind_host: str = "0.0.0.0"
    api_port: int = 8090
    postgres_host: str
    postgres_port: int = 5432
    postgres_user: str
    postgres_password: str
    postgres_db: str
    cors_origins: str = "*"


settings = Settings()
