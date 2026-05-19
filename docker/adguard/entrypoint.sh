#!/bin/sh
set -eu

. /docker/common/render-env.sh

CONF_DIR="${AGH_CONF_DIR:-/opt/adguardhome/conf}"
WORK_DIR="${AGH_WORK_DIR:-/opt/adguardhome/work}"
CONF_FILE="${CONF_DIR}/AdGuardHome.yaml"
TEMPLATE="/docker/adguard/AdGuardHome.yaml.template"
USER_RULES_FILE="${AGH_USER_RULES_FILE:-/docker/adguard/user-rules.custom.txt}"

REMOTE_DNS_UPSTREAMS="${REMOTE_DNS_UPSTREAMS:-1.1.1.1}"
REMOTE_DNS_PROTOCOL="${REMOTE_DNS_PROTOCOL:-tls}"
AGH_BOOTSTRAP_DNS="${AGH_BOOTSTRAP_DNS:-$REMOTE_DNS_UPSTREAMS}"
AGH_WHITELIST_URL="${AGH_WHITELIST_URL:-}"
AGH_WHITELIST_NAME="${AGH_WHITELIST_NAME:-Node Whitelist}"

DEFAULT_BCRYPT='$2a$10$0t1hQYbIy7ECeqCcvFB.TOY3sJqF30VXp4/8wj8sRrUYHg9T6wE8G'

export AGH_HTTP_ADDRESS="${AGH_HTTP_ADDRESS:-0.0.0.0:3000}"
export AGH_ADMIN_USER="${AGH_ADMIN_USER:-admin}"
export AGH_LANGUAGE="${AGH_LANGUAGE:-zh-cn}"
export AGH_DNS_BIND="${AGH_DNS_BIND:-127.0.0.1}"
export AGH_DNS_PORT="${AGH_DNS_PORT:-5353}"
export AGH_UPSTREAM_MODE="${AGH_UPSTREAM_MODE:-parallel}"
export AGH_UPSTREAM_TIMEOUT="${AGH_UPSTREAM_TIMEOUT:-10s}"
export AGH_CACHE_SIZE="${AGH_CACHE_SIZE:-67108864}"
export AGH_MAX_GOROUTINES="${AGH_MAX_GOROUTINES:-2000}"
export AGH_QUERYLOG_ENABLED="${AGH_QUERYLOG_ENABLED:-false}"
export AGH_QUERYLOG_FILE_ENABLED="${AGH_QUERYLOG_FILE_ENABLED:-false}"
export AGH_STATISTICS_ENABLED="${AGH_STATISTICS_ENABLED:-false}"
export AGH_LOG_ENABLED="${AGH_LOG_ENABLED:-false}"

mkdir -p "$CONF_DIR" "$WORK_DIR" "${WORK_DIR}/config-fragments"

if [ -n "${AGH_ADMIN_PASSWORD:-}" ]; then
  if hash=$(agh_password_hash "$AGH_ADMIN_PASSWORD"); then
    export AGH_ADMIN_PASSWORD_BCRYPT="$hash"
    echo "[adguard] 已根据 AGH_ADMIN_PASSWORD 生成密码哈希"
  else
    echo "[adguard] 警告: 无法生成 bcrypt，使用默认密码哈希" >&2
    export AGH_ADMIN_PASSWORD_BCRYPT="$DEFAULT_BCRYPT"
  fi
else
  export AGH_ADMIN_PASSWORD_BCRYPT="${AGH_ADMIN_PASSWORD_BCRYPT:-$DEFAULT_BCRYPT}"
fi

export AGH_REMOTE_UPSTREAMS_YAML
AGH_REMOTE_UPSTREAMS_YAML=$(render_adguard_upstreams "$REMOTE_DNS_UPSTREAMS" "$REMOTE_DNS_PROTOCOL")

export AGH_BOOTSTRAP_DNS_YAML
AGH_BOOTSTRAP_DNS_YAML=$(render_adguard_bootstrap "$AGH_BOOTSTRAP_DNS")

# 白名单：直接使用远程 URL 写入 AdGuard Home whitelist_filters（由 AGH 定期拉取更新）
AGH_WHITELIST_MODE=false
if [ -n "$AGH_WHITELIST_URL" ]; then
  AGH_WHITELIST_MODE=true
  echo "[adguard] DNS 白名单 URL: $AGH_WHITELIST_URL"
fi

FRAG_DIR="${WORK_DIR}/config-fragments"

render_agh_filters_yaml "$AGH_WHITELIST_MODE" > "${FRAG_DIR}/filters.yaml"

if [ -n "$AGH_WHITELIST_URL" ]; then
  render_agh_whitelist_filters_yaml "$AGH_WHITELIST_URL" "$AGH_WHITELIST_NAME" 100 \
    > "${FRAG_DIR}/whitelist_filters.yaml"
else
  printf '[]\n' > "${FRAG_DIR}/whitelist_filters.yaml"
fi

render_agh_user_rules_yaml "$USER_RULES_FILE" > "${FRAG_DIR}/user_rules.yaml"

render_config() {
  envsubst < "$TEMPLATE" > "${FRAG_DIR}/main.yaml"
  awk '
    /__AGH_FILTERS__/           { while ((getline l < f1) > 0) print l; next }
    /__AGH_WHITELIST_FILTERS__/ { while ((getline l < f2) > 0) print l; next }
    /__AGH_USER_RULES__/        { while ((getline l < f3) > 0) print l; next }
    { print }
  ' f1="${FRAG_DIR}/filters.yaml" f2="${FRAG_DIR}/whitelist_filters.yaml" f3="${FRAG_DIR}/user_rules.yaml" \
    "${FRAG_DIR}/main.yaml"
}

if [ ! -f "$CONF_FILE" ] || [ "${INIT_CONFIG:-false}" = "true" ]; then
  echo "[adguard] 渲染配置 (境外上游: $REMOTE_DNS_UPSTREAMS, Web: $AGH_HTTP_ADDRESS, 白名单: ${AGH_WHITELIST_URL:-未启用})"
  render_config > "$CONF_FILE"
else
  echo "[adguard] 保留已有配置 $CONF_FILE（设置 INIT_CONFIG=true 可强制重新渲染）"
fi

echo "[adguard] 启动 AdGuard Home..."
exec /opt/adguardhome/AdGuardHome \
  --no-check-update \
  -c "$CONF_FILE" \
  -w "$WORK_DIR"
