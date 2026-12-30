#!/usr/bin/env bash
# Run make defconfig once, then verify target/subtarget/profile selection.
# Subtarget is detected dynamically (zx279133 / zx279132) so master/next/nnp
# all work; the resolved subtarget is exported to GITHUB_ENV for later steps.
# Usage: bash scripts/defconfig.sh <source_dir> [profile]
set -euo pipefail

SRC="${1:-$(pwd)}"
EXPECT_PROFILE="${2:-}"
cd "$SRC"

make defconfig

grep -q '^CONFIG_TARGET_zte=y' .config || {
  echo "::error::目标平台未选中 CONFIG_TARGET_zte"; exit 1; }

SUBTARGET=$(sed -n 's/^CONFIG_TARGET_zte_\(zx2791[0-9][0-9]\)=y/\1/p' .config | head -1)
if [ -z "$SUBTARGET" ]; then
  echo "::error::未选中任何 zte subtarget"
  grep '^CONFIG_TARGET_zte_zx2791' .config || true
  exit 1
fi
echo "Subtarget: ${SUBTARGET}"
[ -n "${GITHUB_ENV:-}" ] && echo "SUBTARGET=${SUBTARGET}" >> "$GITHUB_ENV"

N=$(grep -c '^CONFIG_TARGET_zte_zx2791[0-9][0-9]_DEVICE_.*=y' .config || true)
if [ "$N" -ne 1 ]; then
  echo "::error::应只选中 1 个机型，实际 $N 个"
  grep '^CONFIG_TARGET_zte_zx2791[0-9][0-9]_DEVICE_' .config || true
  exit 1
fi

SELECTED=$(grep '^CONFIG_TARGET_zte_zx2791[0-9][0-9]_DEVICE_.*=y' .config)
if [ -n "$EXPECT_PROFILE" ]; then
  grep -q "^CONFIG_TARGET_zte_${SUBTARGET}_DEVICE_${EXPECT_PROFILE}=y" .config || {
    echo "::error::机型不匹配：期望 $EXPECT_PROFILE，实际 $SELECTED"; exit 1; }
fi

echo "配置校验通过: $SELECTED"
