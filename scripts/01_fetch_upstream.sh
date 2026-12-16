#!/usr/bin/env bash
# 阶段 1/2：克隆或更新上游 Telegram-iOS（含 submodules），记录 commit。
# 若 config/upstream.pin 存在且非空，则强制检出该提交，保证补丁与构建可复现。
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

UPSTREAM_DIR="${UPSTREAM_DIR:-upstream/Telegram-iOS}"
REPO_URL="https://github.com/TelegramMessenger/Telegram-iOS.git"
PIN_FILE="$ROOT/config/upstream.pin"
PIN=""
if [ -f "$PIN_FILE" ]; then
  PIN="$(tr -d '[:space:]' < "$PIN_FILE" || true)"
fi

if [ ! -d "$UPSTREAM_DIR/.git" ]; then
  mkdir -p "$(dirname "$UPSTREAM_DIR")"
  echo "首次克隆上游（耗时较长）..."
  git clone "$REPO_URL" "$UPSTREAM_DIR"
  if [ -n "$PIN" ]; then
    echo "检出锁定提交：$PIN"
    git -C "$UPSTREAM_DIR" checkout -f "$PIN"
  fi
  echo "拉取 submodules..."
  git -C "$UPSTREAM_DIR" submodule update --init --recursive -j8
else
  echo "更新上游..."
  git -C "$UPSTREAM_DIR" fetch --all --tags --prune
  if [ -n "$PIN" ] && [ "$(git -C "$UPSTREAM_DIR" rev-parse HEAD)" != "$PIN" ]; then
    echo "切换到锁定提交：$PIN"
    git -C "$UPSTREAM_DIR" checkout -f "$PIN"
  fi
  git -C "$UPSTREAM_DIR" submodule update --init --recursive -j8
fi

commit="$(git -C "$UPSTREAM_DIR" rev-parse --short HEAD)"
mkdir -p config
printf '%s\n' "$commit" > config/upstream.commit

echo "上游 commit：${commit}（已写入 config/upstream.commit）"
echo "上游 versions.json："
sed 's/^/  /' "$UPSTREAM_DIR/versions.json"
if [ -z "$PIN" ]; then
  echo "提示：config/upstream.pin 为空，当前跟随上游默认分支；固定提交可避免补丁因上游更新而失效"
fi
