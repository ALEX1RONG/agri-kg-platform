# Purpose: env config for Task Center / flow API.
# Module: apps.task-center.api
# Public: settings

from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=None, extra="ignore")

    bind_host: str = "0.0.0.0"
    api_port: int = 8091
    postgres_host: str
    postgres_port: int = 5432
    postgres_user: str
    postgres_password: str
    postgres_db: str
    cors_origins: str = "*"


settings = Settings()
