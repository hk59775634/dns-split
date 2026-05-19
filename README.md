# dns-split

[English](#english) · [中文](#中文)

High-performance DNS split-stack for large VPN deployments: **MosDNS** (front, port 53) performs domestic upstream + GeoIP sniffing fallback; **AdGuard Home** (back, port 5353) applies whitelist filtering and clean overseas resolution.

面向大型 VPN 场景的高性能 DNS 分流：**MosDNS**（前置 :53）负责国内上游 + IP 嗅探回落；**AdGuard Home**（后置 :5353）负责白名单过滤与境外解析。

<p align="center">
  <a href="https://hub.docker.com/r/hk59775634/dns-split-mosdns"><img src="https://img.shields.io/docker/v/hk59775634/dns-split-mosdns?label=mosdns&sort=semver" alt="mosdns"></a>
  <a href="https://hub.docker.com/r/hk59775634/dns-split-adguardhome"><img src="https://img.shields.io/docker/v/hk59775634/dns-split-adguardhome?label=adguardhome&sort=semver" alt="adguardhome"></a>
  <img src="https://img.shields.io/badge/network-host-blue" alt="host network">
  <img src="https://img.shields.io/badge/license-MIT-green" alt="license">
</p>

---

## 中文

### 特性

- **IP 嗅探回落**：国内 DNS 应答 IP 不属于大陆库时，自动丢弃并转 AdGuard Home
- **乐观缓存**：MosDNS `memo_cache` 50 万条 + 7 天 lazy cache
- **零 I/O 后置**：AdGuard Home 关闭 querylog / statistics 写盘
- **白名单 URL 订阅**：`AGH_WHITELIST_URL` 直接写入 `whitelist_filters`，由 AGH 定期拉取
- **Host 网络**：默认 `network_mode: host`，适配 10 万+ 用户 / 30 万+ QPS 场景
- **环境变量驱动**：`.env` 配置国内/境外上游、Web 端口、白名单等

### 架构

```
客户端 → MosDNS :53
           ├─ 命中缓存 → 直接应答
           ├─ 国内上游 → resp_ip ∈ cn_ip → 应答
           └─ 否则 → AdGuard Home :5353
                        ├─ whitelist_filters (URL) + user_rules
                        └─ 境外上游 → 回 MosDNS → 客户端
```

### 快速开始

```bash
git clone https://github.com/hk59775634/dns-split.git
cd dns-split
cp .env.example .env
vim .env

sudo bash deploy.sh --tune-kernel   # 首次推荐：内核调优 + 启动
```

使用 Docker Hub 预构建镜像：

```bash
sudo bash deploy.sh --pull
```

### deploy.sh（统一部署入口）

| 命令 | 说明 |
|------|------|
| `sudo bash deploy.sh` | `docker compose up -d` |
| `sudo bash deploy.sh --tune-kernel` | sysctl/limits 调优后启动 |
| `sudo bash deploy.sh --force-config` | 按 `.env` 重渲染配置 |
| `sudo bash deploy.sh --build` | 本地构建镜像后启动 |
| `sudo bash deploy.sh --pull` | 拉取镜像后启动 |
| `sudo bash deploy.sh --down` | 停止服务 |

### 环境变量

| 变量 | 说明 |
|------|------|
| `CN_DNS_UPSTREAMS` | 国内 DNS（逗号分隔），如 `180.76.76.76` |
| `REMOTE_DNS_UPSTREAMS` | 境外 DNS，如 `1.1.1.1` |
| `REMOTE_DNS_PROTOCOL` | `udp` / `tls` / `https` |
| `AGH_HTTP_ADDRESS` | Web 管理，如 `0.0.0.0:3000` |
| `AGH_WHITELIST_URL` | 白名单订阅 URL |
| `AGH_ADMIN_USER` / `AGH_ADMIN_PASSWORD` | 管理账号 |
| `INIT_CONFIG` | 启动时重渲染 YAML（或用 `--force-config`） |
| `MOSDNS_IMAGE` / `ADGUARD_IMAGE` | 镜像名 |

完整列表见 [.env.example](.env.example)。

**内置自定义规则**（`docker/adguard/user-rules.custom.txt`）：

- 拦截 DoH：`dns.quad9.net`、`dns.google`、`cloudflare-dns.com` → `127.0.0.1`
- 默认拒绝非白名单：`||*^`

### Docker 镜像

```bash
docker pull hk59775634/dns-split-mosdns:latest
docker pull hk59775634/dns-split-adguardhome:latest
```

| 镜像 | 说明 |
|------|------|
| `hk59775634/dns-split-mosdns` | MosDNS + GeoIP 下载 + env 渲染 |
| `hk59775634/dns-split-adguardhome` | AdGuard Home 零 I/O + 白名单 URL |

### 故障排查

| 现象 | 处理 |
|------|------|
| 53 端口占用 | `ss -ulnp \| grep ':53 '`，停用 systemd-resolved 等 |
| 配置未生效 | `sudo bash deploy.sh --force-config` |
| MosDNS 异常 | `docker compose logs mosdns` |
| Web 无法访问 | 检查 `AGH_HTTP_ADDRESS` 与防火墙 3000/tcp |

---

## English

### Features

- **IP-based fallback**: If domestic DNS returns non-China IPs, drop response and forward to AdGuard Home
- **Optimistic cache**: MosDNS `memo_cache` with 500k entries and 7-day lazy cache
- **Zero-disk backend**: AdGuard Home disables querylog and statistics disk I/O
- **Whitelist URL subscription**: `AGH_WHITELIST_URL` is written to `whitelist_filters`; AGH refreshes periodically
- **Host networking**: Default `network_mode: host` for high-QPS VPN workloads
- **Env-driven config**: All major settings via `.env`

### Architecture

```
Client → MosDNS :53
           ├─ cache hit → reply
           ├─ domestic upstream → resp_ip ∈ cn_ip → reply
           └─ else → AdGuard Home :5353
                        ├─ whitelist_filters (URL) + user_rules
                        └─ overseas upstream → MosDNS → client
```

### Quick Start

```bash
git clone https://github.com/hk59775634/dns-split.git
cd dns-split
cp .env.example .env
vim .env

sudo bash deploy.sh --tune-kernel   # recommended for first deploy
```

Pull pre-built images from Docker Hub:

```bash
sudo bash deploy.sh --pull
```

### deploy.sh (single entry point)

| Command | Description |
|---------|-------------|
| `sudo bash deploy.sh` | `docker compose up -d` |
| `sudo bash deploy.sh --tune-kernel` | Apply sysctl/limits, then start |
| `sudo bash deploy.sh --force-config` | Re-render config from `.env` |
| `sudo bash deploy.sh --build` | Build images locally, then start |
| `sudo bash deploy.sh --pull` | Pull images, then start |
| `sudo bash deploy.sh --down` | Stop and remove containers |

### Environment Variables

| Variable | Description |
|----------|-------------|
| `CN_DNS_UPSTREAMS` | Domestic DNS (comma-separated), e.g. `180.76.76.76` |
| `REMOTE_DNS_UPSTREAMS` | Overseas DNS, e.g. `1.1.1.1` |
| `REMOTE_DNS_PROTOCOL` | `udp` / `tls` / `https` |
| `AGH_HTTP_ADDRESS` | Web UI bind, e.g. `0.0.0.0:3000` |
| `AGH_WHITELIST_URL` | Whitelist subscription URL |
| `AGH_ADMIN_USER` / `AGH_ADMIN_PASSWORD` | Admin credentials |
| `INIT_CONFIG` | Re-render YAML on start (or use `--force-config`) |
| `MOSDNS_IMAGE` / `ADGUARD_IMAGE` | Image names |

See [.env.example](.env.example) for the full list.

**Built-in custom rules** (`docker/adguard/user-rules.custom.txt`):

- Block DoH: `dns.quad9.net`, `dns.google`, `cloudflare-dns.com` → `127.0.0.1`
- Block non-whitelist by default: `||*^`

### Docker Images

```bash
docker pull hk59775634/dns-split-mosdns:latest
docker pull hk59775634/dns-split-adguardhome:latest
```

| Image | Description |
|-------|-------------|
| `hk59775634/dns-split-mosdns` | MosDNS + GeoIP download + env rendering |
| `hk59775634/dns-split-adguardhome` | AdGuard Home zero-I/O + whitelist URL |

### Troubleshooting

| Issue | Action |
|-------|--------|
| Port 53 in use | `ss -ulnp \| grep ':53 '`, stop systemd-resolved, etc. |
| Config not applied | `sudo bash deploy.sh --force-config` |
| MosDNS errors | `docker compose logs mosdns` |
| Web UI unreachable | Check `AGH_HTTP_ADDRESS` and firewall port 3000/tcp |

---

## Project Layout / 目录结构

```
dns-split/
├── deploy.sh                 # Unified deploy wrapper → docker compose
├── docker-compose.yml
├── .env.example
├── Makefile
├── docker/
│   ├── mosdns/               # MosDNS image
│   └── adguard/              # AdGuard Home image
├── scripts/
│   └── apply-kernel-tuning.sh
├── sysctl/
└── limits/
```

`mosdns/config.yaml` and `adguardhome/AdGuardHome.yaml` are reference templates. **Production config is rendered from Docker image templates + `.env`.**

## Kernel Tuning / 内核调优

For high-QPS hosts:

```bash
sudo bash deploy.sh --tune-kernel
# or
sudo bash scripts/apply-kernel-tuning.sh
```

## Volumes / 数据卷

| Volume | Purpose |
|--------|---------|
| `dns-split_mosdns_data` | MosDNS config, geoip, cache.dump |
| `dns-split_adguard_conf` | AdGuardHome.yaml |
| `dns-split_adguard_work` | AdGuard runtime data |

## License

MIT — see repository for details.

## Author

[hkmo-huang](https://github.com/hk59775634)
