from fastapi import APIRouter

from wandermind_api.api.routes import agents, content, health

api_router = APIRouter()
api_router.include_router(health.router)
api_router.include_router(content.router)
api_router.include_router(agents.router)
