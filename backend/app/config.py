"""Fail-closed configuration for the isolated mochi-fit-sleep backend."""

from __future__ import annotations

from urllib.parse import quote_plus

from pydantic import Field, SecretStr, model_validator
from pydantic_settings import BaseSettings, SettingsConfigDict
from sqlalchemy.engine import make_url

FORBIDDEN_DB_NAMES = frozenset(
    {"mysql", "sys", "information_schema", "performance_schema"}
)
ALLOWED_ENVS = frozenset({"local", "test", "ci"})


class Settings(BaseSettings):
    """Application, isolated database, and fail-closed auth channel settings."""

    model_config = SettingsConfigDict(
        env_prefix="MOCHI_",
        extra="forbid",
        case_sensitive=False,
    )

    env: str = Field(default="local")
    log_level: str = Field(default="INFO")

    database_url: SecretStr | None = Field(default=None)
    db_host: str | None = Field(default=None)
    db_port: int = Field(default=3306, ge=1, le=65535)
    db_user: str | None = Field(default=None)
    db_password: SecretStr | None = Field(default=None)
    db_name: str | None = Field(default=None)

    db_pool_size: int = Field(default=2, ge=1, le=10)
    db_max_overflow: int = Field(default=2, ge=0, le=10)
    db_pool_timeout: int = Field(default=5, ge=1, le=60)
    db_pool_recycle: int = Field(default=1800, ge=60, le=86400)
    db_connect_timeout: int = Field(default=5, ge=1, le=30)

    # GI+GC fail-closed auth switches: all channels default to disabled.
    auth_password_enabled: bool = Field(default=False)
    auth_wechat_enabled: bool = Field(default=False)
    auth_apple_enabled: bool = Field(default=False)
    email_delivery_enabled: bool = Field(default=False)

    # Optional provider configuration; channel flags still control all access.
    wechat_app_id: str = ""
    wechat_app_secret: SecretStr | None = None
    apple_client_id: str = ""
    smtp_host: str = ""
    smtp_port: int = Field(default=465, ge=1, le=65535)
    smtp_username: str = ""
    smtp_password: SecretStr | None = None
    smtp_sender: str = ""

    # Q02 configurable policy version and deletion SLA (business days in Asia/Shanghai).
    current_policy_version: str = Field(default="draft-v0.1-isolated", min_length=1, max_length=32)
    deletion_sla_business_days: int = Field(default=15, ge=1, le=90)
    deletion_status_token_ttl_seconds: int = Field(default=30 * 24 * 3600, ge=60, le=180 * 24 * 3600)

    # Session, anti-brute-force, and one-time token lifetimes.
    session_ttl_seconds: int = Field(default=7 * 24 * 3600, ge=60, le=90 * 24 * 3600)
    challenge_ttl_seconds: int = Field(default=180, ge=30, le=900)
    reset_token_ttl_seconds: int = Field(default=900, ge=60, le=7200)
    email_verify_token_ttl_seconds: int = Field(default=24 * 3600, ge=60, le=7 * 24 * 3600)
    login_max_failures: int = Field(default=5, ge=2, le=20)
    login_lockout_seconds: int = Field(default=900, ge=30, le=24 * 3600)

    # Optional Argon2id cost overrides (kept strong by default; tests may lower via explicit config).
    argon2_time_cost: int = Field(default=2, ge=1, le=10)
    argon2_memory_cost_kib: int = Field(default=19456, ge=8192, le=262144)
    argon2_parallelism: int = Field(default=1, ge=1, le=8)

    # APP-11 activity validation and transient lock retry settings.
    allowed_sleep_track_ids: tuple[str, ...] = Field(default=("rain_purr_v1",))
    max_future_clock_skew_ms: int = Field(default=300_000, ge=0, le=3_600_000)
    db_deadlock_max_retries: int = Field(default=3, ge=1, le=10)

    @model_validator(mode="after")
    def _validate_isolated_configuration(self) -> "Settings":
        normalized_env = self.env.strip().lower()
        if normalized_env not in ALLOWED_ENVS:
            raise ValueError(
                f"MOCHI_ENV={self.env!r} is rejected; isolated backend only permits {sorted(ALLOWED_ENVS)}"
            )
        self.env = normalized_env
        self.current_policy_version = self.current_policy_version.strip()
        if not self.current_policy_version:
            raise ValueError("MOCHI_CURRENT_POLICY_VERSION must not be blank")
        cleaned_tracks = tuple(
            dict.fromkeys(t.strip() for t in self.allowed_sleep_track_ids if t and t.strip())
        )
        if not cleaned_tracks:
            raise ValueError("MOCHI_ALLOWED_SLEEP_TRACK_IDS must contain at least one trackId")
        self.allowed_sleep_track_ids = cleaned_tracks

        if self.database_url is not None:
            raw_url = self.database_url.get_secret_value().strip()
            if not raw_url:
                raise ValueError("MOCHI_DATABASE_URL must not be empty")
            parsed = make_url(raw_url)
            if parsed.drivername != "mysql+pymysql":
                raise ValueError("Only mysql+pymysql driver is allowed")
            if not parsed.host or not parsed.username or not parsed.password:
                raise ValueError("MOCHI_DATABASE_URL must include host, user, and password")
            db_name = (parsed.database or "").strip()
            self._validate_db_name(db_name)
            return self

        missing = [
            name
            for name, val in (
                ("MOCHI_DB_HOST", self.db_host),
                ("MOCHI_DB_USER", self.db_user),
                (
                    "MOCHI_DB_PASSWORD",
                    self.db_password.get_secret_value() if self.db_password else None,
                ),
                ("MOCHI_DB_NAME", self.db_name),
            )
            if not val or not val.strip()
        ]
        if missing:
            raise ValueError(
                f"Missing required isolated database settings: {', '.join(missing)}"
            )

        self._validate_db_name(self.db_name.strip())
        return self

    @staticmethod
    def _validate_db_name(db_name: str) -> None:
        lowered = db_name.lower()
        if not lowered or lowered in FORBIDDEN_DB_NAMES:
            raise ValueError(f"Database name {db_name!r} is forbidden")
        if "prod" in lowered:
            raise ValueError(f"Production-like database name {db_name!r} is rejected")

    def build_sqlalchemy_url(self) -> str:
        """Build the SQLAlchemy MySQL URL. Keep return value out of logs."""
        if self.database_url is not None:
            return self.database_url.get_secret_value().strip()
        assert self.db_host and self.db_user and self.db_password and self.db_name
        user = quote_plus(self.db_user.strip())
        password = quote_plus(self.db_password.get_secret_value())
        host = self.db_host.strip()
        name = self.db_name.strip()
        return f"mysql+pymysql://{user}:{password}@{host}:{self.db_port}/{name}?charset=utf8mb4"

    def safe_dsn(self) -> str:
        """Return a redacted DSN suitable for diagnostics."""
        parsed = make_url(self.build_sqlalchemy_url())
        return parsed.render_as_string(hide_password=True)

    def secret_values(self) -> tuple[str, ...]:
        """Return sensitive credential strings for log redaction."""
        values = [
            secret.get_secret_value()
            for secret in (self.wechat_app_secret, self.smtp_password)
            if secret is not None
        ]
        if self.db_password is not None:
            values.append(self.db_password.get_secret_value())
        if self.database_url is not None:
            parsed = make_url(self.database_url.get_secret_value())
            if parsed.password:
                values.append(parsed.password)
        return tuple(v for v in values if v)

    def __repr__(self) -> str:
        return (
            f"Settings(env={self.env!r}, dsn={self.safe_dsn()!r}, "
            f"pool_size={self.db_pool_size}, max_overflow={self.db_max_overflow}, "
            f"auth_pw={self.auth_password_enabled}, auth_wx={self.auth_wechat_enabled}, "
            f"auth_apple={self.auth_apple_enabled}, email={self.email_delivery_enabled})"
        )
