#!/bin/bash
# Build the full desktop app. Local builds require no Apple account.
set -euo pipefail
version=${1:-}
options=()
if [[ -n "$version" ]]; then
  [[ "$version" =~ ^(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)\.(0|[1-9][0-9]*)$ ]] || {
    echo 'Expected a version like 1.2.0' >&2
    exit 2
  }
  options+=("MARKETING_VERSION=$version" "CURRENT_PROJECT_VERSION=$version")
fi
xcodebuild build -project DNSRefresh.xcodeproj -scheme DNSRefresh -configuration Release \
  -derivedDataPath build/DerivedData -destination 'generic/platform=macOS' \
  ONLY_ACTIVE_ARCH=NO 'ARCHS=arm64 x86_64' CODE_SIGN_IDENTITY=- \
  ${options[@]+"${options[@]}"} -quiet
app="build/DerivedData/Build/Products/Release/DNS Refresh.app"
info="$app/Contents/Info.plist"
[[ "$(plutil -extract CFBundleIdentifier raw "$info")" == dev.sushi.dns ]]
if [[ -n "$version" ]]; then
  [[ "$(plutil -extract CFBundleShortVersionString raw "$info")" == "$version" ]]
fi
archs=$(lipo -archs "$app/Contents/MacOS/DNS Refresh")
[[ " $archs " == *" arm64 "* && " $archs " == *" x86_64 "* ]]
codesign --verify --deep --strict "$app"
echo "$app"
