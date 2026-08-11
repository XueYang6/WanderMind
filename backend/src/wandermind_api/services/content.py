from datetime import UTC, datetime

from sqlalchemy import func, select
from sqlalchemy.ext.asyncio import AsyncSession

from wandermind_api.models import ContentItem, ContentKind, ContentStatus

SEED_CONTENT = [
    dict(
        title="为什么建立 WanderMind",
        slug="why-wandermind",
        summary="把零散的学习、思考与实验连接成一张可持续生长的知识网络。",
        body="""# 为什么建立 WanderMind

知识并不只存在于完成的文章里，也存在于每天的疑问、尝试和失败中。

WanderMind 将用于记录我们的学习轨迹、整理长期知识、发表博客，并承载可以调用工具的
个人 Agent。这里的内容会从粗糙的学习记录逐步生长为知识笔记，最终沉淀为可以分享的文章。""",
        kind=ContentKind.BLOG,
        status=ContentStatus.PUBLISHED,
        tags=["WanderMind", "写作"],
        published_at=datetime(2026, 8, 11, tzinfo=UTC),
    ),
    dict(
        title="FastAPI 与异步请求生命周期",
        slug="fastapi-async-lifecycle",
        summary="理解 lifespan、依赖注入和异步数据库会话如何协同工作。",
        body="""# FastAPI 与异步请求生命周期

应用在 lifespan 阶段初始化共享资源，在请求依赖中创建短生命周期的数据库会话，
并在应用关闭时释放连接池。

这种边界让业务代码更容易测试，也为未来切换 PostgreSQL 留出了空间。""",
        kind=ContentKind.KNOWLEDGE,
        status=ContentStatus.PUBLISHED,
        tags=["FastAPI", "Python", "异步"],
        published_at=datetime(2026, 8, 10, tzinfo=UTC),
    ),
    dict(
        title="本周学习：从模型调用到 Agent",
        slug="from-model-to-agent",
        summary="区分一次模型调用、工作流与能够自主选择工具的 Agent。",
        body="""# 从模型调用到 Agent

- 模型调用：一次输入对应一次输出。
- 工作流：由代码预先确定执行路径。
- Agent：模型根据任务状态决定下一步动作与工具。

接下来会为 WanderMind Agent 加入知识检索工具、流式输出和会话记忆。""",
        kind=ContentKind.LEARNING,
        status=ContentStatus.PUBLISHED,
        tags=["LangChain", "Agent"],
        published_at=datetime(2026, 8, 9, tzinfo=UTC),
    ),
]


async def seed_content(session: AsyncSession) -> None:
    count = await session.scalar(select(func.count()).select_from(ContentItem))
    if count == 0:
        session.add_all(ContentItem(**item) for item in SEED_CONTENT)
        await session.commit()
