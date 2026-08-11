from typing import Annotated

from fastapi import APIRouter, Depends, HTTPException, Query, status
from sqlalchemy import func, select
from sqlalchemy.exc import IntegrityError
from sqlalchemy.ext.asyncio import AsyncSession

from wandermind_api.core.database import get_session
from wandermind_api.models import ContentItem, ContentKind, ContentStatus
from wandermind_api.schemas.content import (
    ContentCreate,
    ContentDetail,
    ContentList,
    ContentSummary,
)

router = APIRouter(prefix="/content", tags=["content"])


@router.get("", response_model=ContentList)
async def list_content(
    session: Annotated[AsyncSession, Depends(get_session)],
    kind: ContentKind | None = None,
    include_drafts: bool = False,
    limit: Annotated[int, Query(ge=1, le=100)] = 20,
    offset: Annotated[int, Query(ge=0)] = 0,
) -> ContentList:
    filters = []
    if kind is not None:
        filters.append(ContentItem.kind == kind)
    if not include_drafts:
        filters.append(ContentItem.status == ContentStatus.PUBLISHED)

    query = (
        select(ContentItem)
        .where(*filters)
        .order_by(ContentItem.published_at.desc(), ContentItem.created_at.desc())
        .limit(limit)
        .offset(offset)
    )
    count_query = select(func.count()).select_from(ContentItem).where(*filters)
    items = (await session.scalars(query)).all()
    total = await session.scalar(count_query)
    return ContentList(
        items=[ContentSummary.model_validate(item) for item in items],
        total=total or 0,
    )


@router.get("/{slug}", response_model=ContentDetail)
async def get_content(
    slug: str,
    session: Annotated[AsyncSession, Depends(get_session)],
) -> ContentItem:
    item = await session.scalar(select(ContentItem).where(ContentItem.slug == slug))
    if item is None:
        raise HTTPException(status_code=status.HTTP_404_NOT_FOUND, detail="Content not found")
    return item


@router.post("", response_model=ContentDetail, status_code=status.HTTP_201_CREATED)
async def create_content(
    payload: ContentCreate,
    session: Annotated[AsyncSession, Depends(get_session)],
) -> ContentItem:
    item = ContentItem(**payload.model_dump())
    session.add(item)
    try:
        await session.commit()
    except IntegrityError as error:
        await session.rollback()
        raise HTTPException(
            status_code=status.HTTP_409_CONFLICT,
            detail="Slug already exists",
        ) from error
    await session.refresh(item)
    return item
