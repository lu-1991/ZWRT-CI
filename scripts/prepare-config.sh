#!/usr/bin/env bash
# Compose .config for one ZWRT profile, copy patches/files overlay.
# Must be called AFTER feeds update/install.
# Usage: bash scripts/prepare-config.sh <profile>
set -euo pipefail

PROFILE="${1:?Usage: prepare-config.sh <profile>}"
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC="${BUILD_DIR:-$ROOT/openwrt}"
COMMON="$ROOT/configs/common.config"
DEVICE="$ROOT/configs/${PROFILE}.config"

[ -f "$COMMON" ] || { echo "缺少 $COMMON" >&2; exit 1; }
[ -f "$DEVICE" ] || { echo "缺少 $DEVICE" >&2; exit 1; }
[ -d "$SRC" ] || { echo "找不到上游源码目录 $SRC" >&2; exit 1; }

cat "$COMMON" "$DEVICE" > "$SRC/.config"

# Keep exactly one device profile selected.
sed -i '/^CONFIG_TARGET_zte_zx279133_DEVICE_.*=/d' "$SRC/.config"
echo "CONFIG_TARGET_zte_zx279133_DEVICE_${PROFILE}=y" >> "$SRC/.config"

# Extra patches: relative paths under patches/ mirror the upstream source tree.
if [ -d "$ROOT/patches" ]; then
  while IFS= read -r -d '' patch; do
    rel="${patch#"$ROOT/patches/"}"
    mkdir -p "$SRC/$(dirname "$rel")"
    cp "$patch" "$SRC/$rel"
    echo "应用补丁文件: $rel"
  done < <(find "$ROOT/patches" -type f ! -name 'README.md' ! -name '.gitkeep' -print0)
fi

# Optional files/ overlay, copied to the upstream source tree as-is.
if [ -d "$ROOT/files" ]; then
  mkdir -p "$SRC/files"
  cp -r "$ROOT/files/." "$SRC/files/"
  echo "已复制 files/ 覆盖层"
fi

# NOTE: defconfig is deliberately NOT run here.
# diy-part2.sh runs next; scripts/defconfig.sh expands .config exactly once.
echo "配置已生成: $SRC/.config (profile=$PROFILE)"
