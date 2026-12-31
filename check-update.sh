#!/bin/bash
# Compare signed code only. This script never launches an app or changes TCC.
set -euo pipefail
if [[ $# != 2 ]]; then
    echo "사용법: $0 기존앱 새앱" >&2
    exit 2
fi
old=$1
new=$2
for app in "$old" "$new"; do
    codesign --verify --strict --deep "$app"
    if [[ "$(plutil -extract CFBundleIdentifier raw "$app/Contents/Info.plist")" != local.quickaction.palette ]]; then
        echo "QuickAction의 앱 식별자가 일치하지 않습니다." >&2
        exit 1
    fi
done
# Ad hoc signatures are displayed as an implicit (# designated) requirement.
requirement=$(codesign -d -r- "$old" 2>&1 | sed -nE 's/^(# )?designated => (.+)$/\2/p')
if [[ -z "$requirement" || "$requirement" == *$'\n'* ]]; then
    echo "기존 앱의 서명 요구 사항을 읽지 못했습니다." >&2
    exit 1
fi
if ! codesign --verify --strict "-R=$requirement" "$new"; then
    echo "새 앱이 기존 서명 조건과 다릅니다. 교체하면 화면 기록 권한을 다시 받아야 할 수 있습니다." >&2
    exit 1
fi
echo "기존 앱의 서명 조건을 통과했습니다. 실제 권한 상태는 macOS에서 판정합니다."
