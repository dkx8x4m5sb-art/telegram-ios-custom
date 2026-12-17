#!/usr/bin/env bash
# 模拟器启动冒烟测试（仅 macOS + 已构建模拟器产物时可用）：
#   - 找到 dist/ 下的 .app
#   - 启动一个可用的 iPhone 模拟器，安装并启动 App
#   - 等待后截图 + 抓取进程日志，输出到 smoke/
# 失败不归属构建失败时可在 workflow 里 continue-on-error，由日志判断。
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DIST_DIR="${DIST_DIR:-$ROOT/dist}"
OUT_DIR="${SMOKE_OUT_DIR:-$ROOT/smoke}"

command -v xcrun >/dev/null 2>&1 || { echo "[skip] 非 macOS 环境，跳过模拟器冒烟"; exit 0; }
[ -d "$DIST_DIR" ] || { echo "[fail] 缺少产物目录：$DIST_DIR"; exit 1; }

APP_PATH="$(find "$DIST_DIR" -maxdepth 5 -type d -name '*.app' | head -1 || true)"
UNPACK_DIR=""
if [ -z "$APP_PATH" ] && [ -f "$DIST_DIR/Telegram.ipa" ]; then
  UNPACK_DIR="$(mktemp -d)"
  echo "从 Telegram.ipa 解包：$DIST_DIR/Telegram.ipa"
  unzip -q -o "$DIST_DIR/Telegram.ipa" -d "$UNPACK_DIR"
  APP_PATH="$(find "$UNPACK_DIR" -maxdepth 4 -type d -name '*.app' | head -1 || true)"
fi
if [ -z "$APP_PATH" ]; then
  echo "[fail] 未在 $DIST_DIR 找到 .app / Telegram.ipa 产物："
  find "$DIST_DIR" -maxdepth 3 | head -50
  exit 1
fi
echo "App: $APP_PATH"

if [ ! -f "$APP_PATH/Info.plist" ]; then
  echo "[fail] 缺少 Info.plist"
  exit 1
fi
BUNDLE_ID="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleIdentifier' "$APP_PATH/Info.plist")"
echo "Bundle ID: $BUNDLE_ID"

UDID="$(xcrun simctl list devices available -j | python3 -c "
import sys, json
d = json.load(sys.stdin).get('devices', {})
for runtime, devices in d.items():
    for dev in devices:
        if dev.get('isAvailable') and 'iPhone' in dev.get('name', ''):
            print(dev['udid'])
            raise SystemExit
" || true)"
if [ -z "$UDID" ]; then
  echo "[fail] 没有可用的 iPhone 模拟器设备"
  xcrun simctl list devices available | head -40
  exit 1
fi
echo "Simulator UDID: $UDID"

mkdir -p "$OUT_DIR"
xcrun simctl boot "$UDID" 2>/dev/null || true
xcrun simctl bootstatus "$UDID" -b

xcrun simctl install "$UDID" "$APP_PATH"
if [ "${SMOKE_DEBUG_ACCOUNT:-0}" = "1" ]; then
  echo "调试账号模式启动（跳过登录，自动打开设置页）"
  SIMCTL_CHILD_TELEGRAM_CUSTOM_DEBUG_ACCOUNT=1 SIMCTL_CHILD_TELEGRAM_CUSTOM_DEBUG_OPEN_SETTINGS=1 xcrun simctl launch "$UDID" "$BUNDLE_ID" || true
else
  xcrun simctl launch "$UDID" "$BUNDLE_ID" || true
fi
sleep 20

xcrun simctl io "$UDID" screenshot "$OUT_DIR/launch.png" || true
# 采集设备日志（构建后 runner 磁盘通常只剩数 GB，空间不足时直接跳过，避免 ENOSPC）
FREE_MB="$(df -m "$OUT_DIR" | tail -1 | awk '{print $4}')"
if [ "${FREE_MB:-0}" -gt 500 ]; then
  xcrun simctl spawn "$UDID" log show --last 45s --style compact 2>/dev/null | grep -iE "$BUNDLE_ID|Telegram" | tail -80 > "$OUT_DIR/launch.log" || true
else
  echo "[skip] 磁盘可用仅 ${FREE_MB:-0}MB，跳过采集 launch.log"
fi
xcrun simctl terminate "$UDID" "$BUNDLE_ID" 2>/dev/null || true
xcrun simctl shutdown "$UDID" 2>/dev/null || true

echo "冒烟产物："
ls -lh "$OUT_DIR" || true
[ -f "$OUT_DIR/launch.png" ] || { echo "[fail] 未生成截图"; exit 1; }
echo "模拟器启动冒烟完成"
