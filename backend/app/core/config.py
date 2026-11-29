from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", extra="ignore")
    app_name: str = "Arabic Dub AI"
    api_prefix: str = "/v1"
    database_url: str = "postgresql+asyncpg://dub:dub@localhost:5432/arabicdub"
    redis_url: str = "redis://localhost:6379/0"
    storage_dir: str = "./data"
    max_upload_mb: int = 1024
    api_bearer_token: str = ""
    deepgram_api_key: str = ""
    azure_speech_key: str = ""
    azure_speech_region: str = ""
    openai_api_key: str = ""
    mock_ai: bool = True
    allowed_origins: str = "*"


settings = Settings()
