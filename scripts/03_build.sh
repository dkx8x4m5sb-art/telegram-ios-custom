#!/usr/bin/env bash
# 阶段 2/5：构建安装包，产物输出到 dist/。
#   CONFIGURATION=debug_arm64|debug_sim_arm64|release_sim_arm64|release_arm64
#   SIM_ONLY=1        模拟器构建（--xcodeManagedCodesigning + --disableProvisioningProfiles）
#   SIM_ONLY=0        真机（iphoneos）未签名构建：禁用 codesign（ipa 内无 _CodeSignature），
#                     保留重新生成的假描述文件以满足 Bazel 规则；产出交给侧载工具（企业证书）重签。
#                     不给 SIM_ONLY 时按 CONFIGURATION 自动判断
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

if [ -z "${SIM_ONLY:-}" ]; then
  case "$CONFIGURATION" in
    *_sim_*) SIM_ONLY=1 ;;
    *) SIM_ONLY=0 ;;
  esac
fi
echo "SIM_ONLY=$SIM_ONLY"

# 上游 build 子命令没有 --disableProvisioningProfiles / 未签名开关，这里打一个最小补丁，
# 通过环境变量让 Make.py 给 bazel 注入：
#   TELEGRAM_DISABLE_PROVISIONING_PROFILES=1 -> --//Telegram:disableProvisioningProfiles
#   TELEGRAM_UNSIGNED_IPA=1                  -> --features=disable_legacy_signing（跳过 codesign）
PATCH="$ROOT/patches/ci-sim-disable-provisioning-profiles.patch"
if [ -f "$PATCH" ]; then
  if git -C "$UPSTREAM_DIR" apply --reverse --check "$PATCH" >/dev/null 2>&1; then
    echo "CI 补丁已在工作区"
  else
    git -C "$UPSTREAM_DIR" apply "$PATCH"
    echo "已应用 CI 补丁（Make.py 构建开关）"
  fi
fi

if [ "$SIM_ONLY" = "1" ]; then
  # 模拟器：签名来源三选一必填，xcodeManaged 不依赖本机证书，本地与 CI 通用；
  # 并注入 --//Telegram:disableProvisioningProfiles 避免扩展 target 引用缺失的 mobileprovision。
  args+=(--xcodeManagedCodesigning)
  export TELEGRAM_DISABLE_PROVISIONING_PROFILES=1
else
  # 真机未签名构建：--features=disable_legacy_signing 跳过所有 codesign；
  # 仍需保留描述文件属性（provisioning_profile_partial 要求设备构建必须有 profile），
  # 因此继续生成 bundle id 匹配、未过期的假描述文件。
  export TELEGRAM_UNSIGNED_IPA=1
  bash "$ROOT/scripts/08_prepare_device_codesigning.sh"
  args+=(--codesigningInformationPath="$ROOT/ci-fake-codesigning")
  echo "真机模式：未签名 IPA（跳过 codesign，供侧载工具重签）"
fi

if [ "${OVERRIDE_XCODE:-0}" = "1" ]; then
  args=(--overrideXcodeVersion "${args[@]}")
  echo "已启用 --overrideXcodeVersion"
fi

echo "配置：$CONFIGURATION  构建号：$BUILD_NUMBER  产物目录：$DIST"
cd "$UPSTREAM_DIR"
python3 build-system/Make/Make.py "${args[@]}"
ls -lh "$DIST"
