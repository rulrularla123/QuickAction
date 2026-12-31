#!/bin/bash
set -eu
cd "$(dirname "$0")"
export CACHE="${CACHE:-$PWD/.cache}"
mkdir -p "$CACHE"
cp Resources/cmudict.dict Resources/GameChat.txt "$CACHE/"
swiftc -O -D PANEL_SMOKE_TEST -module-cache-path "$CACHE" -swift-version 5 -target arm64-apple-macosx15.0 Sources/*.swift Tests/PanelSmoke.swift -o "$CACHE/qa-panel"
"$CACHE/qa-panel"
