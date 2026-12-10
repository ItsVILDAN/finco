from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_file=".env", extra="ignore")

    database_url: str = "postgresql+asyncpg://postgres:postgres@localhost:5432/finco"
    jwt_secret: str = "change-me"
    jwt_algorithm: str = "HS256"
    access_token_minutes: int = 15
    refresh_token_days: int = 30

    # AI assistant (server-side only; never sent to the mobile app, never logged)
    gemini_api_key: str | None = None
    gemini_model: str = "gemini-2.5-flash"

    # Statement import
    max_upload_mb: int = 10
    import_preview_ttl_minutes: int = 60 * 24

    # Comma-separated list, "*" = allow all (dev)
    cors_origins: str = "*"

    @property
    def cors_origin_list(self) -> list[str]:
        return [o.strip() for o in self.cors_origins.split(",") if o.strip()]


settings = Settings()
