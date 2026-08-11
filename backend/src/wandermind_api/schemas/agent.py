from pydantic import BaseModel, Field


class AgentStatus(BaseModel):
    configured: bool
    model: str | None


class AgentChatRequest(BaseModel):
    message: str = Field(min_length=1, max_length=8_000)


class AgentChatResponse(BaseModel):
    answer: str
    model: str
