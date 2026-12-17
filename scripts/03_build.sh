#!/usr/bin/env bash
# 阶段 2/5：构建安装包，产物输出到 dist/。
#   CONFIGURATION=debug_arm64|debug_sim_arm64|release_sim_arm64|release_arm64
#   SIM_ONLY=1        模拟器构建（--xcodeManagedCodesigning + --disableProvisioningProfiles）
#   SIM_ONLY=0        真机（iphoneos）构建：使用自签证书 + 重新生成的假描述文件（ci-fake-codesigning），
#                     产出可用侧载工具（企业证书）重签的 IPA；不给 SIM_ONLY 时按 CONFIGURATION 自动判断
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

if [ "$SIM_ONLY" = "1" ]; then
  # 模拟器：签名来源三选一必填，xcodeManaged 不依赖本机证书，本地与 CI 通用
  args+=(--xcodeManagedCodesigning)

  # 模拟器构建：上游 build 子命令没有 --disableProvisioningProfiles，且无签名材料时
  # 扩展 target 会引用缺失的 @build_configuration//provisioning:*.mobileprovision。
  # 这里打一个最小补丁，让 build 传入 --//Telegram:disableProvisioningProfiles。
  export TELEGRAM_DISABLE_PROVISIONING_PROFILES=1
  PATCH="$ROOT/patches/ci-sim-disable-provisioning-profiles.patch"
  if [ -f "$PATCH" ]; then
    if git -C "$UPSTREAM_DIR" apply --reverse --check "$PATCH" >/dev/null 2>&1; then
      echo "CI 补丁已在工作区"
    else
      git -C "$UPSTREAM_DIR" apply "$PATCH"
      echo "已应用 CI 补丁：模拟器构建跳过 provisioning profile"
    fi
  fi
else
  # 真机：用自签证书 + 重新生成的未过期假描述文件（bundle id 与 config/dev.json 一致），
  # 产出 iphoneos IPA，交给侧载工具用企业证书重签后安装。
  bash "$ROOT/scripts/08_prepare_device_codesigning.sh"
  args+=(--codesigningInformationPath="$ROOT/ci-fake-codesigning")
  ( cd "$UPSTREAM_DIR" && python3 build-system/Make/ImportCertificates.py --path "$ROOT/ci-fake-codesigning/certs" )
fi

if [ "${OVERRIDE_XCODE:-0}" = "1" ]; then
  args=(--overrideXcodeVersion "${args[@]}")
  echo "已启用 --overrideXcodeVersion"
fi

echo "配置：$CONFIGURATION  构建号：$BUILD_NUMBER  产物目录：$DIST"
cd "$UPSTREAM_DIR"
python3 build-system/Make/Make.py "${args[@]}"
ls -lh "$DIST"
