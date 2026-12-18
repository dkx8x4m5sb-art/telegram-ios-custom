#!/usr/bin/env bash
# 阶段 4 快速校验（不编译）：
#   1) 检查改造标记是否已在预期文件里；
#   2) 在 macOS 上对已改动的 Swift 文件做语法解析（swiftc -parse），提前捕获补丁语法错误。
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
RAW_UPSTREAM="${UPSTREAM_DIR:-upstream/Telegram-iOS}"
case "$RAW_UPSTREAM" in
  /*) UPSTREAM_DIR="$RAW_UPSTREAM" ;;
  *)  UPSTREAM_DIR="$ROOT/$RAW_UPSTREAM" ;;
esac

[ -d "$UPSTREAM_DIR/.git" ] || { echo "[fail] 缺少上游源码：$UPSTREAM_DIR"; exit 1; }

echo "== 1. 改造标记检查 =="
check_marker() {
  local file="$1" marker="$2"
  if grep -q -- "$marker" "$UPSTREAM_DIR/$file"; then
    echo "  [ok] $file"
  else
    echo "  [fail] $file 缺少标记：$marker"
    exit 1
  fi
}
check_marker "submodules/TelegramUI/Sources/AccountContext.swift" "[custom]"
check_marker "submodules/TelegramUI/Components/Settings/SettingsModel/Sources/SettingsRows.swift" "[custom]"
check_marker "submodules/TelegramUI/Components/PeerInfo/PeerInfoScreen/Sources/PeerInfoSettingsItems.swift" "[custom]"
check_marker "submodules/TelegramUI/Components/ChatEntityKeyboardInputNode/Sources/ChatEntityKeyboardInputNode.swift" "[custom]"
check_marker "submodules/TelegramUI/Components/EntityKeyboard/Sources/EmojiPagerContentSignals.swift" "[custom]"
check_marker "submodules/TelegramUI/Components/TextProcessingScreen/Sources/TextProcessingScreen.swift" "[custom]"
check_marker "submodules/TelegramUI/Components/TextProcessingScreen/Sources/TextProcessingTranslateContentComponent.swift" "[custom]"
check_marker "submodules/TelegramCore/Sources/Network/FetchV2.swift" "[custom]"
check_marker "submodules/TelegramUI/Sources/Chat/ChatControllerLoadDisplayNode.swift" "[custom]"
check_marker "submodules/TelegramCore/Sources/Account/Account.swift" "[custom]"
check_marker "submodules/TelegramUI/Sources/SharedAccountContext.swift" "[custom]"
check_marker "submodules/TelegramUI/Sources/TelegramRootController.swift" "[custom]"
check_marker "submodules/TelegramUI/Sources/AppDelegate.swift" "[custom]"
check_marker "submodules/SettingsUI/Sources/Language Selection/LocalizationListControllerNode.swift" "[custom]"
check_marker "submodules/TelegramUI/Sources/ChatControllerNode.swift" "[custom]"

echo "== 2. Swift 语法解析 =="
if command -v swiftc >/dev/null 2>&1; then
  changed=()
  while IFS= read -r f; do
    [ -n "$f" ] && changed+=("$f")
  done < <(git -C "$UPSTREAM_DIR" diff --name-only -- '*.swift')
  if [ "${#changed[@]}" -eq 0 ]; then
    echo "  [warn] 未发现已修改的 Swift 文件"
  else
    echo "  解析 ${#changed[@]} 个文件："
    ok=0
    for f in "${changed[@]}"; do
      if swiftc -parse "$UPSTREAM_DIR/$f" >/tmp/swiftc_parse.log 2>&1; then
        echo "    [ok] $f"
        ok=$((ok + 1))
      else
        echo "    [fail] $f"
        cat /tmp/swiftc_parse.log
        exit 1
      fi
    done
    echo "  语法解析通过：$ok 个文件"
  fi
else
  echo "  [skip] 当前环境无 swiftc，跳过语法解析（在 macOS runner 上会执行）"
fi

echo "校验通过"
