#!/usr/bin/env bash
# =============================================================================
# DNS 分流服务 — 统一部署入口（封装 docker compose）
# 用法: sudo bash deploy.sh [选项]
# 配置: 编辑同目录 .env（可由 .env.example 复制）
# =============================================================================

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$SCRIPT_DIR"

APPLY_KERNEL_TUNING=false
FORCE_CONFIG=false
DO_BUILD=false
DO_PULL=false
DO_DOWN=false
COMPOSE_ARGS=()

usage() {
  cat <<'EOF'
用法: sudo bash deploy.sh [选项]

选项:
  --tune-kernel    部署前应用宿主机内核调优（sysctl + limits）
  --force-config   强制重新渲染 AdGuard/MosDNS 配置（INIT_CONFIG=true）
  --build          本地构建镜像后再启动（docker compose build）
  --pull           从仓库拉取镜像后启动（不构建）
  --down           停止并移除容器（docker compose down）
  -h, --help       显示帮助

默认行为（无选项）: docker compose up -d
  - 若不存在 .env，自动从 .env.example 复制
  - 使用 .env 中的镜像名与环境变量

环境变量（写入 .env）:
  CN_DNS_UPSTREAMS、REMOTE_DNS_UPSTREAMS、AGH_WHITELIST_URL 等
  详见 .env.example 与 README.md

示例:
  sudo bash deploy.sh --tune-kernel          # 首次生产部署推荐
  sudo bash deploy.sh --build                # 本地改代码后重建
  sudo bash deploy.sh --pull                 # 使用 Docker Hub 预构建镜像
  sudo bash deploy.sh --force-config         # 应用 .env 变更到配置文件
  sudo bash deploy.sh --down
EOF
}

for arg in "$@"; do
  case "$arg" in
    --tune-kernel) APPLY_KERNEL_TUNING=true ;;
    --force-config) FORCE_CONFIG=true ;;
    --build) DO_BUILD=true ;;
    --pull) DO_PULL=true ;;
    --down) DO_DOWN=true ;;
    -h|--help) usage; exit 0 ;;
    *)
      echo "未知参数: $arg（使用 --help 查看帮助）" >&2
      exit 1
      ;;
  esac
done

log() { echo "[deploy] $*"; }

need_cmd() {
  command -v "$1" >/dev/null 2>&1 || {
    echo "缺少命令: $1" >&2
    exit 1
  }
}

compose() {
  if docker compose version >/dev/null 2>&1; then
    docker compose "$@"
  elif command -v docker-compose >/dev/null 2>&1; then
    docker-compose "$@"
  else
    echo "需要 docker compose 或 docker-compose 插件" >&2
    exit 1
  fi
}

ensure_env_file() {
  if [[ ! -f "${SCRIPT_DIR}/.env" ]]; then
    if [[ -f "${SCRIPT_DIR}/.env.example" ]]; then
      log "未找到 .env，从 .env.example 复制"
      cp "${SCRIPT_DIR}/.env.example" "${SCRIPT_DIR}/.env"
    else
      echo "缺少 .env 与 .env.example" >&2
      exit 1
    fi
  fi
}

verify_services() {
  sleep 3
  log "校验监听端口..."
  ss -ulnp 2>/dev/null | grep -E ':53 |:5353 ' || true

  if docker ps --format '{{.Names}}' | grep -qx 'dns-split-mosdns'; then
    if docker logs dns-split-mosdns 2>&1 | tail -5 | grep -q 'main config loaded'; then
      log "MosDNS: 配置已加载"
    else
      log "MosDNS 最近日志:"
      docker logs dns-split-mosdns 2>&1 | tail -8
    fi
  fi

  if docker ps --format '{{.Names}}' | grep -qx 'dns-split-adguard'; then
    if ss -ulnp 2>/dev/null | grep -q '5353'; then
      log "AdGuard Home: UDP 5353 已监听"
    else
      log "警告: 未检测到 UDP 5353"
      docker logs dns-split-adguard 2>&1 | tail -10
    fi
  fi
}

print_done() {
  # shellcheck disable=SC1091
  set -a
  source "${SCRIPT_DIR}/.env" 2>/dev/null || true
  set +a
  local web="${AGH_HTTP_ADDRESS:-0.0.0.0:3000}"
  local user="${AGH_ADMIN_USER:-admin}"

  cat <<EOF

================================================================================
部署完成（docker compose）

  MosDNS（前置）       UDP/TCP :53    国内 DNS + IP 嗅探 + 回落
  AdGuard Home（后置） UDP/TCP :5353  白名单/过滤 + 境外上游
  Web 管理界面         http://${web/web/}  用户 ${user}

  配置文件（容器卷，非宿主机 /etc）:
    docker volume inspect dns-split_adguard_conf
    docker volume inspect dns-split_mosdns_data

  常用命令（在项目目录执行）:
    docker compose ps
    docker compose logs -f
    docker compose restart
    sudo bash deploy.sh --force-config   # .env 变更后重渲染配置

  详细说明见 README.md
================================================================================
EOF
}

main() {
  need_cmd docker
  ensure_env_file

  if $DO_DOWN; then
    log "停止服务..."
    compose down "${COMPOSE_ARGS[@]}"
    log "已停止"
    exit 0
  fi

  if [[ "${EUID:-$(id -u)}" -ne 0 ]]; then
    echo "请使用 root 运行: sudo $0" >&2
    exit 1
  fi

  if $APPLY_KERNEL_TUNING; then
    log "应用内核调优..."
    bash "${SCRIPT_DIR}/scripts/apply-kernel-tuning.sh"
  fi

  if $FORCE_CONFIG; then
    export INIT_CONFIG=true
    log "INIT_CONFIG=true，将重新渲染容器内配置"
  fi

  if $DO_BUILD; then
    log "构建镜像..."
    compose build
  elif $DO_PULL; then
    log "拉取镜像..."
    compose pull
  fi

  log "启动服务（docker compose up -d）..."
  compose up -d

  verify_services
  print_done
}

main "$@"
