#!/bin/bash
#
# 基于 P3TERX/Actions-OpenWrt 模板改造
# File name: diy-part1.sh
# Description: RTL9617C OpenWrt DIY script part 1（在 feeds update 之前运行，cwd = openwrt 根目录）
#
# 本仓库（jackson248/Actions-OpenWrt-RTL9617C）用途：
#   为天邑 TYFZA1 (2.5G ASIC / tianyi_tyfza1_2p5g_asic) 编译精简的 RTL9617C 原生 OpenWrt 固件。
#   所有附加插件（frpc / zerotier / homeproxy / gecoosac / upnp / FTTR / IPK 安装器 /
#   Squishy Bird / filebrowser 等）均已移除，本脚本不再拉取任何第三方 feed 或插件源码，
#   只保留上游 feeds 自带的 RTL9617C 原生软件包。

set -euo pipefail

echo "=========================================="
echo "RTL9617C DIY part 1（无附加插件）"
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

echo "=========================================="
echo "diy-part1.sh 完成"
echo "=========================================="
