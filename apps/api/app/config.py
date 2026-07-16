# Purpose: load runtime settings exclusively from environment variables.
# Module: apps.api.config
# Public: Settings, get_settings()

from functools import lru_cache

from pydantic import Field
from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=None, extra="ignore")

    app_env: str = Field(default="development", alias="APP_ENV")
    log_level: str = Field(default="INFO", alias="LOG_LEVEL")
    api_port: int = Field(default=8000, alias="API_PORT")
    database_url: str = Field(alias="DATABASE_URL")
    cors_origins_raw: str = Field(default="*", alias="CORS_ORIGINS")

    dashscope_api_key: str | None = Field(default=None, alias="DASHSCOPE_API_KEY")
    dashscope_base_url: str = Field(
        default="https://dashscope.aliyuncs.com/compatible-mode/v1",
        alias="DASHSCOPE_BASE_URL",
    )
    dashscope_model: str = Field(default="qwen-plus", alias="DASHSCOPE_MODEL")
    qianwen_api_key: str | None = Field(default=None, alias="QIANWEN_API_KEY")

    oss_ak: str | None = Field(default=None, alias="OSS_AK")
    oss_sk: str | None = Field(default=None, alias="OSS_SK")
    oss_bucket: str | None = Field(default=None, alias="OSS_BUCKET")
    oss_endpoint: str = Field(
        default="https://oss-cn-hangzhou.aliyuncs.com",
        alias="OSS_ENDPOINT",
    )

    waste_sync_token: str | None = Field(default=None, alias="WASTE_SYNC_TOKEN")

    @property
    def cors_origins(self) -> list[str]:
        raw = self.cors_origins_raw.strip()
        if raw == "*":
            return ["*"]
        return [part.strip() for part in raw.split(",") if part.strip()]


@lru_cache
def get_settings() -> Settings:
    return Settings()
