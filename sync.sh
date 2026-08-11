#!/usr/bin/env bash

# WanderMind build, sync and deploy workflow
#
# Local:  ./sync.sh --push [release]
# Server: /data/workspace/WanderMind/sync.sh --deploy [release]

set -Eeuo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
COMMAND="${1:-help}"
if [ "$#" -gt 0 ]; then
    shift
fi

load_sync_env() {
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
        [[ "$key" =~ ^SYNC_[A-Z0-9_]+$ ]] || continue

        if [[ "$value" == \"*\" && "$value" == *\" && ${#value} -ge 2 ]]; then
            value="${value:1:${#value}-2}"
        elif [[ "$value" == \'* && "$value" == *\' && ${#value} -ge 2 ]]; then
            value="${value:1:${#value}-2}"
        fi
        export "$key=$value"
    done <"$env_file"
}

SYNC_CONFIG_FILE="${WANDERMIND_SYNC_ENV:-$SCRIPT_DIR/sync.env}"
if [ "$COMMAND" = "--push" ] && [ ! -f "$SYNC_CONFIG_FILE" ]; then
    if [ ! -f "$SCRIPT_DIR/sync.env.example" ]; then
        printf '缺少同步配置模板: %s\n' "$SCRIPT_DIR/sync.env.example" >&2
        exit 1
    fi
    cp "$SCRIPT_DIR/sync.env.example" "$SYNC_CONFIG_FILE"
    chmod 600 "$SYNC_CONFIG_FILE"
    printf '已根据 sync.env.example 创建 sync.env，请按需修改后重新执行。\n'
fi
if [ -f "$SYNC_CONFIG_FILE" ]; then
    load_sync_env "$SYNC_CONFIG_FILE"
fi

REMOTE_HOST="${SYNC_SSH_TARGET:-WanderMind}"
PUBLIC_HOST="${SYNC_PUBLIC_HOST:-154.8.232.169}"
REMOTE_PROJECT_DIR="${SYNC_REMOTE_DIR:-/data/workspace/WanderMind}"
TARGET_PLATFORM="${SYNC_TARGET_PLATFORM:-linux/amd64}"
IMAGE_PREFIX="${SYNC_IMAGE_PREFIX:-wandermind}"
DEPLOY_ROOT="$REMOTE_PROJECT_DIR/.deploy"

PUSH_BACKEND_IMAGE=""
PUSH_FRONTEND_IMAGE=""
PUSH_BUILDER_NAME=""
PUSH_WORK_DIR=""
PUSH_LOCK_DIR=""
PUSH_REMOTE_STAGING=""
PUSH_STAGING_CREATED="false"

log() {
    printf '[%s] %s\n' "$(date '+%Y-%m-%d %H:%M:%S')" "$1"
}

fail() {
    log "❌ $1"
    exit 1
}

usage() {
    cat <<'EOF'
WanderMind 代码、镜像同步与部署脚本

本地构建并同步到云服务器：
  ./sync.sh --push [release]

云服务器自动部署最新或指定 release：
  cd /data/workspace/WanderMind
  ./sync.sh --deploy [release]

本地同步配置：sync.env（不会被 Git 或 rsync 上传）
  SYNC_SSH_TARGET       SSH 主机，默认 WanderMind
  SYNC_PUBLIC_HOST      公网地址，默认 154.8.232.169
  SYNC_REMOTE_DIR       服务器目录，默认 /data/workspace/WanderMind
  SYNC_TARGET_PLATFORM  镜像平台，默认 linux/amd64
  SYNC_IMAGE_PREFIX     镜像名前缀，默认 wandermind
EOF
}

require_command() {
    command -v "$1" >/dev/null 2>&1 || fail "缺少命令: $1"
}

validate_release() {
    local release="$1"
    if [[ ! "$release" =~ ^[a-zA-Z0-9][a-zA-Z0-9._-]{0,79}$ ]]; then
        fail "release 只能包含字母、数字、点、下划线和连字符，最长 80 个字符"
    fi
}

default_release() {
    local commit="unknown"
    local dirty=""

    if git -C "$SCRIPT_DIR" rev-parse --is-inside-work-tree >/dev/null 2>&1; then
        commit="$(git -C "$SCRIPT_DIR" rev-parse --short=12 HEAD)"
        if [ -n "$(git -C "$SCRIPT_DIR" status --porcelain)" ]; then
            dirty="-dirty"
        fi
    fi

    printf '%s-%s%s\n' "$(date -u '+%Y%m%d%H%M%S')" "$commit" "$dirty"
}

sha256_file() {
    local file="$1"
    if command -v sha256sum >/dev/null 2>&1; then
        sha256sum "$file"
    else
        shasum -a 256 "$file"
    fi
}

sync_source() {
    log "🔄 按 .gitignore 规则同步项目代码..."
    ssh "$REMOTE_HOST" bash -s -- "$REMOTE_PROJECT_DIR" <<'REMOTE_PROJECT_PREPARE'
set -eu
mkdir -p "$1"
REMOTE_PROJECT_PREPARE
    rsync \
        --archive \
        --compress \
        --delete-delay \
        --human-readable \
        --itemize-changes \
        --include='/.env.example' \
        --exclude='.env' \
        --exclude='.env.*' \
        --exclude='sync.env' \
        --exclude='/.git/' \
        --exclude='/.deploy/' \
        --filter=':- .gitignore' \
        "$SCRIPT_DIR/" \
        "$REMOTE_HOST:$REMOTE_PROJECT_DIR/"
}

latest_release() {
    [ -d "$DEPLOY_ROOT/releases" ] || return 0
    find "$DEPLOY_ROOT/releases" \
        -mindepth 1 \
        -maxdepth 1 \
        -type d \
        -printf '%T@ %f\n' 2>/dev/null \
        | sort -nr \
        | awk 'NR == 1 { print $2 }'
}

cleanup_push() {
    local exit_code=$?
    trap - EXIT INT TERM
    set +e

    if [ -n "$PUSH_BACKEND_IMAGE" ] || [ -n "$PUSH_FRONTEND_IMAGE" ]; then
        docker image rm \
            "$PUSH_BACKEND_IMAGE" \
            "$PUSH_FRONTEND_IMAGE" >/dev/null 2>&1 || true
    fi
    if [ -n "$PUSH_BUILDER_NAME" ]; then
        docker buildx rm --force "$PUSH_BUILDER_NAME" >/dev/null 2>&1 || true
    fi

    if [ "$PUSH_STAGING_CREATED" = "true" ]; then
        ssh "$REMOTE_HOST" bash -s -- "$DEPLOY_ROOT" "$PUSH_REMOTE_STAGING" <<'REMOTE_CLEANUP' >/dev/null 2>&1 || true
set -eu
deploy_root="$1"
staging="$2"
case "$staging" in
    "$deploy_root"/incoming/*) rm -rf -- "$staging" ;;
    *) exit 2 ;;
esac
REMOTE_CLEANUP
    fi

    if [ -n "$PUSH_WORK_DIR" ] && [ -d "$PUSH_WORK_DIR" ]; then
        rm -rf -- "$PUSH_WORK_DIR"
    fi
    if [ -n "$PUSH_LOCK_DIR" ]; then
        rmdir "$PUSH_LOCK_DIR" >/dev/null 2>&1 || true
    fi
    exit "$exit_code"
}

push_release() {
    local release="${1:-$(default_release)}"
    local backend_image="$IMAGE_PREFIX/backend:$release"
    local frontend_image="$IMAGE_PREFIX/frontend:$release"
    local builder_name="wandermind-release-$$"
    local work_dir=""
    local lock_dir="$SCRIPT_DIR/.wandermind-sync.lock.d"
    local archive_name="wandermind-images-$release.tar.gz"
    local archive_path=""
    local remote_staging="$DEPLOY_ROOT/incoming/$release-$$"
    local remote_release="$DEPLOY_ROOT/releases/$release"

    validate_release "$release"
    [ -f "$SCRIPT_DIR/compose.yaml" ] || fail "请在 WanderMind 项目根目录运行 --push"
    [ -f "$SCRIPT_DIR/backend/Dockerfile" ] || fail "找不到后端 Dockerfile"
    [ -f "$SCRIPT_DIR/frontend/Dockerfile" ] || fail "找不到前端 Dockerfile"

    require_command docker
    require_command gzip
    require_command rsync
    require_command ssh
    require_command scp
    if ! docker info >/dev/null 2>&1; then
        fail "Docker daemon 未就绪，请先启动 Docker Desktop 或 OrbStack"
    fi
    docker buildx version >/dev/null 2>&1 || fail "Docker Buildx 不可用"

    if ! mkdir "$lock_dir" 2>/dev/null; then
        fail "已有 WanderMind 发布任务正在运行: $lock_dir"
    fi
    PUSH_LOCK_DIR="$lock_dir"
    trap 'exit 130' INT
    trap 'exit 143' TERM
    trap cleanup_push EXIT

    work_dir="$(mktemp -d "${TMPDIR:-/tmp}/wandermind-release.XXXXXX")"
    archive_path="$work_dir/$archive_name"
    PUSH_BACKEND_IMAGE="$backend_image"
    PUSH_FRONTEND_IMAGE="$frontend_image"
    PUSH_BUILDER_NAME="$builder_name"
    PUSH_WORK_DIR="$work_dir"
    PUSH_REMOTE_STAGING="$remote_staging"

    log "🏗️  创建临时 Buildx 构建器（目标平台: ${TARGET_PLATFORM}）..."
    docker buildx create \
        --name "$builder_name" \
        --driver docker-container \
        --bootstrap >/dev/null

    log "📦 构建 FastAPI 与 Nuxt 生产镜像..."
    BACKEND_IMAGE="$backend_image" FRONTEND_IMAGE="$frontend_image" \
        docker buildx bake \
        --file "$SCRIPT_DIR/compose.yaml" \
        --builder "$builder_name" \
        --set "backend.platform=$TARGET_PLATFORM" \
        --set "frontend.platform=$TARGET_PLATFORM" \
        --pull \
        --load \
        backend frontend

    docker image inspect "$backend_image" "$frontend_image" >/dev/null

    log "🗜️  打包镜像..."
    docker save "$backend_image" "$frontend_image" | gzip -6 >"$archive_path"
    (
        cd "$work_dir"
        sha256_file "$archive_name" >"$archive_name.sha256"
    )

    cat >"$work_dir/release.env" <<EOF
WANDERMIND_RELEASE=$release
BACKEND_IMAGE=$backend_image
FRONTEND_IMAGE=$frontend_image
TARGET_PLATFORM=$TARGET_PLATFORM
IMAGE_PREFIX=$IMAGE_PREFIX
PUBLIC_HOST=$PUBLIC_HOST
EOF
    printf '%s\n' "$(date -u '+%Y-%m-%dT%H:%M:%SZ')" >"$work_dir/BUILD_TIME"
    git -C "$SCRIPT_DIR" rev-parse HEAD >"$work_dir/SOURCE_COMMIT" 2>/dev/null \
        || printf 'unknown\n' >"$work_dir/SOURCE_COMMIT"
    cp "$SCRIPT_DIR/compose.yaml" "$work_dir/compose.yaml"
    cp "$SCRIPT_DIR/sync.sh" "$work_dir/sync.sh"
    chmod +x "$work_dir/sync.sh"

    sync_source

    log "📡 准备服务器上传目录: $REMOTE_HOST:$remote_staging"
    ssh "$REMOTE_HOST" bash -s -- "$DEPLOY_ROOT" "$remote_staging" "$remote_release" <<'REMOTE_PREPARE'
set -eu
deploy_root="$1"
staging="$2"
release_dir="$3"
mkdir -p "$deploy_root/incoming" "$deploy_root/releases"
[ ! -e "$staging" ] || { echo "上传暂存目录已存在: $staging" >&2; exit 1; }
[ ! -e "$release_dir" ] || { echo "release 已存在: $release_dir" >&2; exit 1; }
mkdir "$staging"
REMOTE_PREPARE
    PUSH_STAGING_CREATED="true"

    log "⬆️  上传镜像包与部署清单..."
    scp \
        "$archive_path" \
        "$work_dir/$archive_name.sha256" \
        "$work_dir/release.env" \
        "$work_dir/BUILD_TIME" \
        "$work_dir/SOURCE_COMMIT" \
        "$work_dir/compose.yaml" \
        "$work_dir/sync.sh" \
        "$REMOTE_HOST:$remote_staging/"

    log "🔐 在服务器校验发布包并完成入库..."
    ssh "$REMOTE_HOST" bash -s -- "$remote_staging" "$remote_release" "$archive_name" <<'REMOTE_FINALIZE'
set -eu
staging="$1"
release_dir="$2"
archive_name="$3"
cd "$staging"
sha256sum --check "$archive_name.sha256"
gzip --test "$archive_name"
chmod +x sync.sh
mv "$staging" "$release_dir"
REMOTE_FINALIZE
    PUSH_STAGING_CREATED="false"

    log "🧹 删除本次本地发布镜像和专用构建缓存..."
    docker image rm "$backend_image" "$frontend_image" >/dev/null 2>&1 || true
    docker buildx rm --force "$builder_name" >/dev/null 2>&1 || true
    PUSH_BACKEND_IMAGE=""
    PUSH_FRONTEND_IMAGE=""
    PUSH_BUILDER_NAME=""

    rm -rf -- "$work_dir"
    rmdir "$lock_dir" >/dev/null 2>&1 || true
    PUSH_WORK_DIR=""
    PUSH_LOCK_DIR=""
    trap - EXIT INT TERM

    log "✅ 发布包已上传: $release"
    log "   云端部署命令："
    log "   ssh $REMOTE_HOST 'cd $REMOTE_PROJECT_DIR && ./sync.sh --deploy $release'"
}

detect_docker() {
    if docker info >/dev/null 2>&1; then
        DOCKER=(docker)
    elif command -v sudo >/dev/null 2>&1 && sudo -n docker info >/dev/null 2>&1; then
        DOCKER=(sudo -n docker)
    else
        fail "当前用户无法访问 Docker；请配置 Docker 权限或免密 sudo"
    fi
}

read_env_value() {
    local key="$1"
    local env_file="$2"
    awk -v key="$key" '
        index($0, key "=") == 1 {
            print substr($0, length(key) + 2)
            exit
        }
    ' "$env_file"
}

ensure_server_env() {
    local server_env="$REMOTE_PROJECT_DIR/.env"
    local configured_password=""

    if [ ! -f "$server_env" ]; then
        fail "服务器缺少 ${server_env}；请在云服务器单独创建配置，sync.sh 不会上传或覆盖 .env"
    fi

    configured_password="$(read_env_value POSTGRES_PASSWORD "$server_env")"
    configured_password="${configured_password#\"}"
    configured_password="${configured_password%\"}"
    configured_password="${configured_password#\'}"
    configured_password="${configured_password%\'}"
    if [ -z "$configured_password" ] \
        || [ "$configured_password" = "wandermind-local-password" ]; then
        fail "服务器 .env 中的 POSTGRES_PASSWORD 不能为空或使用默认开发密码"
    fi
}

platform_for_machine() {
    case "$(uname -m)" in
        x86_64 | amd64) printf 'linux/amd64\n' ;;
        aarch64 | arm64) printf 'linux/arm64\n' ;;
        *) printf 'linux/%s\n' "$(uname -m)" ;;
    esac
}

compose_release() {
    local bundle_dir="$1"
    shift
    "${DOCKER[@]}" compose \
        --file "$bundle_dir/compose.yaml" \
        --project-directory "$REMOTE_PROJECT_DIR" \
        --env-file "$REMOTE_PROJECT_DIR/.env" \
        --env-file "$bundle_dir/release.env" \
        "$@"
}

rollback_release() {
    local previous_release="$1"
    local previous_dir="$DEPLOY_ROOT/releases/$previous_release"

    if [ -z "$previous_release" ] || [ ! -d "$previous_dir" ]; then
        log "⚠️  没有可用的上一版本，无法自动回滚"
        return 1
    fi

    log "↩️  尝试回滚到 $previous_release..."
    compose_release "$previous_dir" up \
        --detach \
        --no-build \
        --remove-orphans \
        --wait \
        --wait-timeout 240
}

cleanup_remote_releases() {
    local release="$1"
    local backend_image="$2"
    local frontend_image="$3"
    local repository=""
    local image=""
    local old_dir=""
    local old_name=""

    log "🧹 清理旧 WanderMind 镜像和发布包..."
    for repository in "$IMAGE_PREFIX/backend" "$IMAGE_PREFIX/frontend"; do
        while IFS= read -r image; do
            [ -n "$image" ] || continue
            if [ "$image" != "$backend_image" ] && [ "$image" != "$frontend_image" ]; then
                "${DOCKER[@]}" image rm "$image" >/dev/null 2>&1 || true
            fi
        done < <("${DOCKER[@]}" image ls "$repository" --format '{{.Repository}}:{{.Tag}}')
    done

    "${DOCKER[@]}" image prune --force \
        --filter "label=io.wandermind.project=WanderMind" >/dev/null || true
    "${DOCKER[@]}" image rm \
        wandermind-backend:latest \
        wandermind-frontend:latest >/dev/null 2>&1 || true

    rm -f -- \
        "$DEPLOY_ROOT/releases/$release"/wandermind-images-*.tar.gz \
        "$DEPLOY_ROOT/releases/$release"/wandermind-images-*.tar.gz.sha256

    for old_dir in "$DEPLOY_ROOT"/releases/*; do
        [ -d "$old_dir" ] || continue
        old_name="$(basename "$old_dir")"
        [ "$old_name" != "$release" ] || continue
        if [[ "$old_name" =~ ^[a-zA-Z0-9][a-zA-Z0-9._-]{0,79}$ ]]; then
            rm -rf -- "$old_dir"
        fi
    done
}

deploy_release() {
    local release="${1:-}"
    local bundle_dir=""
    local archive_name=""
    local backend_image=""
    local frontend_image=""
    local expected_platform=""
    local actual_platform=""
    local release_image_prefix=""
    local release_public_host=""
    local previous_release=""
    local active_file="$DEPLOY_ROOT/active-release"

    if [ -z "$release" ]; then
        release="$(latest_release)"
    fi
    [ -n "$release" ] || fail "服务器上没有可部署的 release，请先在本地执行 ./sync.sh --push"
    validate_release "$release"
    bundle_dir="$DEPLOY_ROOT/releases/$release"
    [ -d "$bundle_dir" ] || fail "服务器上不存在 release: $bundle_dir"
    [ -f "$bundle_dir/release.env" ] || fail "release.env 缺失"
    [ -f "$bundle_dir/compose.yaml" ] || fail "compose.yaml 缺失"

    require_command awk
    require_command docker
    require_command flock
    require_command gzip
    require_command sha256sum
    detect_docker

    mkdir -p "$DEPLOY_ROOT"
    exec 9>"$DEPLOY_ROOT/deploy.lock"
    flock -n 9 || fail "已有 WanderMind 云端部署任务正在运行"

    ensure_server_env

    backend_image="$(read_env_value BACKEND_IMAGE "$bundle_dir/release.env")"
    frontend_image="$(read_env_value FRONTEND_IMAGE "$bundle_dir/release.env")"
    expected_platform="$(read_env_value TARGET_PLATFORM "$bundle_dir/release.env")"
    release_image_prefix="$(read_env_value IMAGE_PREFIX "$bundle_dir/release.env")"
    release_public_host="$(read_env_value PUBLIC_HOST "$bundle_dir/release.env")"
    IMAGE_PREFIX="${release_image_prefix:-$IMAGE_PREFIX}"
    PUBLIC_HOST="${release_public_host:-$PUBLIC_HOST}"
    actual_platform="$(platform_for_machine)"
    [ "$expected_platform" = "$actual_platform" ] \
        || fail "镜像平台为 ${expected_platform}，但服务器为 ${actual_platform}"

    archive_name="wandermind-images-$release.tar.gz"
    if [ -f "$bundle_dir/$archive_name" ]; then
        log "🔐 校验并加载 $release 镜像..."
        (
            cd "$bundle_dir"
            sha256sum --check "$archive_name.sha256"
        )
        gzip --test "$bundle_dir/$archive_name"
        gzip --decompress --stdout "$bundle_dir/$archive_name" | "${DOCKER[@]}" load
    elif "${DOCKER[@]}" image inspect "$backend_image" "$frontend_image" >/dev/null 2>&1; then
        log "ℹ️  发布镜像已加载，跳过镜像包导入"
    else
        fail "镜像包不存在，且 Docker 中未找到 $release 镜像"
    fi

    "${DOCKER[@]}" image inspect "$backend_image" "$frontend_image" >/dev/null
    compose_release "$bundle_dir" config --quiet

    if [ -f "$active_file" ]; then
        previous_release="$(head -n 1 "$active_file")"
    fi

    log "🚀 部署 WanderMind $release..."
    if ! compose_release "$bundle_dir" up \
        --detach \
        --no-build \
        --remove-orphans \
        --wait \
        --wait-timeout 240; then
        log "📜 新版本启动失败，输出最近日志"
        compose_release "$bundle_dir" logs --tail 120 postgres backend frontend || true
        rollback_release "$previous_release" || true
        fail "部署失败；已保留新旧镜像和发布包供排查"
    fi

    printf '%s\n' "$release" >"$active_file"
    cleanup_remote_releases "$release" "$backend_image" "$frontend_image"

    compose_release "$bundle_dir" ps
    "${DOCKER[@]}" system df
    log "✅ WanderMind $release 部署完成"
    log "   前端: http://$PUBLIC_HOST:3000"
    log "   API:  http://$PUBLIC_HOST:8000"
}

case "$COMMAND" in
    --push)
        push_release "${1:-}"
        ;;
    --deploy)
        deploy_release "${1:-}"
        ;;
    -h | --help | help)
        usage
        ;;
    *)
        usage
        fail "不支持的命令: $COMMAND"
        ;;
esac
