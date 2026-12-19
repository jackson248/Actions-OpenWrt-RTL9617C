#!/bin/bash
#
# 基于 P3TERX/Actions-OpenWrt 模板改造
# File name: diy-part2.sh
# Description: RTL9617C OpenWrt DIY script part 2（在 .config 加载之后运行，cwd = openwrt 根目录）
#
#   1) 时区 Asia/Shanghai (CST-8)
#   2) 校验 files/www/iptv.m3u8 是否被带入（只校验，不生成）
#   3) 校验 MaoFan 默认主题脚本 files/etc/uci-defaults/99-luci-theme-maofan
#   4) 校验 Carbon / Vantage 主题保护脚本（同名覆盖上游，只注册不切默认主题）
#
# 本仓库原则：**除下面这几项，其余全部保持上游默认**。
#   - 不改默认 LAN 地址（上游 192.168.1.1）
#   - 不改主机名（上游 OpenWrt）
#   - 主题固定为 MaoFan：luci-theme-maofan 由 diy-part1.sh 拉到 package/maofan，
#     默认主题由 files/etc/uci-defaults/99-luci-theme-maofan 切换（不再编 Argon）
#   - 不加固件版本后缀（保持上游 DISTRIB_DESCRIPTION 原样）
#
# 想改其中任何一项时，在对应位置显式加回改写逻辑即可。

set -euo pipefail

echo "=========================================="
echo "默认值定制：时区 (diy-part2.sh)"
echo "=========================================="

# ---------------------------------------------------------
# 1. 修改 config_generate 的默认值（首次开机生成的 /etc/config/system）
#   只动时区，LAN / 主机名等保持上游。
# ---------------------------------------------------------
CFG="package/base-files/files/bin/config_generate"

if [ -f "$CFG" ]; then
  sed -i "s/option timezone.*/option timezone 'CST-8'/" "$CFG"
  sed -i "s/option zonename.*/option zonename 'Asia\/Shanghai'/" "$CFG"
  echo "✅ config_generate 默认时区 -> CST-8 / Asia/Shanghai"
else
  echo "::warning::未找到 $CFG，跳过默认值修改"
fi

# ---------------------------------------------------------
# 2. 校验 IPTV 列表已随 files/ 带入
#    workflow 在上一步已执行 `mv files openwrt/files`，OpenWrt 构建系统会把
#    files/ 的内容原样覆盖进 rootfs。这里只做存在性与内容校验，出问题早报错。
#    → 最终固件里的路径：/www/iptv.m3u8
#    → 访问地址：http://192.168.1.1/iptv.m3u8
# ---------------------------------------------------------
IPTV="files/www/iptv.m3u8"

if [ -f "$IPTV" ]; then
  if head -n 1 "$IPTV" | grep -q '^#EXTM3U'; then
    echo "✅ IPTV 列表已带入: /www/iptv.m3u8 ($(grep -c '^#EXTINF' "$IPTV") 个频道, $(wc -c < "$IPTV") 字节)"
  else
    echo "::error::$IPTV 首行不是 #EXTM3U，文件可能损坏"
    exit 1
  fi
else
  echo "::warning::files/www/iptv.m3u8 不存在，固件将不含 IPTV 列表"
fi

# ---------------------------------------------------------
# 3. 校验 MaoFan 默认主题的 uci-defaults 脚本已随 files/ 带入
#    → 固件路径：/etc/uci-defaults/99-luci-theme-maofan
#    首次启动 / sysupgrade 后把 luci.main.mediaurlbase 设为 /luci-static/maofan
# ---------------------------------------------------------
THEME_DEF="files/etc/uci-defaults/99-luci-theme-maofan"

if [ -f "$THEME_DEF" ]; then
  if grep -q "luci-static/maofan" "$THEME_DEF"; then
    echo "✅ MaoFan 默认主题脚本已带入: /etc/uci-defaults/99-luci-theme-maofan"
  else
    echo "::error::$THEME_DEF 内容异常（未找到 luci-static/maofan）"
    exit 1
  fi
else
  echo "::error::$THEME_DEF 不存在，固件首次启动不会切到 MaoFan 主题"
  exit 1
fi

# ---------------------------------------------------------
# 4. 校验 Carbon / Vantage 主题保护脚本已随 files/ 带入
#    OpenWrt 的 files/ 是 rootfs 覆盖层，会同名覆盖这两个主题包自带的
#    /etc/uci-defaults/30_luci-theme-*，只注册主题、不修改默认主题。
#    即使覆盖因故未生效，99-luci-theme-maofan 排在 30-* 之后也会把默认主题
#    纠正回 MaoFan；这里再做内容与存在性校验，双保险。
# ---------------------------------------------------------
check_theme_guard() {
  local f="$1" theme="$2"
  if [ ! -f "$f" ]; then
    echo "::error::$f 缺失，上游 30 脚本可能把默认主题切到 ${theme}"
    exit 1
  fi
  if ! grep -q "luci.themes.${theme}" "$f"; then
    echo "::error::$f 未注册主题 ${theme}"
    exit 1
  fi
  if grep -q 'mediaurlbase' "$f"; then
    echo "::error::$f 不应包含默认主题项（mediaurlbase），只允许注册主题"
    exit 1
  fi
  echo "✅ ${theme} 主题保护脚本已带入: /etc/uci-defaults/$(basename "$f")（只注册、不切默认主题）"
}

check_theme_guard "files/etc/uci-defaults/30_luci-theme-carbon" "Carbon"
check_theme_guard "files/etc/uci-defaults/30_luci-theme-vantage" "Vantage"

echo "=========================================="
echo "diy-part2.sh 完成"
echo "=========================================="
