from typing import Annotated

from fastapi import APIRouter, Depends, HTTPException, status

from wandermind_api.core.config import Settings, get_settings
from wandermind_api.schemas.agent import AgentChatRequest, AgentChatResponse, AgentStatus
from wandermind_api.services.agent import run_agent

router = APIRouter(prefix="/agents", tags=["agents"])


@router.get("/status", response_model=AgentStatus)
async def agent_status(settings: Annotated[Settings, Depends(get_settings)]) -> AgentStatus:
    return AgentStatus(configured=bool(settings.llm_model), model=settings.llm_model)


@router.post("/chat", response_model=AgentChatResponse)
async def chat_with_agent(
    payload: AgentChatRequest,
    settings: Annotated[Settings, Depends(get_settings)],
) -> AgentChatResponse:
    if not settings.llm_model:
        raise HTTPException(
            status_code=status.HTTP_503_SERVICE_UNAVAILABLE,
            detail="Agent is not configured. Set LLM_MODEL and the provider API key.",
        )

    try:
        answer = await run_agent(payload.message, settings.llm_model)
    except Exception as error:
        raise HTTPException(
            status_code=status.HTTP_502_BAD_GATEWAY,
            detail="The model provider request failed.",
        ) from error
    return AgentChatResponse(answer=answer, model=settings.llm_model)
