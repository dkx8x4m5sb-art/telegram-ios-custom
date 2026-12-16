#!/usr/bin/env bash
# 阶段 1/2：克隆或更新上游 Telegram-iOS（含 submodules），记录 commit。
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

UPSTREAM_DIR="${UPSTREAM_DIR:-upstream/Telegram-iOS}"
REPO_URL="https://github.com/TelegramMessenger/Telegram-iOS.git"

if [ ! -d "$UPSTREAM_DIR/.git" ]; then
  mkdir -p "$(dirname "$UPSTREAM_DIR")"
  echo "首次克隆上游（含 submodules，耗时较长）..."
  git clone --recursive -j8 "$REPO_URL" "$UPSTREAM_DIR"
else
  echo "更新上游（不切换分支，只更新已检出的提交与 submodules）..."
  git -C "$UPSTREAM_DIR" fetch --all --tags --prune
  git -C "$UPSTREAM_DIR" submodule update --init --recursive -j8
fi

commit="$(git -C "$UPSTREAM_DIR" rev-parse --short HEAD)"
mkdir -p config
printf '%s\n' "$commit" > config/upstream.commit

echo "上游 commit：${commit}（已写入 config/upstream.commit）"
echo "上游 versions.json："
sed 's/^/  /' "$UPSTREAM_DIR/versions.json"
echo "如需固定到某个具体提交：git -C $UPSTREAM_DIR checkout <commit> && git -C $UPSTREAM_DIR submodule update --init --recursive"
