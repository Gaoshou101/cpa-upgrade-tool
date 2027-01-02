# cpa-upgrade-tool

CLIProxyAPI (CPA) 与 CPA Manager Plus (CPAMP) 远端 VPS 原生二进制一键安装、升级与运维综合管理工具箱。

## CPAMP 升级与迁移

- 保留 1.x 时运行 `bash upgrade.sh`，选 **1 → 3**。只接受同架构、版本名完全对应的稳定 1.x Linux 包，拒绝未知本地版本和降级。使用 Python 3 查询最近 100 个 Release，API 不可用时检查前三页 HTML。找不到匹配包会停止。全新安装默认用 v1.14.15 的安装器。仅操作面板不会修复已不兼容的 CPA。
- **安装全部、升级全部**及检测到旧面板时的 CPA 单项操作锁定 [CPA v8.1.44](https://github.com/router-for-me/CLIProxyAPI/releases/tag/v8.1.44)。直接查询指定 tag，API 不可用时只查该 tag 的 HTML 资产，按架构和变体精确匹配并校验内置 SHA-256。缺包或校验失败即停止。全新安装拒绝覆盖已有二进制，升级要求能从二进制读到稳定版本，拒绝降级。已有 v8.2.0 或更新版本时请规划面板迁移。
- **单独安装或升级 CPA** 检查常见面板目录、命令、进程和 systemd 单元。未发现时仍需确认无本机或远端 1.x 依赖，输入 y 才跟随最新版本，回车默认锁定。自定义路径、容器、其他用户或远端依赖可能漏检，旧目录残留也可能触发保护。
- **兼容范围**依据 [v8.1.44 路由源码](https://github.com/router-for-me/CLIProxyAPI/blob/v8.1.44/internal/api/server_management.go) 和 [v8.2.0 变更](https://github.com/router-for-me/CLIProxyAPI/pull/9463)。v8.1.44 需配置有效管理密钥才能启用内置 `/v0/management`，v8.2.0 仅保留部分插件操作。新装 v8 使用示例的 `management.secret-key`，默认只允许本机管理。跨主机访问请单独核对网络和访问控制。未验证全部面板功能或真实服务升级。
- 跨代迁移使用独立的 **主菜单 4**，只支持 Linux amd64/arm64、系统级 `cpa-manager-plus.service`、官方 `/opt/cpa-manager-plus/runtime/cpa-manager-plus_v1.*_linux_<架构>/` 和外部 CPA v8。需运行中的服务打开 `/opt/cpa-manager-plus/data/usage.sqlite`，同目录有 `data.key`。Docker、run.sh、用户级 systemd、托管 CPA、自定义路径和已有 v2 或迁移状态均请走[官方迁移流程](https://cpamp-docs.seakee.dev/en/operations/update.html)。不要改目录或伪装服务绕过检查。
- 先安排停机窗口，暂停写入，停服冷备整个 1.x 目录、服务配置、密钥、外部 CPA 配置及凭据到独立受保护存储，校验备份并演练恢复，再启动原服务供检测。确认有足够空间容纳新库、备份和临时文件。独立备份由操作者验证。用 root 运行已审阅的本地脚本，选 4。脚本从 GitHub 直连下载 [v2.0.4](https://github.com/cpamp-hq/cpamp/releases/tag/v2.0.4) native 包，以内置官方 SHA-256 校验后运行 [cpampctl migrate-from-v1](https://github.com/cpamp-hq/cpamp/blob/v2.0.4/bin/native/cpampctl.sh)。预演只生成计划，回车取消。
- 核对源、目标和服务后输入 `MIGRATE-1-TO-2`。官方工具停服后执行实际 schema 预检、生成备份包、迁移到独立的 `/opt/cpamp/data`、对账并检查服务。保留原目录、输出的工具路径、备份和 `/var/lib/cpamp-v2-upgrade`。通过 SSH 本地转发访问 `http://127.0.0.1:18317/.well-known/cpamp-bootstrap/ui`，用原管理员密钥完成对账、选择 External、核验历史和路由后再激活并切换流量。不要执行 initialize。
- 失败时先检查官方输出、服务状态和 manifest。若尚未生成状态，确认旧服务是否已由官方恢复。需要回退时先冻结流量，保留 v2 数据，按输出用已验证的工具执行 `sudo /实际路径/cpampctl migrate-from-v1 --state-dir /var/lib/cpamp-v2-upgrade --rollback`，核验旧服务和原库后恢复流量。回退不合并 v2 新写入。严禁让 1.x 打开 v2 库、手工并行启动或清空状态重试。后续 v2 使用官方更新机制。

离线回归运行 `bash tests/offline.sh`。模拟下载和官方工具，无需运行真实服务。

## ✨ 功能特性

### 1. 全新一键安装部署
- **CPA 快速原生安装**：
  - 按所选通道获取 GitHub Release 二进制包（自动识别 GLIBC 默认动态插件版与 musl/OpenWrt `no-plugin` 静态便携版）；
  - 自动创建并注册 `systemctl --user` 守护服务，配置 `default.target` 实现开机常驻；
  - 自动补齐初始 `config.yaml` 配置文件与端口设置（默认 `:8317`）。
- **CPAMP 面板标准化安装**：
  - 自动对齐官方一键安装器（`install-cpamp.sh`）进行原生标准部署；
  - 自动配置 `run.sh` 启动脚本、PID 管理与数据目录隔离。

### 2. 智能版本升级维护
- **动态资产名匹配与空壳 Release 自动回退**：
  - 独立 CPA 最新版通道从 GitHub Releases 列表匹配当前架构（`amd64`/`x86_64`、`aarch64`/`arm64`）与变体（`default` / `no-plugin`）的真实安装包名与下载链接，兼容上游包名格式变更；
  - **独立 CPA 最新版通道防上游 CI 失败 404**：当上游最新 Release 标签（如正在打包或 GitHub Actions 构建失败导致无预编译包的空壳 Release）缺失对应平台二进制时，自动告警并平滑回退至最新可用 Release 版本；
  - **双通道防限流**：优先通过 GitHub API 解析，遇匿名 API 限流（403）或无 Python 环境时自动切换 Web `expanded_assets` 通道解析。
- **本地版本比对与防重复下载**：
  - 自动探测本地已安装的 CPA / CPAMP 真实版本号并与远端最新可用版本比对；若本地已是最新可用版本，默认可一键跳过重复下载。
- **灵活备份策略**：
  - **备份后升级**：自动对二进制、配置文件、SQLite 数据库及 `data.key` 进行快照冷备，启动异常自动回滚。
  - **无备份直接升级 (小硬盘深度瘦身模式)**：
    - 升级时不生成额外的历史快照副本，并自动清理历史 `.bak.*` 二进制备份；
    - 升级成功并完成健康检查后，**自动清理 `runtime/` 历史版本残留目录**（只保留当前最新版本）；
    - **自动清空 `downloads/` 安装包缓存**，彻底释放硬盘空间！
- **5 级高容错路径探测**：
  - 优先从运行中进程（`/proc/<pid>/exe`）精准嗅探；
  - 自动从 systemd 配置解析 `ExecStart`；
  - 自动适配官方默认安装目录（`~/cliproxyapi/` 与 `~/cpa-manager-plus/`），并自动过滤 `/usr/local/bin/` 下的 Shell Wrapper 脚本；
  - 支持手动输入目录自动嗅探其内部二进制。
- **双模进程平滑热启**：
  - 优先采用 systemd 优雅停启；
  - 无 systemd 单元时无缝接管官方 `run.sh` 与 `cpa-manager-plus.pid`，无需手动改写服务配置。

### 3. 密钥自动提取与高亮大字报
- **CPA 安装/升级完成**：自动提取并在终端以高亮表格输出 **CPA Management Key** 与服务端口，方便后续直接对接面板。
- **CPAMP 安装/升级完成**：自动提取并在终端高亮输出 **CPAMP 管理员密钥** 与登录地址，避免在繁杂的日志中苦苦翻找。
- **全部安装完成**：自动汇总两大核心凭据，生成一目了然的凭据清单。

---

## 🚀 快速使用 (VPS 一键运行)

### 常用一键脚本：

```bash
bash <(curl -fsSL https://raw.githubusercontent.com/Gaoshou101/cpa-upgrade-tool/main/upgrade.sh)
```

*(国内 VPS 网络不畅时可使用加速镜像)*：
```bash
bash <(curl -fsSL https://gh.jasonzeng.dev/https://raw.githubusercontent.com/Gaoshou101/cpa-upgrade-tool/main/upgrade.sh)
```

---

## 📋 菜单交互演示

```text
==============================================================
      CLIProxyAPI & CPA Manager Plus 综合管理工具箱            
==============================================================
1. 智能版本升级 (支持 CPA/CPAMP、动态包名匹配、空 Release 自动回退、备份/无备份模式)
2. 全新一键安装 (支持 CPA 原生/守护、CPAMP 标准化安装、密钥大字报输出)
3. 退出
4. CPAMP 1.x → 2.0.4 原生 systemd 迁移（默认仅预演）
请选择操作 [1-4] (默认 1):

[升级子菜单]
1. 升级全部 (CPA + CPAMP 1.x)
2. 仅升级 CLIProxyAPI (CPA)
3. 仅升级 CPA Manager Plus (CPAMP)
4. 返回上一层
  └─ 二级选项：1. 备份后升级 (安全回滚) / 2. 无备份直接升级 (小硬盘专属)

[安装子菜单]
1. 安装全部 (CPA + CPAMP 标准套件)
2. 仅安装 CLIProxyAPI (CPA 网关)
3. 仅安装 CPA Manager Plus (CPAMP 面板)
4. 返回上一层
```
