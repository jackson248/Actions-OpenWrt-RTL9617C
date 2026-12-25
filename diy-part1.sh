#!/bin/bash
#
# 基于 P3TERX/Actions-OpenWrt 模板改造
# File name: diy-part1.sh
# Description: RTL9617C OpenWrt DIY script part 1（在 feeds update 之前运行，cwd = openwrt 根目录）
#
# 本仓库（jackson248/Actions-OpenWrt-RTL9617C）用途：
#   把 lyq1996/rtl9617c-openwrt 编成天邑 TYFZA1 (2.5G ASIC / tianyi_tyfza1_2p5g_asic) 固件，内置：
#     - RTL9617C 全套原生 PON / PE / QoS-v2 / FXS / WFO（来自 feeds/rtl9617c）
#     - FTTR 套件：openwrt-fttr + luci-app-fttr + kmod-tyfza1-cane-fpga
#       （LazuliKao/openwrt-fttr @ main + crysister/luci-app-rtl9617c-fttr @ package，
#        并附带 fengUi/PonWRT-TYFZA1-FTTR 的 tyfza1-fttr-olt 备用源，默认关闭）
#     - IPK/APK 安装器：luci-app-pkg-installer -> pkg-installer -> pkg-installer-apk
#       （dhxdltx/IPK-installer，src-git feed: ipk_installer）
#     - MaoFan 主题与家庭网络仪表盘（huladabang/luci-theme-maofan @ v1.3.0，
#       拷贝至 package/maofan/：luci-theme-maofan / luci-app-maofan / maofan-data / maofan-stun）
#     - 代理 / 网关 / 工具 / 额外主题（参考 cheneylaw/ZWRT-Build）：
#       Prism（fxfall/ZWRT @ next 稀疏拉取）、Lumen（xxosdev/luci-app-lumen @ v1.2.1-r9）、
#       EasyTier（EasyTier/luci-app-easytier 额外 feed）、
#       Vantage（anothaDev/luci-theme-vantage @ v1.4.0）、
#       Carbon（mrjoechen/luci-theme-carbon @ v1.2.4；默认主题仍为 MaoFan）；
#       natmap + luci-app-natmap、luci-app-ttyd 直接用上游 packages / luci feed。
#     - mosDNS 与终端流量统计（参考 yangyhua/rtl9617c-immortalwrt-ci）：
#       mosdns + luci-app-mosdns + geo2txt（sbwml/luci-app-mosdns @ v5，锁定 commit，
#       拆分包拷入 package/custom/），geo 数据沿用官方 packages feed 的 v2ray-geodata；
#       luci-app-rtl9617c-client-stats 来自上游 rtl9617c_toys feed，无需额外拉取。
#   已移除且不再拉取：frpc / zerotier / homeproxy / gecoosac / Squishy Bird。

set -euo pipefail

echo "=========================================="
echo "RTL9617C DIY part 1（FTTR / IPK 安装器 / MaoFan / 网关与主题扩展）"
echo "=========================================="

# ---------------------------------------------------------
# 修复 crysister/rtl9617c-immortalwrt 上游 image/Makefile 中的包名拼写错误：
# net/conntrack-tools 只产出 conntrack / conntrackd，没有名为 conntrack-tools 的包，
# 在 PER_DEVICE_ROOTFS=y 下会导致最后 apk 组装 rootfs 报 "conntrack-tools (no such package)"。
# ---------------------------------------------------------
IMG_MK=""
for d in target/linux/taurus target/linux/rtl9617c; do
  if [ -f "$d/image/Makefile" ]; then IMG_MK="$d/image/Makefile"; break; fi
done
if [ -n "$IMG_MK" ] && grep -qw 'conntrack-tools' "$IMG_MK"; then
  sed -i 's/\bconntrack-tools\b/conntrack/g' "$IMG_MK"
  echo "✅ 已修正 $IMG_MK 中的 conntrack-tools -> conntrack"
else
  echo "ℹ️ 无需修正 image/Makefile（上游已更名 target 或已修复 conntrack-tools）"
fi

PKG_DIR="package/custom"
mkdir -p "$PKG_DIR"

clone() {  # clone <url> <dir> [branch/tag]
  local url="$1" dir="$2" br="${3:-}"
  if [ -d "$dir" ]; then
    echo "已存在，跳过: $dir"
    return 0
  fi
  echo "--- git clone $url -> $dir ---"
  if [ -n "$br" ]; then
    git clone --depth 1 -b "$br" "$url" "$dir" 2>&1 | tail -3
  else
    git clone --depth 1 "$url" "$dir" 2>&1 | tail -3
  fi
  if [ -d "$dir" ]; then
    echo "✅ 克隆成功: $dir"
    return 0
  fi
  echo "::error::克隆失败: $url"
  return 1
}

# ---------------------------------------------------------
# FTTR feeds（设备：天邑 TYFZA1 / RTL9617C）
#
# 1) fengUi/PonWRT-TYFZA1-FTTR：只保留 tyfza1-fttr-olt（默认关闭，
#    留着方便切换）。它与下面两个包都会装 luci-app-fttr.json，不能同时开；
#    其余 4 个目录要么不是独立 OpenWrt 包，要么与新 feed 同名，全部清掉。
# 2) LazuliKao/openwrt-fttr @ main：Rust 后端 + TYFZA1 FPGA 驱动
#    （上游 rtl9617c-packages 已把 openwrt-fttr 子模块切到 main）
# 3) crysister/luci-app-rtl9617c-fttr @ package：配套 LuCI 控制中心
# ---------------------------------------------------------
FTTR_FEED="${GITHUB_WORKSPACE:-$PWD}/fttr-feed"
if [ ! -d "$FTTR_FEED" ]; then
  if ! clone https://github.com/fengUi/PonWRT-TYFZA1-FTTR.git "$FTTR_FEED" main; then
    echo "::error::FTTR feed 源码拉取失败"
    exit 1
  fi
fi
if [ -d "$FTTR_FEED/fttr" ]; then
  rm -rf "$FTTR_FEED/fttr/luci-app-fttr-src" \
         "$FTTR_FEED/fttr/tyfza1-fttr-ni" \
         "$FTTR_FEED/fttr/luci-app-fttr" \
         "$FTTR_FEED/fttr/openwrt-fttr"
  if ! grep -q 'src-link fttr ' feeds.conf.default; then
    echo "src-link fttr $FTTR_FEED/fttr" >> feeds.conf.default
    echo "✅ 已追加 FTTR feed: $FTTR_FEED/fttr"
  fi
  echo "   FTTR 可用包: $(find "$FTTR_FEED/fttr" -mindepth 1 -maxdepth 1 -type d -printf '%f ' 2>/dev/null || true)"
else
  echo "::error::$FTTR_FEED/fttr 不存在，FTTR feed 未添加"
  exit 1
fi

FTTR_CORE_FEED="${GITHUB_WORKSPACE:-$PWD}/fttr_core-feed"
if ! clone https://github.com/LazuliKao/openwrt-fttr.git "$FTTR_CORE_FEED" main; then
  echo "::error::openwrt-fttr (main) 拉取失败"
  exit 1
fi
if [ -f "$FTTR_CORE_FEED/fttr/Makefile" ] && [ -f "$FTTR_CORE_FEED/tyfza1-cane-fpga/Makefile" ]; then
  if ! grep -q 'src-link fttr_core ' feeds.conf.default; then
    echo "src-link fttr_core $FTTR_CORE_FEED" >> feeds.conf.default
    echo "✅ 已追加 FTTR core feed: $FTTR_CORE_FEED"
  fi
else
  echo "::error::openwrt-fttr 缺少 fttr/Makefile 或 tyfza1-cane-fpga/Makefile"
  exit 1
fi

FTTR_LUCI_FEED="${GITHUB_WORKSPACE:-$PWD}/fttr_luci-feed"
if ! clone https://github.com/crysister/luci-app-rtl9617c-fttr.git "$FTTR_LUCI_FEED" package; then
  echo "::error::luci-app-rtl9617c-fttr (package) 拉取失败"
  exit 1
fi
if [ -f "$FTTR_LUCI_FEED/Makefile" ]; then
  if ! grep -q 'src-link fttr_luci ' feeds.conf.default; then
    echo "src-link fttr_luci $FTTR_LUCI_FEED" >> feeds.conf.default
    echo "✅ 已追加 FTTR LuCI feed: $FTTR_LUCI_FEED"
  fi
else
  echo "::error::$FTTR_LUCI_FEED/Makefile 不存在"
  exit 1
fi

# ---------------------------------------------------------
# IPK/APK 安装器 feed（dhxdltx/IPK-installer）
# 顶层就是标准 OpenWrt 包目录，直接 src-git 接入即可；feed 名只能用 \w，
# 用下划线不用连字符，否则 scripts/feeds 解析 feeds.conf.default 会报语法错。
# 三个包：luci-app-pkg-installer -> pkg-installer -> pkg-installer-apk。
# ---------------------------------------------------------
if ! grep -q 'src-git ipk_installer ' feeds.conf.default; then
  echo "src-git ipk_installer https://github.com/dhxdltx/IPK-installer.git" >> feeds.conf.default
  echo "✅ 已追加 IPK 安装器 feed: ipk_installer"
fi

# ---------------------------------------------------------
# MaoFan 主题与家庭网络仪表盘（huladabang/luci-theme-maofan）
# 上游仓库把 4 个包放在 packages/ 子目录，按其 README「集成到固件源码编译」
# 的说明拷贝到 package/maofan/，defconfig 会直接索引为本地包：
#   luci-theme-maofan / luci-app-maofan / maofan-data / maofan-stun
# 固定 v1.3.0（与上游最新 Release 一致），避免 main 漂移导致构建不可复现。
# ---------------------------------------------------------
MAOFAN_TAG="v1.3.0"
MAOFAN_TMP="$(mktemp -d)/luci-theme-maofan"
if ! clone https://github.com/huladabang/luci-theme-maofan.git "$MAOFAN_TMP" "$MAOFAN_TAG"; then
  echo "::error::MaoFan 主题源码拉取失败"
  exit 1
fi
for p in luci-theme-maofan luci-app-maofan maofan-data maofan-stun; do
  if [ ! -f "$MAOFAN_TMP/packages/$p/Makefile" ]; then
    echo "::error::MaoFan 包缺失或结构变化: packages/$p/Makefile"
    exit 1
  fi
done
mkdir -p package/maofan
rm -rf package/maofan/*
cp -r "$MAOFAN_TMP/packages/." package/maofan/
rm -rf "$MAOFAN_TMP"
echo "✅ 已就绪: package/maofan（luci-theme-maofan ${MAOFAN_TAG} 等 4 个包）"

# ---------------------------------------------------------
# 参考 cheneylaw/ZWRT-Build 编入的插件与额外主题
#
#   - Prism  : fxfall/ZWRT @ next 的 package/fxfall/luci-app-prism（无独立仓库，
#              稀疏拉取只取该目录；固定 commit 保证可复现）
#   - Lumen  : xxosdev/luci-app-lumen @ v1.2.1-r9（独立仓库，比 ZWRT 内 r6 更新）
#   - Vantage: anothaDev/luci-theme-vantage @ v1.4.0
#              （仓库内两个子包：luci-theme-vantage + luci-app-vantage）
#   - Carbon : mrjoechen/luci-theme-carbon @ v1.2.4（只注册主题不切默认，
#              默认主题保护脚本见 files/etc/uci-defaults/30_luci-theme-carbon）
#   - EasyTier: EasyTier/luci-app-easytier 作为额外 feed（easytier + luci-app-easytier）
#   - natmap + luci-app-natmap、luci-app-ttyd 来自上游 packages / luci feed，
#     只需在 config 中启用，无需在此拉取源码。
# 所有包统一放进 package/custom/（单个目录名即 LUCI_NAME，luci.mk 依赖它命名）。
# ---------------------------------------------------------

# --- Prism（fxfall/ZWRT @ next，稀疏拉取 package/fxfall/luci-app-prism） ---
PRISM_COMMIT="60bf50b6cf4762ef1806c5169500d8d184825b3a"
PRISM_DIR="$PKG_DIR/luci-app-prism"
if [ -f "$PRISM_DIR/Makefile" ]; then
  echo "已存在，跳过: $PRISM_DIR"
else
  PRISM_TMPROOT="$(mktemp -d)"
  PRISM_TMP="$PRISM_TMPROOT/ZWRT"
  mkdir -p "$PRISM_TMP"
  echo "--- 稀疏拉取 fxfall/ZWRT@${PRISM_COMMIT:0:8} -> $PRISM_DIR ---"
  git -C "$PRISM_TMP" init -q
  git -C "$PRISM_TMP" remote add origin https://github.com/fxfall/ZWRT.git
  git -C "$PRISM_TMP" config core.sparseCheckout true
  git -C "$PRISM_TMP" sparse-checkout init --cone
  git -C "$PRISM_TMP" sparse-checkout set package/fxfall/luci-app-prism
  if ! git -C "$PRISM_TMP" fetch --depth 1 --filter=blob:none origin "$PRISM_COMMIT" 2>&1 | tail -3; then
    echo "::error::Prism 源码拉取失败（fxfall/ZWRT@${PRISM_COMMIT}）"
    rm -rf "$PRISM_TMPROOT"
    exit 1
  fi
  if ! git -C "$PRISM_TMP" checkout -q FETCH_HEAD; then
    echo "::error::Prism 源码 checkout 失败"
    rm -rf "$PRISM_TMPROOT"
    exit 1
  fi
  if [ ! -f "$PRISM_TMP/package/fxfall/luci-app-prism/Makefile" ] || [ ! -d "$PRISM_TMP/package/fxfall/luci-app-prism/src" ]; then
    echo "::error::Prism 源码结构异常（缺少 Makefile 或 src/）"
    rm -rf "$PRISM_TMPROOT"
    exit 1
  fi
  rm -rf "$PRISM_DIR"
  mkdir -p "$PRISM_DIR"
  cp -r "$PRISM_TMP/package/fxfall/luci-app-prism/." "$PRISM_DIR/"
  rm -rf "$PRISM_TMPROOT"
  echo "✅ 已就绪: $PRISM_DIR（fxfall/ZWRT@${PRISM_COMMIT:0:8}）"
fi

# --- Lumen（xxosdev/luci-app-lumen @ v1.2.1-r9） ---
LUMEN_TAG="v1.2.1-r9"
LUMEN_DIR="$PKG_DIR/luci-app-lumen"
if [ -f "$LUMEN_DIR/Makefile" ]; then
  echo "已存在，跳过: $LUMEN_DIR"
else
  LUMEN_TMPROOT="$(mktemp -d)"
  LUMEN_TMP="$LUMEN_TMPROOT/luci-app-lumen"
  if ! clone https://github.com/xxosdev/luci-app-lumen.git "$LUMEN_TMP" "$LUMEN_TAG"; then
    echo "::error::Lumen 源码拉取失败（xxosdev/luci-app-lumen@${LUMEN_TAG}）"
    rm -rf "$LUMEN_TMPROOT"
    exit 1
  fi
  if [ ! -f "$LUMEN_TMP/Makefile" ] || [ ! -d "$LUMEN_TMP/src" ] || [ ! -d "$LUMEN_TMP/root" ] || [ ! -d "$LUMEN_TMP/htdocs" ]; then
    echo "::error::Lumen 源码结构异常（缺少 Makefile / src / root / htdocs）"
    rm -rf "$LUMEN_TMPROOT"
    exit 1
  fi
  rm -rf "$LUMEN_DIR"
  mkdir -p "$LUMEN_DIR"
  cp -r "$LUMEN_TMP/Makefile" "$LUMEN_TMP/src" "$LUMEN_TMP/root" "$LUMEN_TMP/htdocs" "$LUMEN_DIR/"
  rm -rf "$LUMEN_TMPROOT"
  echo "✅ 已就绪: $LUMEN_DIR（xxosdev/luci-app-lumen@${LUMEN_TAG}）"
fi

# --- Vantage（anothaDev/luci-theme-vantage @ v1.4.0：主题 + 应用两个子包） ---
VANTAGE_TAG="v1.4.0"
if [ -f "$PKG_DIR/luci-theme-vantage/Makefile" ] && [ -f "$PKG_DIR/luci-app-vantage/Makefile" ]; then
  echo "已存在，跳过: $PKG_DIR/luci-theme-vantage, $PKG_DIR/luci-app-vantage"
else
  VANTAGE_TMPROOT="$(mktemp -d)"
  VANTAGE_TMP="$VANTAGE_TMPROOT/luci-theme-vantage"
  if ! clone https://github.com/anothaDev/luci-theme-vantage.git "$VANTAGE_TMP" "$VANTAGE_TAG"; then
    echo "::error::Vantage 主题源码拉取失败（anothaDev/luci-theme-vantage@${VANTAGE_TAG}）"
    rm -rf "$VANTAGE_TMPROOT"
    exit 1
  fi
  for p in luci-theme-vantage luci-app-vantage; do
    if [ ! -f "$VANTAGE_TMP/$p/Makefile" ]; then
      echo "::error::Vantage 源码结构异常：缺少 $p/Makefile"
      rm -rf "$VANTAGE_TMPROOT"
      exit 1
    fi
    rm -rf "$PKG_DIR/$p"
    mkdir -p "$PKG_DIR/$p"
    cp -r "$VANTAGE_TMP/$p/." "$PKG_DIR/$p/"
  done
  rm -rf "$VANTAGE_TMPROOT"
  echo "✅ 已就绪: $PKG_DIR/{luci-theme-vantage,luci-app-vantage}（anothaDev/luci-theme-vantage@${VANTAGE_TAG}）"
fi

# --- Carbon（mrjoechen/luci-theme-carbon @ v1.2.4，仅额外主题，不抢默认主题） ---
CARBON_TAG="v1.2.4"
CARBON_DIR="$PKG_DIR/luci-theme-carbon"
if [ -f "$CARBON_DIR/Makefile" ]; then
  echo "已存在，跳过: $CARBON_DIR"
else
  CARBON_TMPROOT="$(mktemp -d)"
  CARBON_TMP="$CARBON_TMPROOT/luci-theme-carbon"
  if ! clone https://github.com/mrjoechen/luci-theme-carbon.git "$CARBON_TMP" "$CARBON_TAG"; then
    echo "::error::Carbon 主题源码拉取失败（mrjoechen/luci-theme-carbon@${CARBON_TAG}）"
    rm -rf "$CARBON_TMPROOT"
    exit 1
  fi
  if [ ! -f "$CARBON_TMP/Makefile" ] || [ ! -d "$CARBON_TMP/root" ] || [ ! -d "$CARBON_TMP/htdocs" ] || [ ! -d "$CARBON_TMP/po" ]; then
    echo "::error::Carbon 主题源码结构异常（缺少 Makefile / root / htdocs / po）"
    rm -rf "$CARBON_TMPROOT"
    exit 1
  fi
  rm -rf "$CARBON_DIR"
  mkdir -p "$CARBON_DIR"
  cp -r "$CARBON_TMP/Makefile" "$CARBON_TMP/root" "$CARBON_TMP/htdocs" "$CARBON_TMP/po" "$CARBON_DIR/"
  rm -rf "$CARBON_TMPROOT"
  echo "✅ 已就绪: $CARBON_DIR（mrjoechen/luci-theme-carbon@${CARBON_TAG}）"
fi

# --- EasyTier 额外 feed（EasyTier/luci-app-easytier） ---
# 顶层含 easytier / luci-app-easytier / easytier-noweb；feed 名只能用 \w。
# 锁定 commit（当前 version.mk 为 2.7.0），避免上游 main 漂移。
EASYTIER_COMMIT="9c51d3f8d2bfcefd039f2ff2354c6a7674293a06"
if ! grep -q 'src-git easytier ' feeds.conf.default; then
  echo "src-git easytier https://github.com/EasyTier/luci-app-easytier.git^${EASYTIER_COMMIT}" >> feeds.conf.default
  echo "✅ 已追加 EasyTier feed: easytier @ ${EASYTIER_COMMIT:0:8}"
fi

# --- mosDNS 三件套（sbwml/luci-app-mosdns @ v5，锁定 commit） ---
# 参考 yangyhua/rtl9617c-immortalwrt-ci 的接法：仓库为混合布局，含
#   mosdns/（Go 核心，5.3.4）· luci-app-mosdns/（界面，1.7.15）· geo2txt/（geo 解包工具）
# feed 扫描器无法整体索引，故稀疏拉取后按子目录拆到 package/custom/<包名>/。
# 与参考仓库的两点差异（本仓库官方 feeds 已满足，无需照搬）：
#   1) 官方 packages feed 自带 golang 1.27（满足 mosdns 5.3.4 的 go>=1.24.9），
#      不替换 golang feed；2) geoip/geosite 直接沿用官方 packages feed 的 v2ray-geodata
#      （提供 v2ray-geoip / v2ray-geosite 两包），不克隆 sbwml/v2ray-geodata，
#      避免同名包冲突，也不需要删除 feeds/packages/net/v2ray-geodata。
MOSDNS_COMMIT="a8a6caffe04167dbb17407a63463eb4ce7243873"
if [ -f "$PKG_DIR/mosdns/Makefile" ] && [ -f "$PKG_DIR/luci-app-mosdns/Makefile" ] && [ -f "$PKG_DIR/geo2txt/Makefile" ]; then
  echo "已存在，跳过: $PKG_DIR/{mosdns,luci-app-mosdns,geo2txt}"
else
  MOSDNS_TMPROOT="$(mktemp -d)"
  MOSDNS_TMP="$MOSDNS_TMPROOT/luci-app-mosdns"
  mkdir -p "$MOSDNS_TMP"
  echo "--- 稀疏拉取 sbwml/luci-app-mosdns@${MOSDNS_COMMIT:0:8} -> $PKG_DIR/{mosdns,luci-app-mosdns,geo2txt} ---"
  git -C "$MOSDNS_TMP" init -q
  git -C "$MOSDNS_TMP" remote add origin https://github.com/sbwml/luci-app-mosdns.git
  git -C "$MOSDNS_TMP" config core.sparseCheckout true
  git -C "$MOSDNS_TMP" sparse-checkout init --cone
  git -C "$MOSDNS_TMP" sparse-checkout set mosdns luci-app-mosdns geo2txt
  if ! git -C "$MOSDNS_TMP" fetch --depth 1 --filter=blob:none origin "$MOSDNS_COMMIT" 2>&1 | tail -3; then
    echo "::error::mosDNS 源码拉取失败（sbwml/luci-app-mosdns@${MOSDNS_COMMIT}）"
    rm -rf "$MOSDNS_TMPROOT"
    exit 1
  fi
  if ! git -C "$MOSDNS_TMP" checkout -q FETCH_HEAD; then
    echo "::error::mosDNS 源码 checkout 失败"
    rm -rf "$MOSDNS_TMPROOT"
    exit 1
  fi
  for p in mosdns luci-app-mosdns geo2txt; do
    if [ ! -f "$MOSDNS_TMP/$p/Makefile" ]; then
      echo "::error::mosDNS 源码结构异常：缺少 $p/Makefile"
      rm -rf "$MOSDNS_TMPROOT"
      exit 1
    fi
    rm -rf "$PKG_DIR/$p"
    mkdir -p "$PKG_DIR/$p"
    cp -r "$MOSDNS_TMP/$p/." "$PKG_DIR/$p/"
  done
  rm -rf "$MOSDNS_TMPROOT"
  echo "✅ 已就绪: $PKG_DIR/{mosdns,luci-app-mosdns,geo2txt}（sbwml/luci-app-mosdns@${MOSDNS_COMMIT:0:8}）"
fi

# --- 终端流量统计（luci-app-rtl9617c-client-stats）---
# 来自上游 rtl9617c_toys feed（feeds.conf.default 已含 src-git rtl9617c_toys），
# 无需在此拉取源码；config 里启用后在「状态 → 概览」的 DHCP 租约表追加列。
# 依赖 luci-mod-status / rpcd-mod-ucode / ucode-mod-fs 由包 Makefile 自动带入。

# ---------------------------------------------------------
# 校验：默认开启的第三方包必须拉到 / 已就绪，否则 defconfig 会静默剔除
# ---------------------------------------------------------
for d in "$FTTR_CORE_FEED/fttr" "$FTTR_CORE_FEED/tyfza1-cane-fpga"; do
  if [ ! -f "$d/Makefile" ]; then
    echo "::error::$d/Makefile 缺失，config 里的 FTTR =y 会被 defconfig 剔除"
    exit 1
  fi
done
for d in luci-theme-maofan luci-app-maofan maofan-data maofan-stun; do
  if [ ! -f "package/maofan/$d/Makefile" ]; then
    echo "::error::package/maofan/$d/Makefile 缺失"
    exit 1
  fi
done

# 参考 ZWRT-Build / 参考 rtl9617c-immortalwrt-ci 新增的第三方包：Makefile 与关键源码文件必须存在
for d in luci-app-prism luci-app-lumen luci-theme-vantage luci-app-vantage luci-theme-carbon mosdns luci-app-mosdns geo2txt; do
  if [ ! -f "$PKG_DIR/$d/Makefile" ]; then
    echo "::error::$PKG_DIR/$d/Makefile 缺失，config 里对应 =y 会被 defconfig 静默剔除"
    exit 1
  fi
done
for f in \
  "$PKG_DIR/luci-app-prism/src/prism-mem.c" \
  "$PKG_DIR/luci-app-lumen/src/lumend.c" \
  "$PKG_DIR/luci-theme-vantage/htdocs/luci-static/vantage" \
  "$PKG_DIR/luci-app-vantage/htdocs/luci-static/resources/view/vantage/overview.js" \
  "$PKG_DIR/luci-theme-carbon/htdocs/luci-static/carbon" \
  "$PKG_DIR/mosdns/patches" \
  "$PKG_DIR/luci-app-mosdns/root/etc/init.d/mosdns" \
  "$PKG_DIR/luci-app-mosdns/root/usr/share/mosdns/mosdns.uc" \
  "$PKG_DIR/luci-app-mosdns/htdocs/luci-static/resources/view/mosdns/basic.js"; do
  if [ ! -e "$f" ]; then
    echo "::error::关键文件缺失: $f"
    exit 1
  fi
done
if ! grep -q 'src-git easytier ' feeds.conf.default; then
  echo "::error::feeds.conf.default 缺少 easytier feed，easytier / luci-app-easytier 会被 defconfig 剔除"
  exit 1
fi

echo "=========================================="
echo "diy-part1.sh 完成"
echo "=========================================="
