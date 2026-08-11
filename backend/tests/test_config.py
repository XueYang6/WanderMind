from sqlalchemy.engine import URL

from wandermind_api.core.config import Settings


def test_postgres_url_is_built_from_separate_credentials() -> None:
    settings = Settings(
        _env_file=None,
        database_url=None,
        postgres_host="postgres",
        postgres_port=5432,
        postgres_db="wander",
        postgres_user="user",
        postgres_password="p@ss/word",
    )

    url = settings.resolved_database_url

    assert isinstance(url, URL)
    assert url.drivername == "postgresql+asyncpg"
    assert url.host == "postgres"
    assert url.password == "p@ss/word"


def test_empty_cors_origins_allows_every_origin() -> None:
    settings = Settings(_env_file=None, cors_origins="")

    assert settings.cors_origins == ["*"]


def test_cors_origins_accepts_a_json_list() -> None:
    settings = Settings(
        _env_file=None,
        cors_origins='["https://wandermind.example.com", "https://admin.example.com"]',
    )

    assert settings.cors_origins == [
        "https://wandermind.example.com",
        "https://admin.example.com",
    ]
