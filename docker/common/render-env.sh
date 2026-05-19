#!/bin/sh
# 公共：从环境变量生成 YAML 片段

trim() { echo "$1" | sed 's/^[[:space:]]*//;s/[[:space:]]*$//'; }

# 若未含协议前缀则补全，例如 180.76.76.76 -> udp://180.76.76.76
format_upstream_addr() {
  addr=$(trim "$1")
  default_proto="${2:-udp}"
  case "$addr" in
    *://*) printf '%s' "$addr" ;;
    *) printf '%s://%s' "$default_proto" "$addr" ;;
  esac
}

# 输入: 逗号分隔 IP/URL 列表，默认协议
# 输出: MosDNS forward upstreams YAML 块（含缩进 indent）
render_mosdns_upstreams() {
  list="${1:-}"
  default_proto="${2:-udp}"
  indent="${3:-        }"
  old_ifs=$IFS
  IFS=','
  for item in $list; do
    item=$(trim "$item")
    [ -z "$item" ] && continue
    addr=$(format_upstream_addr "$item" "$default_proto")
    printf '%s- addr: %s\n' "$indent" "$addr"
  done
  IFS=$old_ifs
}

# 输入: 逗号分隔列表 + 协议 -> AdGuard upstream_dns YAML 行
render_adguard_upstreams() {
  list="${1:-}"
  default_proto="${2:-tls}"
  indent="${3:-    }"
  old_ifs=$IFS
  IFS=','
  for item in $list; do
    item=$(trim "$item")
    [ -z "$item" ] && continue
    addr=$(format_upstream_addr "$item" "$default_proto")
    printf '%s- %s\n' "$indent" "$addr"
  done
  IFS=$old_ifs
}

# 生成 AdGuard bootstrap_dns 列表
render_adguard_bootstrap() {
  list="${1:-}"
  indent="${2:-    }"
  old_ifs=$IFS
  IFS=','
  for item in $list; do
    item=$(trim "$item")
    [ -z "$item" ] && continue
    case "$item" in
      *://*) item=${item#*://}; item=${item%%/*}; item=${item%%:*} ;;
    esac
    printf '%s- %s\n' "$indent" "$item"
  done
  IFS=$old_ifs
}

# bcrypt 哈希（需 python3 + bcrypt）
agh_password_hash() {
  python3 -c 'import sys, bcrypt; print(bcrypt.hashpw(sys.argv[1].encode(), bcrypt.gensalt(rounds=10)).decode())' "$1" 2>/dev/null
}

# 从文件生成 AdGuard user_rules YAML 数组项
render_agh_user_rules_yaml() {
  file="${1:-/docker/adguard/user-rules.custom.txt}"
  indent="${2:-  }"
  while IFS= read -r line || [ -n "$line" ]; do
    line=$(trim "$line")
    case "$line" in
      ''|\#*) continue ;;
    esac
    esc=$(printf '%s' "$line" | sed "s/'/''/g")
    printf '%s- '\''%s'\''\n' "$indent" "$esc"
  done < "$file"
}

# 生成 whitelist_filters YAML 块
render_agh_whitelist_filters_yaml() {
  url="${1:-}"
  name="${2:-Node Whitelist}"
  id="${3:-100}"
  indent="${4:-  }"
  if [ -z "$url" ]; then
    printf '[]\n'
    return
  fi
  esc_url=$(printf '%s' "$url" | sed 's/"/\\"/g')
  printf '%s- enabled: true\n' "$indent"
  printf '%s  url: "%s"\n' "$indent" "$esc_url"
  printf '%s  name: %s\n' "$indent" "$name"
  printf '%s  id: %s\n' "$indent" "$id"
}

# 白名单模式：关闭默认广告过滤列表
render_agh_filters_yaml() {
  whitelist_mode="${1:-false}"
  indent="${2:-  }"
  if [ "$whitelist_mode" = "true" ]; then
    printf '%s- enabled: false\n' "$indent"
    printf '%s  url: https://adguardteam.github.io/HostlistsRegistry/assets/filter_1.txt\n' "$indent"
    printf '%s  name: AdGuard DNS filter\n' "$indent"
    printf '%s  id: 1\n' "$indent"
    printf '%s- enabled: false\n' "$indent"
    printf '%s  url: https://adguardteam.github.io/HostlistsRegistry/assets/filter_2.txt\n' "$indent"
    printf '%s  name: AdAway Default Blocklist\n' "$indent"
    printf '%s  id: 2\n' "$indent"
  else
    printf '%s- enabled: true\n' "$indent"
    printf '%s  url: https://adguardteam.github.io/HostlistsRegistry/assets/filter_1.txt\n' "$indent"
    printf '%s  name: AdGuard DNS filter\n' "$indent"
    printf '%s  id: 1\n' "$indent"
    printf '%s- enabled: false\n' "$indent"
    printf '%s  url: https://adguardteam.github.io/HostlistsRegistry/assets/filter_2.txt\n' "$indent"
    printf '%s  name: AdAway Default Blocklist\n' "$indent"
    printf '%s  id: 2\n' "$indent"
  fi
}

