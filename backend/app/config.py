from functools import lru_cache

from pydantic_settings import BaseSettings, SettingsConfigDict


class Settings(BaseSettings):
    """Application settings, env-driven with sane defaults for local dev."""

    database_url: str = "postgresql+asyncpg://fittrack:fittrack@localhost:5432/fittrack"

    # Clerk authentication. `clerk_issuer` is your Frontend API URL, e.g.
    # https://your-app.clerk.accounts.dev (or a production custom domain). The
    # JWKS URL is derived from it. `clerk_authorized_parties` is a comma-separated
    # list of allowed `azp` values (your app's origins); empty disables the check.
    clerk_issuer: str = ""
    clerk_authorized_parties: str = ""

    model_config = SettingsConfigDict(env_file=".env", extra="ignore")

    @property
    def clerk_jwks_url(self) -> str:
        return f"{self.clerk_issuer.rstrip('/')}/.well-known/jwks.json"

    @property
    def authorized_parties_list(self) -> list:
        return [p.strip() for p in self.clerk_authorized_parties.split(",") if p.strip()]


@lru_cache
def get_settings() -> Settings:
    return Settings()
