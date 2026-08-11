from datetime import datetime

from pydantic import BaseModel, ConfigDict, Field

from wandermind_api.models.content import ContentKind, ContentStatus


class ContentCreate(BaseModel):
    title: str = Field(min_length=1, max_length=160)
    slug: str = Field(pattern=r"^[a-z0-9]+(?:-[a-z0-9]+)*$", max_length=180)
    summary: str = Field(min_length=1, max_length=320)
    body: str = Field(min_length=1)
    kind: ContentKind
    status: ContentStatus = ContentStatus.DRAFT
    tags: list[str] = Field(default_factory=list, max_length=12)


class ContentSummary(BaseModel):
    model_config = ConfigDict(from_attributes=True)

    id: int
    title: str
    slug: str
    summary: str
    kind: ContentKind
    status: ContentStatus
    tags: list[str]
    published_at: datetime | None
    created_at: datetime


class ContentDetail(ContentSummary):
    body: str
    updated_at: datetime


class ContentList(BaseModel):
    items: list[ContentSummary]
    total: int
