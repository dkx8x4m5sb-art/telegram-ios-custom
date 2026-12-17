#!/usr/bin/env bash
# 校验 dist/Telegram.ipa 的平台、架构与签名结构；可按 CONFIGURATION 自动判定期望平台：
#   CONFIGURATION 含 _sim_ → 期望 iOS Simulator；否则期望 iOS 真机（iphoneos）
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
DIST="${DIST_DIR:-$ROOT/dist}"
IPA="${IPA_PATH:-$DIST/Telegram.ipa}"
CONFIGURATION="${CONFIGURATION:-}"
EXPECT="device"
case "$CONFIGURATION" in
  *_sim_*) EXPECT="simulator" ;;
esac

[ -f "$IPA" ] || { echo "[fail] 缺少 IPA：$IPA"; exit 1; }

python3 - "$IPA" "$EXPECT" <<'PY'
import plistlib
import struct
import sys
import zipfile

ipa, expect = sys.argv[1], sys.argv[2]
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
if not any(n.startswith(f"{app_dir}/_CodeSignature/") for n in names):
    print("[fail] 缺少 _CodeSignature（未签名）")
    ok = False
if expect == "device" and not any(n == f"{app_dir}/embedded.mobileprovision" for n in names):
    print("[fail] 真机包缺少 embedded.mobileprovision")
    ok = False

prefix = app_dir + "/"
exts = sorted({n[len(prefix):].split("/", 1)[0] for n in names if n.startswith(prefix) and ".appex/" in n})
print("Extensions:", exts)
print("IPA files:", len(names))
if not ok:
    sys.exit(1)
print("IPA 校验通过：期望平台 =", expect)
PY
