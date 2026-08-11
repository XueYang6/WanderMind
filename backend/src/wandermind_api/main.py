from collections.abc import AsyncIterator
from contextlib import asynccontextmanager

from fastapi import FastAPI
from fastapi.middleware.cors import CORSMiddleware

from wandermind_api.api.router import api_router
from wandermind_api.core.config import Settings, get_settings
from wandermind_api.core.database import Database
from wandermind_api.services.content import seed_content


def create_app(settings: Settings | None = None) -> FastAPI:
    app_settings = settings or get_settings()

    @asynccontextmanager
    async def lifespan(application: FastAPI) -> AsyncIterator[None]:
        database = Database(app_settings.resolved_database_url)
        application.state.database = database
        if app_settings.environment in {"development", "test"}:
            await database.initialize()
        async with database.session_factory() as session:
            await seed_content(session)
        yield
        await database.dispose()

    application = FastAPI(
        title=app_settings.app_name,
        version="0.1.0",
        description="Content and agent API for WanderMind.",
        debug=app_settings.debug,
        lifespan=lifespan,
    )
    application.add_middleware(
        CORSMiddleware,
        allow_origins=app_settings.cors_origins,
        allow_credentials="*" not in app_settings.cors_origins,
        allow_methods=["*"],
        allow_headers=["*"],
    )
    application.include_router(api_router, prefix=app_settings.api_prefix)
    application.dependency_overrides[get_settings] = lambda: app_settings

    @application.get("/", include_in_schema=False)
    async def root() -> dict[str, str]:
        return {"name": app_settings.app_name, "docs": "/docs", "health": "/api/v1/health"}

    return application


app = create_app()
