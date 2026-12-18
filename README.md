# Actions-OpenWrt-RTL9617C（天邑 TYFZA1 2.5G ASIC · MaoFan 主题版）

用 GitHub Actions 在线编译 **Realtek RTL9617C（Taurus）** 10G-PON 光猫的原生 OpenWrt 固件（Linux 6.18），机型锁定为 **`tianyi_tyfza1_2p5g_asic`（天邑 TYFZA1 2.5G ASIC / UMM1001M）**。固件使用 **MaoFan（猫点饭）主题与家庭网络仪表盘**，并保留 **UPnP、FTTR 套件、IPK/APK 安装器、filebrowser** 四个附加插件。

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

### 1. 主题与仪表盘：MaoFan（替代 Argon）

来源 [`huladabang/luci-theme-maofan`](https://github.com/huladabang/luci-theme-maofan)，在 `diy-part1.sh` 中固定拉取 **`v1.3.0`** 并拷入 `package/maofan/`，共 4 个包：

- `luci-theme-maofan`：现代极简主题外壳（跟随系统深浅色 / 桌面折叠图标栏 / 全屏随机必应 4K 壁纸 + 毛玻璃登录页 / 全面统一 LuCI 原生二级页面）
- `luci-app-maofan`：家庭网络仪表盘（实时 KPI、SVG 连接流向关系图、实时连接明细、终端详情抽屉与静态 IP 分配、RFC 5780 STUN NAT 探测、流量趋势、配置备份恢复与在线升级）
- `maofan-data`：纯 ucode `maofan-collector` 后台采集守护进程（`/tmp` 内存盘、低频落盘）
- `maofan-stun`：纯 C 静态 STUN 探测工具（`/usr/libexec/maofan-stun`）

默认主题由 `files/etc/uci-defaults/99-luci-theme-maofan` 在首次启动 / sysupgrade 后自动设为 `/luci-static/maofan`；不再编译 `luci-theme-argon`（`.github/required-packages.txt` 用 `!luci-theme-argon` 防止回流）。未启用 `nlbwmon`，仪表盘会自动回退到内核 `conntrack` 做单设备流量统计，零额外依赖。

### 2. 保留的附加插件

| 插件 | 包 | 来源 |
|---|---|---|
| **UPnP** | `luci-app-upnp`、`luci-i18n-upnp-zh-cn` | 官方 luci / packages feed |
| **filebrowser** | `luci-app-filebrowser`、`luci-i18n-filebrowser-zh-cn` | 官方 luci / packages feed |
| **FTTR 套件** | `openwrt-fttr`、`luci-app-fttr`、`kmod-tyfza1-cane-fpga`、`squashfs-tools-unsquashfs`（平台选择 `CONFIG_FTTR_PLATFORM_TIANYI_TYFZA1=y`；备用 `tyfza1-fttr-olt` 关闭） | `LazuliKao/openwrt-fttr` @ `main` + `crysister/luci-app-rtl9617c-fttr` @ `package`，以 `src-link` 注入 |
| **IPK/APK 安装器** | `luci-app-pkg-installer`、`pkg-installer`、`pkg-installer-apk` | `dhxdltx/IPK-installer`，以 `src-git ipk_installer` 注入 |

> 提示：`fengUi/PonWRT-TYFZA1-FTTR` 仅作为 `tyfza1-fttr-olt` 的备用源被 `diy-part1.sh` 拉取并裁剪其余目录；它与 `luci-app-fttr` 不能同时开启。

### 3. 保留（RTL9617C 原生硬件栈 + 基础组件）

- **10G-PON 原生协议栈**：`rtl9617c-pon-control`（C11 + Rust OMCI/OAM）+ `luci-app-rtl9617c-pon`（光功率 DDMI 遥测、LOID/SN 认证、CPU 调频、IPTV & 组播页）
- **双核 800 MHz PE0/PE1 协处理器卸载**：`rtl9617c-pe-offload` + `luci-app-rtl9617c-pe`（FQ-CoDel / IPSec ESP / SRv6 / IPTV 组播硬件直发 / 闲时自动关钟省电）
- **智能硬件流控与首包 DPI（v2）**：`luci-app-rtl9617c-qos-v2`（TLS/QUIC SNI 首包识别、8-VoQ 硬件队列、POL2 硬件限速与流量审计；与 v1 互斥）
- **原生 FXS 电话口 + H.248 语音网关**：`kmod-rtl9617c-fxs`、`rtl9617c-fxs-tools`、`luci-app-rtl9617c-fxs`、`rtl9617c-fxs-h248`
- **Wi-Fi 6 WFO 硬件加速**：`kmod-rtw89-8852ce`、`kmod-rtw89-8192xbe`、`kmod-rtl9617c-wfo`、`wpad-mbedtls`
- **IPTV v2 融合套件**：`luci-app-rtl9617c-iptv-v2`（PE 0-CPU M2U 多播保活 + `rtl9617c-iptv-msd` 快速换台 / RTSP 转 HTTP 单播；`WITH_RTP2HTTPD` 已显式关闭）
- **状态页温度挂件**：`luci-app-rtl9617c-status-temp`（来自 `rtl9617c_toys` feed）
- **基础网络与调试组件**：硬件转发 / L2-L3 FE 流表卸载（`kmod-nf-flow`、`kmod-nft-offload`、`kmod-nft-bridge`、`kmod-nft-tproxy`）、`kmod-wireguard`、`kmod-tcp-bbr`、`kmod-sched-cake`、iptables/nftables 相关模块、`ip-full`、`curl`、`iperf3`、`ethtool`、`htop`、`mtr-nojson`、`socat`、`conntrack` 等
- **中文 LuCI**：base / firewall / package-manager / rtl9617c 应用中文语言包
- **IPTV 列表**：随 `files/` 打入固件的 `/www/iptv.m3u8`（访问 `http://192.168.1.1/iptv.m3u8`）
- **MaoFan 默认主题**：`/etc/uci-defaults/99-luci-theme-maofan` 将 `luci.main.mediaurlbase` 设为 `/luci-static/maofan`

### 4. 仍保持移除

以下插件未启用，`.github/required-packages.txt` 用 `!` 前缀硬性禁止启用，防止回流：

| 仍移除项 | 原来源 |
|---|---|
| `luci-app-frpc` / `frpc` | 官方 feed 附加插件 |
| `luci-app-zerotier` / `zerotier` | 官方 feed + `immortalwrt/luci` 稀疏拉取 |
| `luci-app-homeproxy` / `sing-box-tiny` | 官方 feed + `immortalwrt/homeproxy` |
| `luci-app-gecoosac` / `gecoosac` | `laipeng668/luci-app-gecoosac` |
| `luci-app-squishybird` | `dhxdltx/luci-app-squishybird` |
| `luci-theme-argon` | 已替换为 MaoFan 主题 |

`diy-part1.sh` 只拉取 FTTR 所需的 3 个 feed、IPK 安装器 feed 和 MaoFan 主题源码，并保留一处上游 `image/Makefile` 包名拼写修正（`conntrack-tools` → `conntrack`）。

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
| `configs/rtl9617c.config` | RTL9617C 基准配置（原生硬件栈 + MaoFan 主题 + UPnP / filebrowser / FTTR / IPK 安装器） |
| `configs/release.config` | 额外网络增强包（BBR / CAKE / flow offload / WireGuard / tproxy / UPnP 等），自动叠加 |
| `diy-part1.sh` | feeds update 前：修正 `conntrack-tools`、拉取 FTTR feed 与 IPK 安装器 feed、克隆 MaoFan 主题到 `package/maofan/` |
| `diy-part2.sh` | 配置加载后设置默认时区 `Asia/Shanghai`，校验 `files/www/iptv.m3u8` 与 MaoFan 默认主题脚本 |
| `files/www/iptv.m3u8` | 自定义 IPTV 直播列表，打包至固件 `/www/iptv.m3u8` |
| `files/etc/uci-defaults/99-luci-theme-maofan` | 首次启动 / sysupgrade 后将默认 LuCI 主题设为 MaoFan |
| `.config` | 与 `configs/rtl9617c.config` 同步的兜底配置 |

---

## 客制化与编译依赖注意点

### 1. 默认值策略（`diy-part2.sh` + `files/`）

| 项目 | 行为 |
|---|---|
| 时区 | 修改为 **Asia/Shanghai (`CST-8`)** |
| 默认主题 | **MaoFan**（`/luci-static/maofan`），由 `99-luci-theme-maofan` 写入 `luci.main.mediaurlbase` |
| IPTV 列表 | 校验并带入 `/www/iptv.m3u8` |
| 默认 LAN / 主机名 / 版本号 | 保持上游默认（`192.168.1.1` / `OpenWrt`） |
| CPU 默认频率 | 遵循上游首启脚本默认锁定 **1000 MHz**（稳定性优先，可在 LuCI 中按需调整 OPP 档位） |

### 2. 主题与插件相关注意点

- MaoFan 主题版本固定在 `diy-part1.sh` 的 `MAOFAN_TAG="v1.3.0"`，升级时改这一个变量即可；脚本会校验 4 个包的 `Makefile` 均存在，缺失直接报错退出。
- `luci-theme-maofan` 自带 `30-luci-theme-maofan` 只注册主题不切换；`files/etc/uci-defaults/99-luci-theme-maofan` 负责设置 `luci.themes.Maofan` 与 `luci.main.mediaurlbase='/luci-static/maofan'`，sysupgrade 保留旧配置时也会重新执行并纠正为 MaoFan。
- `files/etc/uci-defaults/99-luci-theme-maofan` 必须保持可执行（`0755`）；`diy-part2.sh` 会做存在性与内容校验。
- MaoFan 仪表盘在未装 `nlbwmon` 时自动回退到内核 `conntrack` 统计；如需更精细统计可自行在配置中加 `CONFIG_PACKAGE_nlbwmon=y`。
- FTTR 的 Rust 后端与 `rtl9617c-pon-control` 共用 `build-env` 里安装的 Rust 工具链（`aarch64-unknown-linux-musl`），无需额外配置。
- `diy-part1.sh` 中如果 `package/maofan/` 已存在旧包会先清空再拷入（`rm -rf package/maofan/*`），避免版本残留。

### 3. RTL9617C 专属宿主机工具链依赖（已在 `build-env` 自动配置）

- **Rust `cargo` + `aarch64-unknown-linux-musl`**：`rtl9617c-pon-control`、`openwrt-fttr` 编译原生 Rust 组件所需。
- **`clang` + `lld` + `llvm`**：`rtl9617c-wfo-firmware` 每次构建从源码实时编译 Taroko MIPS32 无线卸载固件 `pe-radio.bin` 所需。

### 4. 缓存机制

- **工具链缓存（`toolchain-v3-<fingerprint>`）**：缓存 `staging_dir/host`、`staging_dir/toolchain-*`、`build_dir/toolchain-*`、`build_dir/host` 四块目录，并在恢复后将戳记统一推进到未来 6 小时，确保命中后真正跳过 tools 与工具链编译（省 20~40 分钟）。
- **下载缓存（`dl-<hash>`）**：只对 `.config` 中非注释生效行做 `LC_ALL=C sort | md5sum` 计算 key，避免 feeds 包增删导致缓存频繁失效；清理残缺文件限定在 `dl/` 顶层，避免误删 `dl/go-mod-cache/`。

---

## 致谢

- [dhxdltx/Actions-OpenWrt-RTL9617C](https://github.com/dhxdltx/Actions-OpenWrt-RTL9617C) —— 本仓库上游模板
- [lyq1996/rtl9617c-openwrt](https://github.com/lyq1996/rtl9617c-openwrt) —— RTL9617C 原生 Linux 6.18 OpenWrt 主树
- [crysister/rtl9617c-packages](https://github.com/crysister/rtl9617c-packages) —— RTL9617C 全栈硬件卸载、PON/PE/QoS-v2/FXS（含 H.248 语音网关）/WFO 软件包源
- [huladabang/luci-theme-maofan](https://github.com/huladabang/luci-theme-maofan) —— MaoFan 主题与家庭网络仪表盘
- [LazuliKao/openwrt-fttr](https://github.com/LazuliKao/openwrt-fttr)、[crysister/luci-app-rtl9617c-fttr](https://github.com/crysister/luci-app-rtl9617c-fttr)、[dhxdltx/IPK-installer](https://github.com/dhxdltx/IPK-installer) —— FTTR 套件与 IPK/APK 安装器
- [P3TERX/Actions-OpenWrt](https://github.com/P3TERX/Actions-OpenWrt) —— GitHub Actions workflow 模板

## License

[MIT](./LICENSE)
