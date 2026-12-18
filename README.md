# Actions-OpenWrt-RTL9617C（天邑 TYFZA1 2.5G ASIC 精简版）

用 GitHub Actions 在线编译 **Realtek RTL9617C（Taurus）** 10G-PON 光猫的原生 OpenWrt 固件（Linux 6.18），机型锁定为 **`tianyi_tyfza1_2p5g_asic`（天邑 TYFZA1 2.5G ASIC / UMM1001M）**，并已**全部移除附加插件**，只保留 RTL9617C 原生硬件栈、中文 LuCI 与基础网络组件。

本仓库 fork 自 [`dhxdltx/Actions-OpenWrt-RTL9617C`](https://github.com/dhxdltx/Actions-OpenWrt-RTL9617C)，源码、feeds 与机型定义来自上游 [`lyq1996/rtl9617c-openwrt`](https://github.com/lyq1996/rtl9617c-openwrt)（默认分支 `refactor`，已内置 [`crysister/rtl9617c-packages`](https://github.com/crysister/rtl9617c-packages) 聚合源），同时兼容切换至 [`crysister/rtl9617c-immortalwrt`](https://github.com/crysister/rtl9617c-immortalwrt)。

一共三个 workflow，各管一件事：

| Workflow | 干什么 | 什么时候用 |
|---|---|---|
| **Toolchain Builder** | 只编工具链（约 20~40 分钟），结果存进缓存 | 上游升了 GCC / 改了 `toolchain/`，或者想提前把工具链准备好 |
| **RTL9617C OpenWrt Builder** | 编固件并发布 Release（tag 前缀 `rtl9617c-`） | 平时编固件都走这个 |
| **Update Checker** | 每 6 小时自动检查 `lyq1996/rtl9617c-openwrt@refactor` 新提交并提醒（不自动触发构建） | 自动巡检或手动检查上游更新 |

工具链编一次可以一直复用，固件构建会自动跳过那一段。两者通过**工具链指纹**（`.github/scripts/toolchain-fingerprint.sh`）对上同一份缓存。

---

## 快速开始

### 平时编固件

1. 打开本仓库的 **Actions** 页面，左侧选 **RTL9617C OpenWrt Builder**
2. 点 **Run workflow**，核对参数（默认分支 `main`）：
   - **source**：默认 `lyq1996/rtl9617c-openwrt`（也可选 `crysister/rtl9617c-immortalwrt` 或 `fork`）
   - **branch**：默认 `auto`，**按 `source` 自动切换**（`lyq1996` → `refactor`，`crysister` → `master`），无需手动修改；需要编指定分支时才手填覆盖
   - **soc**：`rtl9617c`
   - **profile**：已锁定为 `tianyi_tyfza1_2p5g_asic`（下拉仅此一项）
   - **profile_custom**：留空即可；填了会覆盖上面的选择（`ALLOWED` 校验只放行 `tianyi_tyfza1_2p5g_asic`）
   - **config_file**：`auto`（自动加载 `configs/rtl9617c.config`）
   - **reuse_toolchain**：`true`（默认）= 命中缓存跳过工具链；`false` = 强制重编工具链
3. 跑完后在 **Releases** 里下载 `sysupgrade.itb` / `-recovery.itb`，或在本轮 Actions 页面底部下载 Artifacts

### 想单独先把工具链编好

1. Actions 页面左侧选 **Toolchain Builder**
2. 点 **Run workflow**（在默认分支 `main` 上运行，缓存可被全仓库所有分支共享）：
   - **source / branch**：与固件构建保持一致（`branch` 保持 `auto` 即可按 `source` 自动匹配）
   - **soc**：`rtl9617c`
   - **force_rebuild**：`false`（默认）= 已有缓存则跳过；`true` = 强制重编
3. 编完缓存就存好了，之后跑 **RTL9617C OpenWrt Builder** 会自动命中

---

## 机型说明

| `profile` | 型号 | 硬件与专属包说明 |
|---|---|---|
| `tianyi_tyfza1_2p5g_asic` | 天邑 Tianyi TYFZA1 (2.5G ASIC) | 10G PON + 2.5G 口 + **Wi-Fi 6 WFO 硬件加速**（`wpad-mbedtls`、`kmod-rtw89-8852ce`、`kmod-rtw89-8192xbe`、`kmod-rtl9617c-wfo` 由 `image/Makefile` 的 `DEVICE_PACKAGES` 自动并入）+ **原生 ARM64 FXS 电话口与 H.248 语音网关**（本配置统一启用 `kmod-rtl9617c-fxs`、`rtl9617c-fxs-tools`、`luci-app-rtl9617c-fxs`、`rtl9617c-fxs-h248` 及中文包） |

构建采用 `rtl9617c/generic` + `PER_DEVICE_ROOTFS=y` + `MULTI_PROFILE=y`，只勾选 `tianyi_tyfza1_2p5g_asic` 单台设备；workflow 会硬校验机型选择，避免误编其他机型或漏掉设备专属驱动包。

---

## 固件内容

### 保留（RTL9617C 原生硬件栈 + 基础组件）

- **10G-PON 原生协议栈**：`rtl9617c-pon-control`（C11 + Rust OMCI/OAM）+ `luci-app-rtl9617c-pon`（光功率 DDMI 遥测、LOID/SN 认证、CPU 调频、IPTV & 组播页）
- **双核 800 MHz PE0/PE1 协处理器卸载**：`rtl9617c-pe-offload` + `luci-app-rtl9617c-pe`（FQ-CoDel / IPSec ESP / SRv6 / IPTV 组播硬件直发 / 闲时自动关钟省电）
- **智能硬件流控与首包 DPI（v2）**：`luci-app-rtl9617c-qos-v2`（TLS/QUIC SNI 首包识别、8-VoQ 硬件队列、POL2 硬件限速与流量审计；与 v1 互斥）
- **原生 FXS 电话口 + H.248 语音网关**：`kmod-rtl9617c-fxs`、`rtl9617c-fxs-tools`、`luci-app-rtl9617c-fxs`、`rtl9617c-fxs-h248`
- **Wi-Fi 6 WFO 硬件加速**：`kmod-rtw89-8852ce`、`kmod-rtw89-8192xbe`、`kmod-rtl9617c-wfo`、`wpad-mbedtls`
- **IPTV v2 融合套件**：`luci-app-rtl9617c-iptv-v2`（PE 0-CPU M2U 多播保活 + `rtl9617c-iptv-msd` 快速换台 / RTSP 转 HTTP 单播；`WITH_RTP2HTTPD` 已显式关闭）
- **状态页温度挂件**：`luci-app-rtl9617c-status-temp`（来自 `rtl9617c_toys` feed）
- **基础网络与调试组件**：硬件转发 / L2-L3 FE 流表卸载（`kmod-nf-flow`、`kmod-nft-offload`、`kmod-nft-bridge`、`kmod-nft-tproxy`）、`kmod-wireguard`、`kmod-tcp-bbr`、`kmod-sched-cake`、iptables/nftables 相关模块、`ip-full`、`curl`、`iperf3`、`ethtool`、`htop`、`mtr-nojson`、`socat`、`conntrack` 等
- **中文 LuCI**：`luci-theme-argon` 及 base / firewall / package-manager / rtl9617c 应用中文语言包
- **IPTV 列表**：随 `files/` 打入固件的 `/www/iptv.m3u8`（访问 `http://192.168.1.1/iptv.m3u8`）

### 已移除（所有附加插件）

以下插件/第三方 feed 的编译内容已全部删除，且 `.github/required-packages.txt` 用 `!` 前缀硬性禁止启用，防止回流：

| 已移除项 | 原来源 |
|---|---|
| `luci-app-frpc` / `frpc` | 官方 feed 附加插件 |
| `luci-app-zerotier` / `zerotier` | 官方 feed + `immortalwrt/luci` 稀疏拉取 |
| `luci-app-homeproxy` / `sing-box-tiny` | 官方 feed + `immortalwrt/homeproxy` |
| `luci-app-gecoosac` / `gecoosac` | `laipeng668/luci-app-gecoosac` |
| `luci-app-upnp` | 官方 feed 附加插件 |
| FTTR 套件：`openwrt-fttr` / `luci-app-fttr` / `kmod-tyfza1-cane-fpga` | `LazuliKao/openwrt-fttr` + `crysister/luci-app-rtl9617c-fttr` |
| IPK/APK 安装器：`pkg-installer` / `luci-app-pkg-installer` | `dhxdltx/IPK-installer` |
| `luci-app-squishybird` | `dhxdltx/luci-app-squishybird` |
| `luci-app-filebrowser` | 官方 feed 附加插件 |

`diy-part1.sh` 不再 clone 任何第三方 feed 或插件源码，只保留一处上游 `image/Makefile` 包名拼写修正（`conntrack-tools` → `conntrack`）。

---

## 目录说明

| 路径 | 作用 |
|---|---|
| `.github/workflows/openwrt-builder.yml` | **固件构建**（拉源码 → `diy-part1.sh` → feeds 与 submodule → 配置 → 锁定机型 → 校验关键包 → 工具链/下载缓存 → 编译 → 发布 Release） |
| `.github/workflows/toolchain-builder.yml` | **工具链构建**（只编 `tools/` + 工具链并存缓存） |
| `.github/workflows/update-checker.yml` | 上游提交定时巡检（每 6 小时检查，只发 Summary 提醒，不自动触发构建） |
| `.github/actions/build-env/action.yml` | 宿主机编译环境准备（apt 依赖 + `clang`/`lld`/`llvm` + Rust `aarch64-unknown-linux-musl` + 时区 + `/workdir`） |
| `.github/scripts/toolchain-fingerprint.sh` | **工具链指纹算法**，两个构建 workflow 共用 |
| `.github/required-packages.txt` | `defconfig` 后的必选包与禁装包（`!` 前缀）硬校验清单 |
| `configs/rtl9617c.config` | RTL9617C 基准配置（原生硬件栈 + 中文 LuCI + 基础网络组件，无附加插件） |
| `configs/release.config` | 额外网络增强包（BBR / CAKE / flow offload / WireGuard / tproxy 等），自动叠加 |
| `diy-part1.sh` | feeds update 前只做上游 `image/Makefile` 的 `conntrack-tools` 拼写修正，不拉取任何插件 |
| `diy-part2.sh` | 配置加载后设置默认时区 `Asia/Shanghai` 并校验 `files/www/iptv.m3u8` |
| `files/www/iptv.m3u8` | 自定义 IPTV 直播列表，打包至固件 `/www/iptv.m3u8` |
| `.config` | 与 `configs/rtl9617c.config` 同步的兜底配置 |

---

## 客制化与编译依赖注意点

### 1. 默认值策略（`diy-part2.sh`）

| 项目 | 行为 |
|---|---|
| 时区 | 修改为 **Asia/Shanghai (`CST-8`)** |
| IPTV 列表 | 校验并带入 `/www/iptv.m3u8` |
| 默认 LAN / 主机名 / 版本号 | 保持上游默认（`192.168.1.1` / `OpenWrt`） |
| CPU 默认频率 | 遵循上游首启脚本默认锁定 **1000 MHz**（稳定性优先，可在 LuCI 中按需调整 OPP 档位） |

### 2. RTL9617C 专属宿主机工具链依赖（已在 `build-env` 自动配置）

- **Rust `cargo` + `aarch64-unknown-linux-musl`**：`rtl9617c-pon-control` 编译原生 Rust OMCI 库所需。
- **`clang` + `lld` + `llvm`**：`rtl9617c-wfo-firmware` 每次构建从源码实时编译 Taroko MIPS32 无线卸载固件 `pe-radio.bin` 所需。

### 3. 缓存机制

- **工具链缓存（`toolchain-v3-<fingerprint>`）**：缓存 `staging_dir/host`、`staging_dir/toolchain-*`、`build_dir/toolchain-*`、`build_dir/host` 四块目录，并在恢复后将戳记统一推进到未来 6 小时，确保命中后真正跳过 tools 与工具链编译（省 20~40 分钟）。
- **下载缓存（`dl-<hash>`）**：只对 `.config` 中非注释生效行做 `LC_ALL=C sort | md5sum` 计算 key，避免 feeds 包增删导致缓存频繁失效；清理残缺文件限定在 `dl/` 顶层，避免误删 `dl/go-mod-cache/`。

---

## 致谢

- [dhxdltx/Actions-OpenWrt-RTL9617C](https://github.com/dhxdltx/Actions-OpenWrt-RTL9617C) —— 本仓库上游模板
- [lyq1996/rtl9617c-openwrt](https://github.com/lyq1996/rtl9617c-openwrt) —— RTL9617C 原生 Linux 6.18 OpenWrt 主树
- [crysister/rtl9617c-packages](https://github.com/crysister/rtl9617c-packages) —— RTL9617C 全栈硬件卸载、PON/PE/QoS-v2/FXS（含 H.248 语音网关）/WFO 软件包源
- [P3TERX/Actions-OpenWrt](https://github.com/P3TERX/Actions-OpenWrt) —— GitHub Actions workflow 模板

## License

[MIT](./LICENSE)
