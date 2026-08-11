FROM python:3.13-slim

LABEL io.wandermind.project="WanderMind" \
    org.opencontainers.image.title="WanderMind Backend"

ENV PYTHONDONTWRITEBYTECODE=1 \
    PYTHONUNBUFFERED=1

WORKDIR /app

COPY pyproject.toml README.md ./
COPY src ./src
COPY alembic.ini ./
COPY migrations ./migrations
COPY docker-entrypoint.sh ./
RUN python -m pip install --no-cache-dir ".[openai]"

RUN addgroup --system wander \
    && adduser --system --ingroup wander --no-create-home wander \
    && chmod +x /app/docker-entrypoint.sh
USER wander

EXPOSE 8000
ENTRYPOINT ["/app/docker-entrypoint.sh"]
