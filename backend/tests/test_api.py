import pytest
from httpx import AsyncClient


@pytest.mark.asyncio
async def test_health(client: AsyncClient) -> None:
    response = await client.get("/api/v1/health")

    assert response.status_code == 200
    assert response.json()["status"] == "ok"
    assert response.json()["database"] == "ok"


@pytest.mark.asyncio
async def test_default_cors_allows_any_origin(client: AsyncClient) -> None:
    response = await client.options(
        "/api/v1/health",
        headers={
            "Origin": "https://public-client.example.com",
            "Access-Control-Request-Method": "GET",
        },
    )

    assert response.status_code == 200
    assert response.headers["access-control-allow-origin"] == "*"
    assert "access-control-allow-credentials" not in response.headers


@pytest.mark.asyncio
async def test_seeded_content_can_be_filtered(client: AsyncClient) -> None:
    response = await client.get("/api/v1/content", params={"kind": "knowledge"})

    assert response.status_code == 200
    payload = response.json()
    assert payload["total"] == 1
    assert payload["items"][0]["slug"] == "fastapi-async-lifecycle"


@pytest.mark.asyncio
async def test_agent_reports_unconfigured_state(client: AsyncClient) -> None:
    status_response = await client.get("/api/v1/agents/status")
    chat_response = await client.post("/api/v1/agents/chat", json={"message": "你好"})

    assert status_response.json() == {"configured": False, "model": None}
    assert chat_response.status_code == 503
