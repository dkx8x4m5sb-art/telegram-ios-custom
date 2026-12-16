#!/usr/bin/env bash
# 阶段 2：生成 Xcode 工程并自动打开。
#   SIM_ONLY=1        跳过真机签名（--disableProvisioningProfiles），只用于模拟器
#   OVERRIDE_XCODE=1  跳过 Xcode 版本校验（--overrideXcodeVersion）
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
UPSTREAM_DIR="$ROOT/${UPSTREAM_DIR:-upstream/Telegram-iOS}"
CONFIG="$ROOT/config/dev.json"

[ -f "$CONFIG" ] || { echo "缺少 config/dev.json：先 cp config/dev.example.json config/dev.json 并填写"; exit 1; }
[ -d "$UPSTREAM_DIR/.git" ] || { echo "缺少上游源码：先运行 scripts/01_fetch_upstream.sh"; exit 1; }

args=(
  --cacheDir="$HOME/telegram-bazel-cache"
  generateProject
  --configurationPath="$CONFIG"
)

if [ "${SIM_ONLY:-0}" = "1" ]; then
  # Make.py 的签名来源三选一为必填，--disableProvisioningProfiles 不是该组的成员，
  # 因此仍要带上 --xcodeManagedCodesigning（其 resolve 不依赖本机证书），再叠加免 profile 开关
  args+=(--xcodeManagedCodesigning --disableProvisioningProfiles)
  echo "模式：仅模拟器（不签名）"
else
  args+=(--xcodeManagedCodesigning)
  echo "模式：Xcode 自动管理签名"
fi

if [ "${OVERRIDE_XCODE:-0}" = "1" ]; then
  args=(--overrideXcodeVersion "${args[@]}")
  echo "已启用 --overrideXcodeVersion"
fi

cd "$UPSTREAM_DIR"
python3 build-system/Make/Make.py "${args[@]}"
