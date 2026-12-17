#!/usr/bin/env bash
# 本仓库自检（Linux/macOS 均可运行，不依赖 macOS 工具链）：
#   - 所有 shell 脚本语法检查
#   - 工作流 YAML / 配置 JSON 可由 Python 解析
#   - 补丁文件存在且带统一 diff 头
#   - 若本地存在上游源码，则试应用补丁后再还原（验证可应用性）
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

echo "== shell 语法 =="
for f in scripts/*.sh; do
  bash -n "$f"
  echo "  [ok] $f"
done

echo "== YAML / JSON =="
python3 - <<'PY'
import json, yaml, glob
for p in sorted(glob.glob('.github/workflows/*.yml')):
    with open(p) as f:
        yaml.safe_load(f)
    print('  [ok]', p)
for p in sorted(glob.glob('config/*.example.json')):
    json.load(open(p))
    print('  [ok]', p)
PY

echo "== 补丁文件 =="
for p in patches/0*.patch; do
  grep -q '^--- ' "$p" && grep -q '^+++ ' "$p"
  echo "  [ok] $p"
done

echo "== 上游可应用性（可选） =="
RAW_UPSTREAM="${UPSTREAM_DIR:-upstream/Telegram-iOS}"
case "$RAW_UPSTREAM" in
  /*) UPSTREAM_DIR="$RAW_UPSTREAM" ;;
  *)  UPSTREAM_DIR="$ROOT/$RAW_UPSTREAM" ;;
esac
if [ -d "$UPSTREAM_DIR/.git" ]; then
  before="$(git -C "$UPSTREAM_DIR" status --porcelain | wc -l | tr -d ' ')"
  if [ "$before" != "0" ]; then
    echo "  [skip] 上游工作区有未提交改动，跳过试应用（避免覆盖）"
  else
    bash scripts/04_apply_patches.sh >/dev/null
    bash scripts/05_validate_sources.sh >/dev/null
    git -C "$UPSTREAM_DIR" checkout -- .
    echo "  [ok] 补丁应用 + 标记校验通过，已还原上游工作区"
  fi
else
  echo "  [skip] 未找到上游源码（$UPSTREAM_DIR）"
fi

echo "自检通过"
