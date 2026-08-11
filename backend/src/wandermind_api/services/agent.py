import json
from typing import Any

from langchain.agents import create_agent
from langchain.tools import tool


@tool
def describe_site_sections() -> str:
    """Return a description of the content sections available in WanderMind."""
    return (
        "WanderMind contains blog essays, reusable knowledge notes, chronological learning "
        "logs, and an agent lab for experiments."
    )


def _message_to_text(content: Any) -> str:
    if isinstance(content, str):
        return content
    return json.dumps(content, ensure_ascii=False)


async def run_agent(message: str, model: str) -> str:
    agent = create_agent(
        model=model,
        tools=[describe_site_sections],
        system_prompt=(
            "你是 WanderMind 的个人知识助手。使用清晰、诚实、简洁的中文回答；"
            "不知道时明确说明，不要编造网站中不存在的内容。"
        ),
    )
    result = await agent.ainvoke({"messages": [{"role": "user", "content": message}]})
    return _message_to_text(result["messages"][-1].content)
