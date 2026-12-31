#!/bin/bash
set -eu
cd "$(dirname "$0")"
export CACHE="${CACHE:-$PWD/.cache}"
APP="${1:-$PWD/build}/QuickAction.app"
# Keep any installed, permission-bearing copy intact. Build updates separately.
if [[ -n "${1:-}" && ( -e "$APP" || -L "$APP" ) ]]; then
    echo "기존 QuickAction을 덮어쓰면 화면 기록 권한이 끊길 수 있어요. 빈 출력 폴더를 지정하세요." >&2
    exit 1
fi
# The fingerprint is public. The signing key stays in the login keychain.
if [[ ! -f SigningIdentity.txt ]]; then
    echo "README.md의 빌드 안내에 따라 이 Mac의 코드 서명 인증서 지문을 SigningIdentity.txt에 저장하세요." >&2
    exit 1
fi
IDENTITY=$(cat SigningIdentity.txt)
if [[ ! "$IDENTITY" =~ ^[A-Fa-f0-9]{40}$ ]]; then
    echo "고정 서명 인증서 지문을 확인하세요." >&2
    exit 1
fi
if ! /usr/bin/security find-identity -p codesigning | grep -Fq " $IDENTITY "; then
    echo "로그인 키체인에서 지정된 서명을 찾을 수 없습니다. 임시 서명으로 대체하지 않습니다." >&2
    exit 1
fi
mkdir -p "$CACHE/QuickAction.iconset" "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp Info.plist "$APP/Contents/Info.plist"
swiftc -module-cache-path "$CACHE" -swift-version 5 -target arm64-apple-macosx15.0 -O -whole-module-optimization Sources/*.swift -o "$APP/Contents/MacOS/QuickAction"
swift -module-cache-path "$CACHE" Icon.swift "$CACHE/QuickAction.iconset"
iconutil -c icns -o "$APP/Contents/Resources/QuickAction.icns" "$CACHE/QuickAction.iconset"
cp Resources/* "$APP/Contents/Resources/"
/usr/bin/codesign -f --timestamp=none -s "$IDENTITY" "$APP"
requirement='identifier "local.quickaction.palette" and certificate leaf = H"'"$IDENTITY"'"'
/usr/bin/codesign --verify --strict --deep "-R=$requirement" "$APP"
codesign -d -r- "$APP"
echo "$APP"
