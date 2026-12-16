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

# build 子命令的签名来源三选一必填；xcodeManaged 不依赖本机证书，本地与 CI 通用
args+=(--xcodeManagedCodesigning)

# 模拟器构建：上游 build 子命令没有 --disableProvisioningProfiles，且无签名材料时
# 扩展 target 会引用缺失的 @build_configuration//provisioning:*.mobileprovision。
# 这里打一个最小补丁，让 build 传入 --//Telegram:disableProvisioningProfiles。
if [ "${SIM_ONLY:-0}" = "1" ]; then
  export TELEGRAM_DISABLE_PROVISIONING_PROFILES=1
  PATCH="$ROOT/patches/ci-sim-disable-provisioning-profiles.patch"
  if [ -f "$PATCH" ]; then
    if git -C "$UPSTREAM_DIR" apply --reverse --check "$PATCH" >/dev/null 2>&1; then
      echo "CI 补丁已在工作区"
    else
      git -C "$UPSTREAM_DIR" apply "$PATCH"
      echo "已应用 CI 补丁：模拟器构建跳过 provisioning profile"
    fi
  fi
fi

if [ "${OVERRIDE_XCODE:-0}" = "1" ]; then
  args=(--overrideXcodeVersion "${args[@]}")
  echo "已启用 --overrideXcodeVersion"
fi

echo "配置：$CONFIGURATION  构建号：$BUILD_NUMBER  产物目录：$DIST"
cd "$UPSTREAM_DIR"
python3 build-system/Make/Make.py "${args[@]}"
ls -lh "$DIST"
