#!/usr/bin/env bash

# ============================================
# WanderMind - 完全容器化启动脚本
# ============================================
#
# 启动:   ./docker-start.sh
# 停止:   ./docker-start.sh stop
# 重启:   ./docker-start.sh restart
# 状态:   ./docker-start.sh status
# 日志:   ./docker-start.sh logs [service]

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

ENV_FILE="$SCRIPT_DIR/.env"
LOCK_PATH="$SCRIPT_DIR/.wandermind-docker-start.lock"
MODE="${1:-start}"
LOG_SERVICE="${2:-}"

log() {
    printf '[%s] %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$1"
}

usage() {
    cat <<'EOF'
用法:
  ./docker-start.sh [start]       构建并启动全部服务（默认）
  ./docker-start.sh stop          停止服务，保留 PostgreSQL 数据卷
  ./docker-start.sh restart       重建并重启全部服务
  ./docker-start.sh status        查看容器状态
  ./docker-start.sh logs [服务名] 跟踪全部或指定服务日志
EOF
}

case "$MODE" in
    start | stop | restart | status | logs) ;;
    -stop | --stop) MODE="stop" ;;
    -h | --help | help)
        usage
        exit 0
        ;;
    *)
        log "❌ 不支持的命令: $MODE"
        usage
        exit 1
        ;;
esac

if docker compose version >/dev/null 2>&1; then
    COMPOSE=(docker compose -f "$SCRIPT_DIR/compose.yaml" --env-file "$ENV_FILE")
elif command -v docker-compose >/dev/null 2>&1; then
    COMPOSE=(docker-compose -f "$SCRIPT_DIR/compose.yaml" --env-file "$ENV_FILE")
else
    log "❌ 未找到 docker compose 或 docker-compose"
    exit 1
fi

ensure_docker_running() {
    if ! docker info >/dev/null 2>&1; then
        log "❌ Docker daemon 未就绪"
        log "   请先启动 Docker Desktop 或 OrbStack，再重新执行此脚本。"
        exit 1
    fi
}

ensure_env_file() {
    if [ -f "$ENV_FILE" ]; then
        return 0
    fi
    cp "$SCRIPT_DIR/.env.example" "$ENV_FILE"
    log "📝 已根据 .env.example 创建 .env"
    log "⚠️  当前使用本地开发密码；生产部署前请修改 POSTGRES_PASSWORD。"
}

load_dotenv_safely() {
    local env_file="$1"
    local line key value

    while IFS= read -r line || [ -n "$line" ]; do
        line="${line%$'\r'}"
        line="${line#"${line%%[![:space:]]*}"}"
        line="${line%"${line##*[![:space:]]}"}"
        [ -z "$line" ] && continue
        case "$line" in
            \#*) continue ;;
            *=*) ;;
            *) continue ;;
        esac

        key="${line%%=*}"
        value="${line#*=}"
        key="${key%"${key##*[![:space:]]}"}"
        key="${key#"${key%%[![:space:]]*}"}"
        [[ "$key" =~ ^[A-Za-z_][A-Za-z0-9_]*$ ]] || continue

        if [[ "$value" == \"*\" && "$value" == *\" && ${#value} -ge 2 ]]; then
            value="${value:1:${#value}-2}"
        elif [[ "$value" == \'* && "$value" == *\' && ${#value} -ge 2 ]]; then
            value="${value:1:${#value}-2}"
        fi
        export "$key=$value"
    done <"$env_file"
}

acquire_lock() {
    LOCK_DIR="${LOCK_PATH}.d"
    if ! mkdir "$LOCK_DIR" 2>/dev/null; then
        log "❌ 已有 WanderMind 容器操作正在进行: $LOCK_DIR"
        exit 1
    fi
    : >"$LOCK_PATH"
    trap 'rmdir "$LOCK_DIR" 2>/dev/null || true; rm -f "$LOCK_PATH" 2>/dev/null || true' EXIT
}

show_failure_context() {
    log "📋 当前容器状态"
    "${COMPOSE[@]}" ps || true
    log "📜 最近日志"
    "${COMPOSE[@]}" logs --tail 80 postgres backend frontend || true
}

wait_healthy() {
    local service="$1"
    local timeout="${2:-180}"
    local elapsed=0
    local container_id state health

    log "⏳ 等待 $service 就绪..."
    while [ "$elapsed" -lt "$timeout" ]; do
        container_id="$("${COMPOSE[@]}" ps -q "$service" 2>/dev/null || true)"
        if [ -n "$container_id" ]; then
            state="$(docker inspect --format '{{.State.Status}}' "$container_id" 2>/dev/null || echo missing)"
            health="$(docker inspect --format '{{if .State.Health}}{{.State.Health.Status}}{{else}}none{{end}}' "$container_id" 2>/dev/null || echo missing)"

            if [ "$state" = "running" ] && { [ "$health" = "healthy" ] || [ "$health" = "none" ]; }; then
                log "✅ $service 已就绪"
                return 0
            fi
            if [ "$state" = "exited" ] || [ "$state" = "dead" ]; then
                log "❌ $service 启动失败 (state=$state)"
                docker logs "$container_id" --tail 80 2>&1 || true
                return 1
            fi
        fi

        sleep 3
        elapsed=$((elapsed + 3))
        if [ $((elapsed % 15)) -eq 0 ]; then
            log "⏳ $service 尚未就绪 (${elapsed}s/${timeout}s, state=${state:-unknown}, health=${health:-unknown})"
        fi
    done

    log "❌ $service 在 ${timeout}s 内未就绪"
    return 1
}

cleanup_managed_images() {
    local repository image

    log "🧹 清理 WanderMind 构建产生的旧镜像..."
    for repository in wandermind/backend wandermind/frontend; do
        while IFS= read -r image; do
            [ -n "$image" ] || continue
            case "$image" in
                wandermind/backend:local | wandermind/frontend:local) ;;
                *) docker image rm "$image" >/dev/null 2>&1 || true ;;
            esac
        done < <(docker image ls "$repository" --format '{{.Repository}}:{{.Tag}}')
    done

    # 清理由旧版 Compose 自动生成、现已不再使用的固定镜像名。
    docker image rm \
        wandermind-backend:latest \
        wandermind-frontend:latest >/dev/null 2>&1 || true
    docker image prune --force \
        --filter "label=io.wandermind.project=WanderMind" >/dev/null
}

start_stack() {
    log "🔎 校验 Compose 配置..."
    "${COMPOSE[@]}" config --quiet

    log "🚀 构建并启动 WanderMind（PostgreSQL + FastAPI + Nuxt）..."
    if ! "${COMPOSE[@]}" up -d --build --remove-orphans; then
        show_failure_context
        exit 1
    fi

    if ! wait_healthy postgres 120 \
        || ! wait_healthy backend 180 \
        || ! wait_healthy frontend 180; then
        show_failure_context
        exit 1
    fi

    cleanup_managed_images
    "${COMPOSE[@]}" ps
    log "✅ WanderMind 已启动"
    log "   前端: http://localhost:${FRONTEND_PORT:-3000}"
    log "   API:  http://localhost:${BACKEND_PORT:-8000}"
    log "   文档: http://localhost:${BACKEND_PORT:-8000}/docs"
    log "   PostgreSQL: localhost:${POSTGRES_HOST_PORT:-5432}"
}

ensure_env_file
ensure_docker_running

# 安全读取变量，不执行 .env 中的任何命令或表达式。
load_dotenv_safely "$ENV_FILE"

case "$MODE" in
    start)
        acquire_lock
        start_stack
        ;;
    stop)
        acquire_lock
        log "🛑 停止 WanderMind（保留 PostgreSQL 数据卷）..."
        "${COMPOSE[@]}" down --remove-orphans
        log "✅ 服务已停止"
        ;;
    restart)
        acquire_lock
        log "🔄 重启 WanderMind..."
        "${COMPOSE[@]}" down --remove-orphans
        start_stack
        ;;
    status)
        "${COMPOSE[@]}" ps
        ;;
    logs)
        if [ -n "$LOG_SERVICE" ]; then
            exec "${COMPOSE[@]}" logs -f --tail 200 "$LOG_SERVICE"
        fi
        exec "${COMPOSE[@]}" logs -f --tail 200
        ;;
esac
