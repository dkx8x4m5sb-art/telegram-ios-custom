#!/usr/bin/env bash
# 校验 dist/Telegram.ipa 的平台、架构与签名结构；可按 CONFIGURATION 自动判定期望平台：
#   CONFIGURATION 含 _sim_ → 期望 iOS Simulator；否则期望 iOS 真机（iphoneos）
#   EXPECT_UNSIGNED=1     → 期望未签名包（不应存在 _CodeSignature；默认 0：期望已签名）
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DIST="${DIST_DIR:-$ROOT/dist}"
IPA="${IPA_PATH:-$DIST/Telegram.ipa}"
CONFIGURATION="${CONFIGURATION:-}"
EXPECT="device"
case "$CONFIGURATION" in
  *_sim_*) EXPECT="simulator" ;;
esac
EXPECT_UNSIGNED="${EXPECT_UNSIGNED:-0}"

[ -f "$IPA" ] || { echo "[fail] 缺少 IPA：$IPA"; exit 1; }

python3 - "$IPA" "$EXPECT" "$EXPECT_UNSIGNED" <<'PY'
import plistlib
import struct
import sys
import zipfile

ipa, expect, expect_unsigned_raw = sys.argv[1], sys.argv[2], sys.argv[3]
expect_unsigned = expect_unsigned_raw == "1"
z = zipfile.ZipFile(ipa)
names = z.namelist()
plist_name = next((n for n in names if n.endswith("Telegram.app/Info.plist")), None)
app_dir = plist_name.rsplit("/", 1)[0] if plist_name else None
if not plist_name:
    print("[fail] IPA 内未找到 Telegram.app/Info.plist")
    sys.exit(1)

info = plistlib.loads(z.read(plist_name))
print("Bundle ID:", info.get("CFBundleIdentifier"))
print("Version:", info.get("CFBundleShortVersionString"), "build", info.get("CFBundleVersion"))
print("MinimumOSVersion:", info.get("MinimumOSVersion"))
print("DTPlatformName:", info.get("DTPlatformName"), "DTSDKName:", info.get("DTSDKName"))
print("CFBundleSupportedPlatforms:", info.get("CFBundleSupportedPlatforms"))

expected_platform = 7 if expect == "simulator" else 2
platform_name = {2: "iOS", 7: "iOS Simulator"}

binary = f"{app_dir}/Telegram"
data = z.read(binary)[:4096]
magic, cpu, sub, ft, ncmds, sz, flags, res = struct.unpack("<IiiIIIII", data[:32])
off = 32
found = []
for _ in range(ncmds):
    if off + 8 > len(data):
        break
    cmd, cmdsize = struct.unpack("<II", data[off:off + 8])
    if cmd == 0x32:
        platform, minos, sdk, ntools = struct.unpack("<IIII", data[off + 8:off + 24])
        found.append(("LC_BUILD_VERSION", platform, minos, sdk))
    elif cmd == 0x24:
        ver, sdk = struct.unpack("<II", data[off + 8:off + 16])
        found.append(("LC_VERSION_MIN_IPHONEOS", 2, ver, sdk))
    off += cmdsize

ok = True
cpu_name = {0x0100000C: "arm64", 0x0200000C: "arm64_32", 0x01000007: "x86_64"}.get(cpu & 0xFFFFFFFF, hex(cpu))
print("Mach-O:", "arm64" if cpu_name == "arm64" else cpu_name, found)
if not any(p == expected_platform for _, p, _, _ in found):
    print(f"[fail] 二进制平台与期望不一致（期望 {platform_name[expected_platform]}={expected_platform}）")
    ok = False
if cpu_name != "arm64":
    print("[fail] 期望 arm64 架构")
    ok = False

prefix = app_dir + "/"
ext_dirs = sorted({
    n[len(prefix):].split("/", 2)[1]
    for n in names
    if n.startswith(prefix + "PlugIns/") and len(n[len(prefix):].split("/")) > 2
    and n[len(prefix):].split("/", 2)[1].endswith(".appex")
})
exts = ext_dirs
bundles = [("Telegram.app", app_dir)] + [("PlugIns/" + ext, f"{app_dir}/PlugIns/{ext}") for ext in exts]
signed_bundles = []
for label, bundle_dir in bundles:
    if any(n.startswith(bundle_dir + "/_CodeSignature/") for n in names):
        signed_bundles.append(label)

has_profile = f"{app_dir}/embedded.mobileprovision" in names
print("Extensions:", exts)
print("Signed bundles:", signed_bundles if signed_bundles else "（无）")
print("embedded.mobileprovision:", "存在" if has_profile else "缺失")

if expect_unsigned:
    if signed_bundles:
        print(f"[fail] 期望未签名 IPA，但以下 bundle 含 _CodeSignature：{signed_bundles}")
        ok = False
    else:
        print("签名状态：未签名（无 _CodeSignature）")
else:
    if not signed_bundles:
        print("[fail] 缺少 _CodeSignature（未签名）")
        ok = False
    elif len(signed_bundles) != len(bundles):
        missing = [label for label, _ in bundles if label not in signed_bundles]
        print(f"[fail] 以下 bundle 缺少 _CodeSignature：{missing}")
        ok = False
    if expect == "device" and not has_profile:
        print("[fail] 真机包缺少 embedded.mobileprovision")
        ok = False

print("IPA files:", len(names))
if not ok:
    sys.exit(1)
print("IPA 校验通过：期望平台 =", expect, "| 期望签名 =", "未签名" if expect_unsigned else "已签名")
PY
