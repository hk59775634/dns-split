#!/bin/sh
set -eu

. /docker/common/render-env.sh

GEOIP_FILE="${GEOIP_FILE:-/etc/mosdns/geoip_cn.txt}"
GEOIP_URL="${GEOIP_URL:-https://raw.githubusercontent.com/Loyalsoldier/geoip/release/text/cn.txt}"
CONFIG_OUT="${MOSDNS_CONFIG:-/etc/mosdns/config.yaml}"

export MOSDNS_LOG_LEVEL="${MOSDNS_LOG_LEVEL:-warn}"
export MOSDNS_CACHE_SIZE="${MOSDNS_CACHE_SIZE:-500000}"
export MOSDNS_LAZY_CACHE_TTL="${MOSDNS_LAZY_CACHE_TTL:-604800}"
export MOSDNS_DUMP_INTERVAL="${MOSDNS_DUMP_INTERVAL:-600}"
export MOSDNS_CN_CONCURRENT="${MOSDNS_CN_CONCURRENT:-2}"
export MOSDNS_LISTEN="${MOSDNS_LISTEN:-:53}"
export MOSDNS_ADGUARD_ADDR="${MOSDNS_ADGUARD_ADDR:-127.0.0.1:5353}"

CN_DNS_UPSTREAMS="${CN_DNS_UPSTREAMS:-180.76.76.76,223.5.5.5}"
CN_DNS_PROTOCOL="${CN_DNS_PROTOCOL:-udp}"

mkdir -p /etc/mosdns

if [ ! -s "$GEOIP_FILE" ] || [ "$(wc -l < "$GEOIP_FILE" 2>/dev/null || echo 0)" -lt 100 ]; then
  echo "[mosdns] 下载大陆 IP 库 -> $GEOIP_FILE"
  wget -qO "$GEOIP_FILE" "$GEOIP_URL" || {
    echo "[mosdns] 警告: IP 库下载失败，使用最小占位库" >&2
    printf '%s\n' '127.0.0.0/8' '10.0.0.0/8' '172.16.0.0/12' '192.168.0.0/16' > "$GEOIP_FILE"
  }
fi

if [ ! -e /etc/mosdns/chnroute.txt ]; then
  ln -sf "$(basename "$GEOIP_FILE")" /etc/mosdns/chnroute.txt 2>/dev/null || true
fi

export MOSDNS_CN_UPSTREAMS_YAML
MOSDNS_CN_UPSTREAMS_YAML=$(render_mosdns_upstreams "$CN_DNS_UPSTREAMS" "$CN_DNS_PROTOCOL")

echo "[mosdns] 渲染配置 (国内上游: $CN_DNS_UPSTREAMS, 回落: $MOSDNS_ADGUARD_ADDR)"
# 仅替换 MOSDNS_* 变量，保留 $forward_cn 等 MosDNS 插件引用
envsubst '$MOSDNS_LOG_LEVEL $MOSDNS_CACHE_SIZE $MOSDNS_LAZY_CACHE_TTL $MOSDNS_DUMP_INTERVAL $MOSDNS_CN_CONCURRENT $MOSDNS_CN_UPSTREAMS_YAML $MOSDNS_ADGUARD_ADDR $MOSDNS_LISTEN' \
  < /docker/mosdns/config.yaml.template > "$CONFIG_OUT"

echo "[mosdns] 启动..."
exec mosdns start -c "$CONFIG_OUT" -d /etc/mosdns
