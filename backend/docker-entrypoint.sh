#!/bin/sh
set -eu

echo "[backend] applying database migrations"
python -m alembic upgrade head

echo "[backend] starting API server"
exec python -m uvicorn wandermind_api.main:app --host 0.0.0.0 --port 8000
