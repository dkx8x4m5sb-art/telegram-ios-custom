#!/usr/bin/env bash
# 阶段 4：把 patches/0*.patch（需求改造补丁）幂等地应用到上游源码。
# 只应用补丁，不构建。重复执行安全：已应用的补丁会跳过。
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
RAW_UPSTREAM="${UPSTREAM_DIR:-upstream/Telegram-iOS}"
case "$RAW_UPSTREAM" in
  /*) UPSTREAM_DIR="$RAW_UPSTREAM" ;;
  *)  UPSTREAM_DIR="$ROOT/$RAW_UPSTREAM" ;;
esac

if [ ! -d "$UPSTREAM_DIR/.git" ]; then
  echo "[fail] 缺少上游源码：$UPSTREAM_DIR（先运行 scripts/01_fetch_upstream.sh）"
  exit 1
fi

shopt -s nullglob
patches=("$ROOT"/patches/0*.patch)
if [ "${#patches[@]}" -eq 0 ]; then
  echo "[warn] patches/ 下没有 0*.patch"
  exit 0
fi

applied=0
skipped=0
for patch in "${patches[@]}"; do
  name="$(basename "$patch")"
  if git -C "$UPSTREAM_DIR" apply --reverse --check "$patch" >/dev/null 2>&1; then
    echo "[skip] 已应用：$name"
    skipped=$((skipped + 1))
  elif git -C "$UPSTREAM_DIR" apply --check "$patch" >/dev/null 2>&1; then
    git -C "$UPSTREAM_DIR" apply "$patch"
    echo "[ok]   已应用：$name"
    applied=$((applied + 1))
  else
    echo "[fail] 无法应用：$name（上游源码可能已变动，需更新补丁）"
    git -C "$UPSTREAM_DIR" apply --check "$patch" || true
    exit 1
  fi
done

echo "补丁处理完成：新应用 ${applied} 个，已存在 ${skipped} 个"
