#!/usr/bin/env bash
# 阶段 2/5：构建真机包（默认 release_arm64），产物输出到 dist/。
#   CONFIGURATION=debug_arm64|debug_sim_arm64|release_sim_arm64|release_arm64
#   SIM_ONLY=1        仅模拟器构建（--disableProvisioningProfiles）
#   BUILD_NUMBER=100001
#   OVERRIDE_XCODE=1
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
UPSTREAM_DIR="$ROOT/${UPSTREAM_DIR:-upstream/Telegram-iOS}"
CONFIG="$ROOT/config/dev.json"
CONFIGURATION="${CONFIGURATION:-release_arm64}"
BUILD_NUMBER="${BUILD_NUMBER:-$(date +%y%m%d%H)}"
DIST="$ROOT/dist"

[ -f "$CONFIG" ] || { echo "缺少 config/dev.json"; exit 1; }
[ -d "$UPSTREAM_DIR/.git" ] || { echo "缺少上游源码：先运行 scripts/01_fetch_upstream.sh"; exit 1; }

mkdir -p "$DIST"

args=(
  --cacheDir="$HOME/telegram-bazel-cache"
  build
  --configurationPath="$CONFIG"
  --buildNumber="$BUILD_NUMBER"
  --configuration="$CONFIGURATION"
  --outputBuildArtifactsPath="$DIST"
)

if [ "${SIM_ONLY:-0}" = "1" ]; then
  args+=(--disableProvisioningProfiles)
else
  args+=(--xcodeManagedCodesigning)
fi

if [ "${OVERRIDE_XCODE:-0}" = "1" ]; then
  args=(--overrideXcodeVersion "${args[@]}")
  echo "已启用 --overrideXcodeVersion"
fi

echo "配置：$CONFIGURATION  构建号：$BUILD_NUMBER  产物目录：$DIST"
cd "$UPSTREAM_DIR"
python3 build-system/Make/Make.py "${args[@]}"
ls -lh "$DIST"
