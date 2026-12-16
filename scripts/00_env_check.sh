#!/usr/bin/env bash
# 阶段 1：环境检查。仅检查，不修改任何东西。
set -uo pipefail

fail=0
ok()   { printf '  [ok]   %s\n' "$1"; }
warn() { printf '  [warn] %s\n' "$1"; }
err()  { printf '  [fail] %s\n' "$1"; fail=1; }

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "$ROOT"

if [ "$(uname -s)" != "Darwin" ]; then
  err "当前不是 macOS，Telegram-iOS 只能在 macOS 上构建"
  exit 1
fi

echo "== 1. macOS =="
mac_ver="$(sw_vers -productVersion 2>/dev/null || echo unknown)"
echo "  macOS $mac_ver"
case "$mac_ver" in
  27.*) ok "macOS 27（与上游 versions.json 一致）" ;;
  *)    err "上游 versions.json 声明 macOS 27，当前 $mac_ver" ;;
esac

echo "== 2. Xcode =="
if command -v xcodebuild >/dev/null 2>&1; then
  xcode_ver="$(xcodebuild -version 2>/dev/null | awk '/^Xcode/{print $2}')"
  echo "  Xcode $xcode_ver"
  case "$xcode_ver" in
    27.1*|27.[2-9]*|27.[1-9][0-9]*) ok "Xcode >= 27.1（与上游 versions.json 一致）" ;;
    *) warn "上游声明 27.1，当前 ${xcode_ver}；可设 OVERRIDE_XCODE=1 跳过校验，但需自行处理编译错误" ;;
  esac
else
  err "未找到 xcodebuild，请安装 Xcode 27.1+ 并执行 sudo xcode-select -s /Applications/Xcode.app"
fi

echo "== 3. iOS SDK =="
sdk_ver="$(xcrun --sdk iphoneos --show-sdk-version 2>/dev/null || echo unknown)"
echo "  iPhoneOS SDK $sdk_ver"
case "$sdk_ver" in
  27.*) ok "iOS 27 SDK" ;;
  *)    err "需要 iOS 27 SDK，当前 $sdk_ver" ;;
esac

echo "== 4. 命令行工具 =="
for t in git python3 openssl; do
  if command -v "$t" >/dev/null 2>&1; then ok "$t"; else err "缺少 $t"; fi
done

echo "== 5. 磁盘空间 =="
avail_gb="$(df -g "$HOME" 2>/dev/null | awk 'NR==2{print $4}')"
avail_gb="${avail_gb:-0}"
echo "  主目录可用 ${avail_gb}GB"
if [ "$avail_gb" -ge 150 ]; then
  ok "磁盘 >= 150GB"
else
  warn "建议 >= 150GB（源码 + submodules + Bazel 缓存），当前 ${avail_gb}GB"
fi

echo "== 6. 配置文件 =="
if [ -f config/dev.json ]; then
  ok "config/dev.json 存在"
  if grep -q '<' config/dev.json; then
    warn "config/dev.json 里仍有占位符 <...>，请填写完整"
  fi
else
  warn "config/dev.json 不存在：cp config/dev.example.json config/dev.json 后填写"
fi

echo
if [ "$fail" -eq 0 ]; then
  echo "结果：通过"
else
  echo "结果：存在阻塞项，先解决上面的 [fail]"
  exit 1
fi
