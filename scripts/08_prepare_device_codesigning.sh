#!/usr/bin/env bash
# 为真机（iphoneos）构建准备可重签的假签名材料（仅 macOS 可用，依赖 security 工具）：
#   - 使用上游 build-system/fake-codesigning 里的自签证书与描述文件
#   - 把描述文件的 bundle id 替换为本次构建的 bundle id（扩展 profile 同步替换）
#   - 过期时间延长到 10 年后（上游自带 profile 已于 2026-10-30 过期，plisttool 会直接报错）
#   - 用自签证书重新做 CMS 签名
# 产物目录：ci-fake-codesigning/{certs,profiles}
#
# 说明：产出的 IPA 用自签证书签名，仅用于交给侧载工具（企业证书）重签，不能直接安装。
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
UPSTREAM_DIR="$ROOT/${UPSTREAM_DIR:-upstream/Telegram-iOS}"
CONFIG="$ROOT/config/dev.json"
OUT="$ROOT/ci-fake-codesigning"
SRC="$UPSTREAM_DIR/build-system/fake-codesigning"
FAKE_TEAM_ID="C67CF9S4VU"

command -v security >/dev/null 2>&1 || { echo "[fail] 仅支持 macOS（需要 security 工具）"; exit 1; }
[ -d "$SRC/profiles" ] || { echo "[fail] 未找到上游 fake-codesigning：$SRC"; exit 1; }
[ -f "$CONFIG" ] || { echo "[fail] 缺少 $CONFIG"; exit 1; }

BUNDLE_ID="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["bundle_id"])' "$CONFIG")"
TEAM_ID="$(python3 -c 'import json,sys; print(json.load(open(sys.argv[1]))["team_id"])' "$CONFIG")"
if [ "$TEAM_ID" != "$FAKE_TEAM_ID" ]; then
  echo "[fail] 真机假签名构建要求 config/dev.json 的 team_id 为 $FAKE_TEAM_ID（自签证书的团队），当前为 $TEAM_ID"
  exit 1
fi

rm -rf "$OUT"
mkdir -p "$OUT/certs" "$OUT/profiles"
cp "$SRC"/certs/* "$OUT/certs/"

KEYCHAIN="telegram-fake-profiles.keychain"
KPASS="telegram-fake-profiles"
P12="$SRC/certs/SelfSigned.p12"
ORIGINAL_KEYCHAINS="$(security list-keychains -d user | tr -d '"')"

security delete-keychain "$KEYCHAIN" >/dev/null 2>&1 || true
security create-keychain -p "$KPASS" "$KEYCHAIN"
security set-keychain-settings "$KEYCHAIN"
security unlock-keychain -p "$KPASS" "$KEYCHAIN"
# shellcheck disable=SC2086
security list-keychains -d user -s "$KEYCHAIN" $ORIGINAL_KEYCHAINS
security import "$P12" -k "$KEYCHAIN" -P '' -T /usr/bin/security -T /usr/bin/codesign >/dev/null
security set-key-partition-list -S apple-tool:,apple: -k "$KPASS" "$KEYCHAIN" >/dev/null

# 注意：这里不能用 `find-identity -v`。自签证书没有系统信任设置，-v（仅列可信/有效身份）会返回 0 个；
# 用 -p codesigning 列出全部代码签名身份即可（codesign 本身不要求证书被系统信任）。
IDENTITY="$(security find-identity -p codesigning "$KEYCHAIN" | sed -n 's/^[[:space:]]*[0-9]*) [0-9A-F]* "\(.*\)"/\1/p' | head -1)"
if [ -z "$IDENTITY" ]; then
  echo "[info] find-identity 未列出身份，改用证书主题名"
  IDENTITY="$(security find-certificate -c "Apple Distribution" -p "$KEYCHAIN" 2>/dev/null | openssl x509 -noout -subject -nameopt oneline,-esc_msb 2>/dev/null | sed -n 's/^subject=CN *= *\(.*\)$/\1/p' | head -1)"
fi
if [ -z "$IDENTITY" ]; then
  echo "[fail] 无法从 keychain 解析签名身份"
  security find-identity -p codesigning "$KEYCHAIN" || true
  exit 1
fi
echo "假签名身份：$IDENTITY"

TMPDIR="$(mktemp -d)"
cleanup() {
  rm -rf "$TMPDIR"
  # shellcheck disable=SC2086
  security list-keychains -d user -s $ORIGINAL_KEYCHAINS >/dev/null 2>&1 || true
  security delete-keychain "$KEYCHAIN" >/dev/null 2>&1 || true
}
trap cleanup EXIT

for f in "$SRC"/profiles/*.mobileprovision; do
  base="$(basename "$f")"
  security cms -D -i "$f" > "$TMPDIR/$base.plist"
  python3 - "$TMPDIR/$base.plist" "$TMPDIR/$base.new.plist" "$BUNDLE_ID" <<'PY'
import datetime
import plistlib
import sys
import uuid

src, dst, bundle_id = sys.argv[1:4]
data = plistlib.load(open(src, "rb"))


def replace(value):
    if isinstance(value, str):
        return value.replace("ph.telegra.Telegraph", bundle_id)
    if isinstance(value, list):
        return [replace(item) for item in value]
    if isinstance(value, dict):
        return {key: replace(item) for key, item in value.items()}
    return value


data = replace(data)
now = datetime.datetime.now(datetime.timezone.utc).replace(tzinfo=None)
data["CreationDate"] = now - datetime.timedelta(days=1)
data["ExpirationDate"] = now + datetime.timedelta(days=3650)
data["UUID"] = str(uuid.uuid4()).upper()
plistlib.dump(data, open(dst, "wb"))
PY
  if ! security cms -S -k "$KEYCHAIN" -N "$IDENTITY" -i "$TMPDIR/$base.new.plist" -o "$OUT/profiles/$base" 2>"$TMPDIR/cms.err"; then
    echo "  [info] security cms 签名失败，改用 openssl：$(cat "$TMPDIR/cms.err")"
    if [ ! -f "$TMPDIR/cert.pem" ]; then
      openssl pkcs12 -in "$SRC/certs/SelfSigned.p12" -passin pass: -nodes -clcerts -legacy -out "$TMPDIR/cert.pem" 2>/dev/null         || openssl pkcs12 -in "$SRC/certs/SelfSigned.p12" -passin pass: -nodes -clcerts -out "$TMPDIR/cert.pem"
      awk '/BEGIN CERTIFICATE/,/END CERTIFICATE/' "$TMPDIR/cert.pem" > "$TMPDIR/signercert.pem"
      awk '/BEGIN PRIVATE KEY/,/END PRIVATE KEY/' "$TMPDIR/cert.pem" > "$TMPDIR/signerkey.pem"
      if [ ! -s "$TMPDIR/signerkey.pem" ]; then
        awk '/BEGIN RSA PRIVATE KEY/,/END RSA PRIVATE KEY/' "$TMPDIR/cert.pem" > "$TMPDIR/signerkey.pem"
      fi
    fi
    openssl cms -sign -binary -nodetach -in "$TMPDIR/$base.new.plist" \
      -signer "$TMPDIR/signercert.pem" -inkey "$TMPDIR/signerkey.pem" -outform DER -out "$OUT/profiles/$base"
  fi
  echo "  [ok] $base"
done

echo "已生成假签名材料：$OUT（bundle id: $BUNDLE_ID，team id: $TEAM_ID）"
