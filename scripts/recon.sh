#!/usr/bin/env bash
# 阶段 3：改造点勘察。在拉取的上游源码里 grep 关键词，输出命中统计到 docs/recon-report.md。
# 只读，不修改源码。可在 macOS / Linux 上运行。
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"
UPSTREAM="${UPSTREAM_DIR:-upstream/Telegram-iOS}"
OUT="docs/recon-report.md"

if [ ! -d "$UPSTREAM" ]; then
  echo "未找到上游源码目录 ${UPSTREAM}，请先运行 scripts/01_fetch_upstream.sh"
  exit 1
fi

mkdir -p docs
{
  echo "# 勘察报告（自动生成）"
  echo
  echo "- 生成时间：$(date '+%Y-%m-%d %H:%M:%S')"
  echo "- 上游 commit：$(cat config/upstream.commit 2>/dev/null || echo 未记录)"
  echo "- 说明：仅统计 Swift 文件命中情况，用于定位改造点；具体判断留空待人工填写到 docs/recon.md。"
  echo
} > "$OUT"

scan() {
  local title="$1" pattern="$2"
  local total
  total="$( { grep -rlI --include='*.swift' -E "$pattern" "$UPSTREAM" 2>/dev/null || true; } | wc -l | tr -d ' ')"
  {
    echo "## $title"
    echo
    echo '```'
    echo "$pattern"
    echo '```'
    echo
    echo "命中文件数：$total"
    echo
    echo "| 命中行数 | 文件 |"
    echo "|---:|---|"
    { grep -rcI --include='*.swift' -E "$pattern" "$UPSTREAM" 2>/dev/null || true; } \
      | awk -F: '$NF>0 {n=$NF; $NF=""; sub(/:$/, ""); print n "\t" $0}' \
      | sort -t$'\t' -k1,1nr | head -15 \
      | awk -F'\t' '{gsub(/^\.\.\/upstream\/Telegram-iOS\//,"",$2); sub(/[[:space:]]+$/,"",$2); printf "| %s | `%s` |\n", $1, $2}' || true
    echo
  } >> "$OUT"
}

scan "会员判定（账号状态计算与消费点）" 'isPremium|premiumStatus|isPremiumAccount|premiumPurchase'
scan "翻译（入口、模型与会员门）" 'translateText|translateMessage|TranslationManager|canTranslate|translationEnabled'
scan "下载（分片、并发、速度）" 'partSize|maxPart|partCount|downloadPart|maxConnections|downloadSpeed|filePartSize'

echo "报告已写入 $OUT"
echo "下一步：对照 docs/recon.md 的表格，把命中的关键文件归类为「展示层 / 请求层 / 服务端下发」，再确定改动方案。"
