#!/usr/bin/env bash
set -euo pipefail

WM_ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

if command -v python3.13 >/dev/null 2>&1; then
  WM_PYTHON="$(command -v python3.13)"
elif command -v python3 >/dev/null 2>&1; then
  WM_PYTHON="$(command -v python3)"
else
  echo "未找到 Python，请先安装 Python 3.13+。" >&2
  exit 1
fi

"$WM_PYTHON" -c 'import sys; assert sys.version_info >= (3, 13), "需要 Python 3.13+"'

pnpm --dir "$WM_ROOT" install

if [[ ! -d "$WM_ROOT/backend/.venv" ]]; then
  "$WM_PYTHON" -m venv "$WM_ROOT/backend/.venv"
fi

"$WM_ROOT/backend/.venv/bin/python" -m pip install --upgrade pip
"$WM_ROOT/backend/.venv/bin/python" -m pip install -e "$WM_ROOT/backend[dev,openai]"

if [[ ! -f "$WM_ROOT/backend/.env" ]]; then
  cp "$WM_ROOT/backend/.env.example" "$WM_ROOT/backend/.env"
fi

if [[ ! -f "$WM_ROOT/frontend/.env" ]]; then
  cp "$WM_ROOT/frontend/.env.example" "$WM_ROOT/frontend/.env"
fi

echo "初始化完成。运行 pnpm dev 启动 WanderMind。"
