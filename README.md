# Actions-OpenWrt-RTL9617C（天邑 TYFZA1 2.5G ASIC · MaoFan 主题版）

用 GitHub Actions 在线编译 **Realtek RTL9617C（Taurus）** 10G-PON 光猫的原生 OpenWrt 固件（Linux 6.18），机型锁定为 **`tianyi_tyfza1_2p5g_asic`（天邑 TYFZA1 2.5G ASIC / UMM1001M）**。固件使用 **MaoFan（猫点饭）主题与家庭网络仪表盘**，保留 **UPnP、FTTR 套件、IPK/APK 安装器、filebrowser** 四个附加插件；参考 [`cheneylaw/ZWRT-Build`](https://github.com/cheneylaw/ZWRT-Build) 编入 **Prism / Lumen / EasyTier（代理网关）、natmap（端口映射）、ttyd（Web 终端）** 与 **Vantage、Carbon 两个可选主题**（默认主题仍为 MaoFan）；并参考 [`yangyhua/rtl9617c-immortalwrt-ci`](https://github.com/yangyhua/rtl9617c-immortalwrt-ci) 编入 **mosDNS（`luci-app-mosdns`）** 与 **终端流量统计（`luci-app-rtl9617c-client-stats`）**。

本仓库 fork 自 [`dhxdltx/Actions-OpenWrt-RTL9617C`](https://github.com/dhxdltx/Actions-OpenWrt-RTL9617C)，默认源码为上游 [`crysister/rtl9617c-immortalwrt`](https://github.com/crysister/rtl9617c-immortalwrt)（分支 `master`，ImmortalWrt 树），同时兼容切换至 [`lyq1996/rtl9617c-openwrt`](https://github.com/lyq1996/rtl9617c-openwrt)（分支 `refactor`，原生 OpenWrt 树，已内置 [`crysister/rtl9617c-packages`](https://github.com/crysister/rtl9617c-packages) 聚合源）。

> **2026-12-22 / 12-24 上游变动适配**：两棵上游源码树均已将 `target/linux/rtl9617c` 更名为 `target/linux/taurus`（`BOARD:=taurus`、`SUBTARGETS:=generic`），设备名 `tianyi_tyfza1_2p5g_asic` 保持不变。本仓库配置同步改为 `CONFIG_TARGET_taurus=y` / `CONFIG_TARGET_taurus_generic=y`，且 workflow 会在构建时**从源码动态探测** `BOARD` / `SUBTARGET` 并核对 `define Device/<profile>`，因此无论上游用 `taurus` 还是 `rtl9617c`，都能自动锁定目标与设备，不会再出现「设备没被选中」。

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
   - **source**：默认 `crysister/rtl9617c-immortalwrt`（也可选 `lyq1996/rtl9617c-openwrt` 或 `fork`）
   - **branch**：默认 `auto`，**按 `source` 自动切换**（`crysister` → `master`，`lyq1996` → `refactor`），无需手动修改；需要编指定分支时才手填覆盖
   - **soc**：`rtl9617c`（可选 `taurus`；两者等效，实际 target BOARD 由源码动态探测）
   - **profile**：已锁定为 `tianyi_tyfza1_2p5g_asic`（下拉仅此一项）
   - **profile_custom**：留空即可；填了会覆盖上面的选择（`ALLOWED` 校验只放行 `tianyi_tyfza1_2p5g_asic`）
   - **config_file**：`auto`（自动加载 `configs/rtl9617c.config`）
   - **reuse_toolchain**：`true`（默认）= 命中缓存跳过工具链；`false` = 强制重编工具链
3. 跑完后在 **Releases** 里下载 `sysupgrade.itb` / `-recovery.itb`，或在本轮 Actions 页面底部下载 Artifacts

### 想单独先把工具链编好

1. Actions 页面左侧选 **Toolchain Builder**
2. 点 **Run workflow**（在默认分支 `main` 上运行，缓存可被全仓库所有分支共享）：
   - **source / branch**：与固件构建保持一致（`branch` 保持 `auto` 即可按 `source` 自动匹配）
   - **soc**：`rtl9617c`（可选 `taurus`）
   - **force_rebuild**：`false`（默认）= 已有缓存则跳过；`true` = 强制重编
3. 编完缓存就存好了，之后跑 **RTL9617C OpenWrt Builder** 会自动命中

---

## 机型说明

| `profile` | 型号 | 硬件与专属包说明 |
|---|---|---|
| `tianyi_tyfza1_2p5g_asic` | 天邑 Tianyi TYFZA1 (2.5G ASIC) | 10G PON + 2.5G 口 + **Wi-Fi 6 WFO 硬件加速**（`wpad-mbedtls`、`kmod-rtw89-8852ce`、`kmod-rtw89-8192xbe`、`kmod-rtl9617c-wfo` 由 `image/Makefile` 的 `DEVICE_PACKAGES` 自动并入）+ **原生 ARM64 FXS 电话口与 H.248 语音网关**（本配置统一启用 `kmod-rtl9617c-fxs`、`rtl9617c-fxs-tools`、`luci-app-rtl9617c-fxs`、`rtl9617c-fxs-h248` 及中文包） |

构建采用 `taurus/generic`（上游更名前为 `rtl9617c/generic`，由 workflow 自动探测）+ `PER_DEVICE_ROOTFS=y` + `MULTI_PROFILE=y`，只勾选 `tianyi_tyfza1_2p5g_asic` 单台设备；workflow 会硬校验机型选择，避免误编其他机型或漏掉设备专属驱动包。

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

### 2.1 代理 / 网关 / 端口映射 / Web 终端（参考 `cheneylaw/ZWRT-Build`）

| 插件 | 包 | 来源与依赖说明 |
|---|---|---|
| **Prism**（轻量透明代理与 NPU TUN 控制器） | `luci-app-prism`、`unzip` | `fxfall/ZWRT @ next` 的 `package/fxfall/luci-app-prism`（无独立仓库，`diy-part1.sh` 稀疏拉取并锁定 commit `60bf50b6`）；依赖 `ucode` / `ucode-mod-fs`、`kmod-nft-core` / `kmod-nft-tproxy` / `kmod-nft-socket`、`nftables-json`、`ip-full`、`ca-bundle`、`uclient-fetch`，并自动选 `kmod-tun`（RTL9617C 非 ZTE 平台，`TARGET_zte=n`）。`unzip` 用于上传 zip 内核 / WebUI 解压（busybox 默认不带 `unzip`） |
| **Lumen**（纯 C 轻量网关） | `luci-app-lumen` | `xxosdev/luci-app-lumen @ v1.2.1-r9`（独立仓库，比 ZWRT 内置 r6 更新）；依赖 `libopenssl` / `libuci` / `libjson-c` / `nftables-json` / `ca-bundle` / `ucode-mod-fs,uci,ubus`，均由 RTL9617C 源码树提供 |
| **EasyTier** | `easytier`、`luci-app-easytier` | 额外 feed `src-git easytier https://github.com/EasyTier/luci-app-easytier.git^9c51d3f8`（2.7.0）；预编译 aarch64 二进制 + Lua 旧式 LuCI（需 `kmod-tun`、`luci-compat`、`luci-lua-runtime`、`ucode-mod-lua`，本配置已启用）；`easytier-noweb` 互斥未启用 |
| **natmap**（全锥型 NAT 端口映射） | `natmap`、`luci-app-natmap`、`luci-i18n-natmap-zh-cn` | 上游官方 `packages` / `luci` feed，无需额外源码 |
| **ttyd**（Web 终端） | `ttyd`、`luci-app-ttyd`、`luci-i18n-ttyd-zh-cn` | 上游官方 `luci` / `packages` feed，`ttyd` 由 `luci-app-ttyd` 依赖自动带入（`libcap` / `libopenssl` / `libjson-c` / `libuv` / `zlib` / `libwebsockets-full`） |

> 注意：Prism 与 Lumen 都是「透明代理 / 网关」类应用，均会在 `/usr/share/nftables.d/chain-pre/` 下挂自身 nft 片段（文件名不同：`95-prism.nft` / `96-lumen.nft`，可共存），但建议按需只启用其中一个，避免两套网关规则同时接管流量。Prism 默认 UCI `enabled=0`；Lumen 默认 `enabled=1`，但镜像构建阶段不会执行包的 postinst，服务仍需在 LuCI「服务」里确认启动/设为开机自启后再使用。Prism 在 RTL9617C 上探测不到 ZTE NPU 时会打印告警并自动回退到普通 TUN + nftables，属预期行为。

### 2.2 额外主题：Vantage / Carbon（仅编入可选，默认仍为 MaoFan）

| 主题 | 包 | 来源与说明 |
|---|---|---|
| **Vantage** | `luci-theme-vantage`、`luci-app-vantage`、中文包 | `anothaDev/luci-theme-vantage @ v1.4.0`（同仓库两个子包）；应用依赖 `rpcd-mod-iwinfo` / `rpcd-mod-ucode` / `ucode-mod-rtnl` / `ucode-mod-nl80211`，自动带入 |
| **Carbon**（毛玻璃风格） | `luci-theme-carbon`、`luci-i18n-carbon-zh-cn`、`ucode-mod-rtnl` | `mrjoechen/luci-theme-carbon @ v1.2.4`；Makefile 依赖 `flock`（RTL9617C 源码树 `util-linux` 提供）、`curl`、`ca-bundle`；其系统拓扑页 `luci.carbon_topology` 还用到 `ucode-mod-rtnl`（Carbon 未声明，本配置显式启用） |

**默认主题保护**：上游 `luci-theme-carbon` 与 `luci-theme-vantage` 自带的 `30_luci-theme-carbon` / `30_luci-theme-vantage` 会在首次安装时把 `luci.main.mediaurlbase` 切到自己。本仓库在 `files/etc/uci-defaults/` 放置**同名覆盖脚本**：

- `files/etc/uci-defaults/30_luci-theme-carbon`：只注册 `luci.themes.Carbon` 并初始化 `/etc/config/carbon`，不改默认主题；
- `files/etc/uci-defaults/30_luci-theme-vantage`：只注册 `luci.themes.Vantage` 并清理 `-opkg` / `.apk-new` 残留，不改默认主题。

OpenWrt 的 `files/` 是 rootfs 覆盖层（在 apk/opkg 安装完所有包之后覆盖），因此会替换掉包内同名脚本；同时 `99-luci-theme-maofan` 按字典序排在 `30-*` 之后，即使覆盖失效也会把默认主题纠正回 `/luci-static/maofan`。`diy-part2.sh` 会校验这两个保护脚本存在、注册了对应主题且不含 `mediaurlbase`。

> 菜单覆盖说明：`luci-app-maofan` 的 `zzz-luci-app-maofan.json` 与 `luci-app-vantage` 的 `zz-luci-app-vantage.json` 都注册了 `admin/dashboard`。LuCI 按 `menu.d/*.json` 字典序加载、后加载覆盖先加载，`zzz-` 排在 `zz-` 之后，所以**主页仪表盘始终是 MaoFan 仪表盘**；Vantage 应用另外提供的 `admin/network/firewall/overview`（防火墙「概览」）不受影响。切换到 Vantage 主题后界面外壳变为 Vantage 风格，而主页仍显示 MaoFan 仪表盘视图（Vantage 自带的 `overview.js` 检测到当前不是 Vantage 主题时会自动跳转，不会与 MaoFan 抢主页）。

### 2.3 DNS 分流与终端流量统计（参考 `yangyhua/rtl9617c-immortalwrt-ci`）

| 插件 | 包 | 来源与依赖说明 |
|---|---|---|
| **mosDNS**（可编程 DNS 分流 / 去广告） | `mosdns`、`luci-app-mosdns`、`luci-i18n-mosdns-zh-cn`、`geo2txt`、`v2ray-geoip`、`v2ray-geosite` | `sbwml/luci-app-mosdns @ v5` 固定 commit `a8a6caff`（`mosdns` 5.3.4 + `luci-app-mosdns` 1.7.15 + `geo2txt` 1.0.1，`diy-part1.sh` 稀疏拉取后拆到 `package/custom/`）；geo 数据沿用官方 `packages` feed 的 `v2ray-geodata`（产出 `v2ray-geoip` / `v2ray-geosite`）；Go 编译器由 `golang/host` 提供（官方 feed 自带 Go 1.27，满足 mosdns ≥ 1.24.9 要求） |
| **终端流量统计** | `luci-app-rtl9617c-client-stats`、`luci-i18n-rtl9617c-client-stats-zh-cn` | 上游 `rtl9617c_toys` feed；在「状态 → 概览 → DHCP 租约」表追加 IPv6 / 上传速率 / 下载速率 / 总流量列，数据来自硬件 `hostpol` 计数器（`/sys/kernel/debug/rtl9617c_te/hostpol`），L3 硬件卸载时仍准确；依赖 `luci-mod-status`、`rpcd-mod-ucode`、`ucode-mod-fs` 由 Makefile 自动带入 |

**mosDNS 接入与冲突说明**

- **与参考仓库的差异（本仓库优化）**：参考仓库的源码 feed 较旧/带同名包，所以需要替换 `golang` feed 和删除 `feeds/packages/net/v2ray-geodata` 换用 `sbwml/v2ray-geodata`。本仓库官方 `packages` feed 已自带 Go 1.27 与 `v2ray-geodata`（产出同名 `v2ray-geoip` / `v2ray-geosite`），因此**不替换 golang、也不克隆 sbwml/v2ray-geodata**，少两个第三方源、无同名包冲突，也无需在 `feeds update` 后删除 `v2ray-geodata`。workflow 只保留一行防御性清理：若将来切到含 `net/mosdns` 的 feed（如 immortalwrt），删掉 `feeds/packages/net/mosdns` 与 `feeds/luci/applications/luci-app-mosdns`，避免与 `package/custom/` 重名。
- **与 dnsmasq / dnsmasq-full 的关系**：mosDNS 默认 `enabled=0`，首次需在 LuCI「服务 → MosDNS」手动启用。启用后其 init 脚本只通过 UCI 修改普通 `dnsmasq` 的 `server=127.0.0.1#5335`、`noresolv=1`、`cachesize=0`、`rebind_protection=0`，把 DNS 上游转给 mosDNS；**不依赖 `dnsmasq-full`**，因此本仓库继续保持 `dnsmasq-full` 关闭（规避上游 dnsmasq-full / odhcpd IPv6 冲突）不受影响。
- **与 Prism 的 DNS 劫持冲突（重要）**：`luci-app-prism` 默认 `dns_hijack=1`，会在 nftables `prerouting` 把 LAN 侧 53 端口重定向到它自己的 DNS（`dns_port=1053`）；而 mosDNS 默认 `redirect=1` 走 dnsmasq 上游转发（也可选 `local_dns_redirect=1` 自己劫持 UDP/53）。两者同时启用会互相抢 DNS 流量：**只保留一个 DNS 入口**——用 mosDNS 时把 Prism 的 `dns_hijack` 设为 `0`，或只用 Prism 时不启用 mosDNS。`luci-app-lumen` 不参与 DNS 劫持，与 mosDNS 无冲突。
- **端口 / 菜单 / 包名**：mosDNS 监听 `0.0.0.0:5335`（TCP/UDP）、统计 API `127.0.0.1:9091`（`/etc/config/mosdns` 默认值），与现有插件的 `7890/7893/9090/1053`（Prism）等不冲突；菜单固定在 `admin/services/mosdns`，包名 `mosdns` / `geo2txt` 在官方 feed 中不存在。
- **运行时小工具**：`luci-app-mosdns` 依赖 `uclient-fetch`（提供 `/usr/bin/wget`）进行 geodata / 统计 API 请求；`mosdns.uc` 使用 busybox 的 `sha256sum`、`mktemp`、`cp`、`cat`（RTL9617C 默认已开）与 `ucode-mod-fs/uci/ubus`（`luci-base` 已带入）。
- **默认配置**：保持上游默认缓存 `cache_size=8000`、端口 `5335`（参考仓库为省内存改成 `300 / 5336`，本机 512 MiB RAM 足够且无 5335 占用，故不改；如需极致省内存可在 LuCI 里调低缓存）。

**终端流量统计说明**

- 只增强标准 LuCI「状态 → 概览」页（`admin/status/overview`，`view/status/include/41_rtl9617c_client_stats.js` 运行期包装 `40_dhcp.js`，不改 feed 任何文件）；MaoFan 自定义主页仪表盘（`admin/dashboard`）不受影响，也不会冲突。
- `hostpol` 共 32 个槽位，由 `luci-app-rtl9617c-qos-v2` 与 `luci-app-rtl9617c-client-stats` 共享；接入设备超过 32 台时后接入设备无速率数据（本插件的 README 已注明）。
- 可在「系统 → 系统 → 语言和界面」勾选「在状态页隐藏 IPv6 地址」（`luci.main.hide_client_ipv6`）隐藏 IPv6 列。
- 内核不提供 `hostpol` 时挂件静默降级为 `-`；`mib all` 批量锁存不支持时自动回退逐条 `mib <idx>`（兼容旧内核）。

### 3. 保留（RTL9617C 原生硬件栈 + 基础组件）

- **10G-PON 原生协议栈**：`rtl9617c-pon-control`（C11 + Rust OMCI/OAM）+ `luci-app-rtl9617c-pon`（光功率 DDMI 遥测、LOID/SN 认证、CPU 调频、IPTV & 组播页）
- **双核 800 MHz PE0/PE1 协处理器卸载**：`rtl9617c-pe-offload` + `luci-app-rtl9617c-pe`（FQ-CoDel / IPSec ESP / SRv6 / IPTV 组播硬件直发 / 闲时自动关钟省电）
- **智能硬件流控与首包 DPI（v2）**：`luci-app-rtl9617c-qos-v2`（TLS/QUIC SNI 首包识别、8-VoQ 硬件队列、POL2 硬件限速与流量审计；与 v1 互斥）
- **原生 FXS 电话口 + H.248 语音网关**：`kmod-rtl9617c-fxs`、`rtl9617c-fxs-tools`、`luci-app-rtl9617c-fxs`、`rtl9617c-fxs-h248`
- **Wi-Fi 6 WFO 硬件加速**：`kmod-rtw89-8852ce`、`kmod-rtw89-8192xbe`、`kmod-rtl9617c-wfo`、`wpad-mbedtls`
- **IPTV v2 融合套件**：`luci-app-rtl9617c-iptv-v2`（PE 0-CPU M2U 多播保活 + `rtl9617c-iptv-msd` 快速换台 / RTSP 转 HTTP 单播；`WITH_RTP2HTTPD` 已显式关闭）
- **状态页温度挂件**：`luci-app-rtl9617c-status-temp`（来自 `rtl9617c_toys` feed）
- **终端流量统计挂件**：`luci-app-rtl9617c-client-stats`（来自 `rtl9617c_toys` feed，硬件 `hostpol` 计数器，见 2.3）
- **mosDNS DNS 分流 / 去广告**：`mosdns` + `luci-app-mosdns` + `geo2txt`（见 2.3，默认关闭，需在 LuCI 启用）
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

`diy-part1.sh` 拉取 FTTR 所需的 3 个 feed、IPK 安装器 feed、EasyTier 额外 feed，以及 MaoFan 主题源码（`package/maofan/`）和 Prism / Lumen / Vantage / Carbon 源码（`package/custom/`），并保留一处上游 `image/Makefile` 包名拼写修正（`conntrack-tools` → `conntrack`）。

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
| `configs/rtl9617c.config` | RTL9617C 基准配置（原生硬件栈 + MaoFan 默认主题 + UPnP / filebrowser / FTTR / IPK 安装器 + Prism / Lumen / EasyTier / natmap / ttyd + Vantage / Carbon 可选主题 + mosDNS / 终端流量统计） |
| `configs/release.config` | 额外网络增强包（BBR / CAKE / flow offload / WireGuard / tproxy / UPnP 等），自动叠加 |
| `diy-part1.sh` | feeds update 前：修正 `conntrack-tools`、拉取 FTTR / IPK 安装器 / EasyTier feed，克隆 MaoFan 主题到 `package/maofan/`，拉取 Prism / Lumen / Vantage / Carbon 与 mosDNS 三件套（`sbwml/luci-app-mosdns`）到 `package/custom/` |
| `diy-part2.sh` | 配置加载后设置默认时区 `Asia/Shanghai`，校验 `files/www/iptv.m3u8`、MaoFan 默认主题脚本与 Carbon / Vantage 主题保护脚本 |
| `files/www/iptv.m3u8` | 自定义 IPTV 直播列表，打包至固件 `/www/iptv.m3u8` |
| `files/etc/uci-defaults/99-luci-theme-maofan` | 首次启动 / sysupgrade 后将默认 LuCI 主题设为 MaoFan |
| `files/etc/uci-defaults/30_luci-theme-carbon` | 同名覆盖 Carbon 自带脚本：只注册主题，不改默认主题 |
| `files/etc/uci-defaults/30_luci-theme-vantage` | 同名覆盖 Vantage 自带脚本：只注册主题，不改默认主题 |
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
- 版本锁定变量：`MAOFAN_TAG`（MaoFan）、`PRISM_COMMIT`（Prism，`fxfall/ZWRT` 固定 commit）、`LUMEN_TAG`（`v1.2.1-r9`）、`VANTAGE_TAG`（`v1.4.0`）、`CARBON_TAG`（`v1.2.4`）、`EASYTIER_COMMIT`（`9c51d3f8`）、`MOSDNS_COMMIT`（mosDNS 三件套，`sbwml/luci-app-mosdns` @ v5 固定 commit `a8a6caff`），升级时只改对应变量即可。
- `diy-part1.sh` 会校验 `package/custom/` 下 8 个包的 `Makefile`（Prism / Lumen / Vantage / Carbon / mosdns / luci-app-mosdns / geo2txt 等）与关键源码文件、`feeds.conf.default` 含 `easytier` feed；缺失会直接 `exit 1`，避免 `defconfig` 静默剔除后编出缺包的固件。
- **mosDNS（`luci-app-mosdns`）**：参考 `yangyhua/rtl9617c-immortalwrt-ci`，但按本仓库官方 feed 做了简化——Go 用官方 feed 自带的 1.27（不替换 golang feed）、geo 数据用官方 `v2ray-geodata`（不克隆 `sbwml/v2ray-geodata`，也不删除 feed 的 `v2ray-geodata`）。默认关闭（`enabled=0`），启用后由 init 修改普通 dnsmasq 上游为 `127.0.0.1:5335`，不需要 `dnsmasq-full`。**与 Prism 的 `dns_hijack=1` 会争抢 53 端口**：同时用两者时请关掉 Prism 的 `dns_hijack`（或只开一个 DNS 入口）。详见 2.3 节。
- **终端流量统计（`luci-app-rtl9617c-client-stats`）**：来自上游 `rtl9617c_toys` feed，在标准「状态 → 概览」的 DHCP 租约表追加 IPv6 / 上下行速率 / 总流量列（硬件 `hostpol` 计数器，L3 硬件卸载下仍准确）；MaoFan 自定义主页仪表盘不受影响。`hostpol` 32 个槽位与 `luci-app-rtl9617c-qos-v2` 共享，超过 32 台设备时后接入设备无速率数据；可在「系统 → 系统 → 语言和界面」勾选「在状态页隐藏 IPv6 地址」。详见 2.3 节。
- EasyTier 默认带 `easytier-web` 控制台（`CONFIG_EASYTIER_INCLUDE_WEBCONSOLE=y`，约 9 MB）；要省空间可在 `configs/rtl9617c.config` 把它改为 `# CONFIG_EASYTIER_INCLUDE_WEBCONSOLE is not set`。`easytier-noweb` 与 `easytier` 装同一批二进制、互斥，已在 `required-packages.txt` 用 `!easytier-noweb` 禁止。
- Prism 在非 ZTE 平台会告警「未检测到 NPU」并回退普通 TUN + nftables；这是 `prism-ctl` 的 graceful fallback，不影响透明代理主功能。`luci-app-prism` 的 zip 上传功能依赖本配置额外启用的 `unzip`。
- Vantage / Carbon 主题只注册、不切默认主题：`files/etc/uci-defaults/30_luci-theme-carbon` 与 `30_luci-theme-vantage` 同名覆盖上游脚本，最终默认主题仍由 `99-luci-theme-maofan` 锁定 `MaoFan`；`diy-part2.sh` 会校验保护脚本存在、注册对应主题且不含 `mediaurlbase`。
- 菜单优先级：`zzz-luci-app-maofan.json` 晚于 `zz-luci-app-vantage.json` 加载，`admin/dashboard` 始终指向 MaoFan 仪表盘；Vantage 主题切换后只改变界面外壳，其 `admin/network/firewall/overview`（防火墙概览）照常可用。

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
- [cheneylaw/ZWRT-Build](https://github.com/cheneylaw/ZWRT-Build) —— 插件组合与主题默认保护方案参考
- [fxfall/ZWRT](https://github.com/fxfall/ZWRT)、[xxosdev/luci-app-lumen](https://github.com/xxosdev/luci-app-lumen)、[EasyTier/luci-app-easytier](https://github.com/EasyTier/luci-app-easytier) —— Prism、Lumen、EasyTier 源码来源
- [anothaDev/luci-theme-vantage](https://github.com/anothaDev/luci-theme-vantage)、[mrjoechen/luci-theme-carbon](https://github.com/mrjoechen/luci-theme-carbon) —— Vantage、Carbon 主题
- [sbwml/luci-app-mosdns](https://github.com/sbwml/luci-app-mosdns)、[crysister/rtl9617c-toys](https://github.com/crysister/rtl9617c-toys)、[yangyhua/rtl9617c-immortalwrt-ci](https://github.com/yangyhua/rtl9617c-immortalwrt-ci) —— mosDNS（含 geo2txt）、终端流量统计挂件与接入方案参考
- [LazuliKao/openwrt-fttr](https://github.com/LazuliKao/openwrt-fttr)、[crysister/luci-app-rtl9617c-fttr](https://github.com/crysister/luci-app-rtl9617c-fttr)、[dhxdltx/IPK-installer](https://github.com/dhxdltx/IPK-installer) —— FTTR 套件与 IPK/APK 安装器
- [P3TERX/Actions-OpenWrt](https://github.com/P3TERX/Actions-OpenWrt) —— GitHub Actions workflow 模板

## License

[MIT](./LICENSE)
