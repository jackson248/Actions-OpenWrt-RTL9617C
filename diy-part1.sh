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
#   已移除且不再拉取：frpc / zerotier / homeproxy / gecoosac / Squishy Bird。

set -euo pipefail

echo "=========================================="
echo "RTL9617C DIY part 1（FTTR / IPK 安装器 / MaoFan 主题）"
echo "=========================================="

# ---------------------------------------------------------
# 修复 crysister/rtl9617c-immortalwrt 上游 image/Makefile 中的包名拼写错误：
# net/conntrack-tools 只产出 conntrack / conntrackd，没有名为 conntrack-tools 的包，
# 在 PER_DEVICE_ROOTFS=y 下会导致最后 apk 组装 rootfs 报 "conntrack-tools (no such package)"。
# ---------------------------------------------------------
IMG_MK="target/linux/rtl9617c/image/Makefile"
if [ -f "$IMG_MK" ] && grep -qw 'conntrack-tools' "$IMG_MK"; then
  sed -i 's/\bconntrack-tools\b/conntrack/g' "$IMG_MK"
  echo "✅ 已修正 $IMG_MK 中的 conntrack-tools -> conntrack"
else
  echo "ℹ️ 无需修正 $IMG_MK（不存在 conntrack-tools 或由上游官方源码提供）"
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

echo "=========================================="
echo "diy-part1.sh 完成"
echo "=========================================="
