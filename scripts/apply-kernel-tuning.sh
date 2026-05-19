#!/usr/bin/env bash
# 任务 3.1：一键应用宿主机 Linux 内核高性能调优
# 需要 root 权限执行: sudo bash apply-kernel-tuning.sh

set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ROOT_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"

if [[ "${EUID:-$(id -u)}" -ne 0 ]]; then
  echo "请使用 root 运行: sudo $0" >&2
  exit 1
fi

echo "[1/4] 安装 sysctl 调优片段 -> /etc/sysctl.d/99-dns-highperf.conf"
install -m 0644 "${ROOT_DIR}/sysctl/99-dns-highperf.conf" /etc/sysctl.d/99-dns-highperf.conf

echo "[2/4] 安装 limits 调优片段 -> /etc/security/limits.d/99-dns-highperf.conf"
install -m 0644 "${ROOT_DIR}/limits/99-dns-highperf.conf" /etc/security/limits.d/99-dns-highperf.conf

echo "[3/4] 加载 nf_conntrack 模块（若尚未加载）"
modprobe nf_conntrack 2>/dev/null || true

echo "[4/4] 应用 sysctl 参数"
sysctl --system

echo ""
echo "=== 关键参数校验 ==="
sysctl fs.file-max
sysctl net.core.rmem_max net.core.wmem_max
sysctl net.netfilter.nf_conntrack_max 2>/dev/null || echo "nf_conntrack_max: (模块未加载，Host 模式 UDP 53 通常不受影响)"

echo ""
echo "完成。limits 变更需重新登录 shell 或重启 Docker/服务后生效。"
echo "当前 shell 软限制: $(ulimit -n)"
