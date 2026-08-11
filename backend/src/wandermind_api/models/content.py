from datetime import UTC, datetime
from enum import StrEnum

from sqlalchemy import JSON, DateTime, String, Text
from sqlalchemy import Enum as SqlEnum
from sqlalchemy.orm import Mapped, mapped_column

from wandermind_api.models.base import Base


class ContentKind(StrEnum):
    BLOG = "blog"
    KNOWLEDGE = "knowledge"
    LEARNING = "learning"


class ContentStatus(StrEnum):
    DRAFT = "draft"
    PUBLISHED = "published"


def now_utc() -> datetime:
    return datetime.now(UTC)


class ContentItem(Base):
    __tablename__ = "content_items"

    id: Mapped[int] = mapped_column(primary_key=True)
    title: Mapped[str] = mapped_column(String(160))
    slug: Mapped[str] = mapped_column(String(180), unique=True, index=True)
    summary: Mapped[str] = mapped_column(String(320))
    body: Mapped[str] = mapped_column(Text)
    kind: Mapped[ContentKind] = mapped_column(
        SqlEnum(ContentKind, native_enum=False, length=32), index=True
    )
    status: Mapped[ContentStatus] = mapped_column(
        SqlEnum(ContentStatus, native_enum=False, length=32),
        default=ContentStatus.DRAFT,
        index=True,
    )
    tags: Mapped[list[str]] = mapped_column(JSON, default=list)
    published_at: Mapped[datetime | None] = mapped_column(DateTime(timezone=True), nullable=True)
    created_at: Mapped[datetime] = mapped_column(DateTime(timezone=True), default=now_utc)
    updated_at: Mapped[datetime] = mapped_column(
        DateTime(timezone=True), default=now_utc, onupdate=now_utc
    )
