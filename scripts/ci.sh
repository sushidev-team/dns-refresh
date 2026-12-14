#!/bin/bash
set -euo pipefail
python3 scripts/localize.py --check
python3 scripts/listing.py --check
python3 scripts/artwork_manifest.py
arch=$(uname -m)
common=(-project DNSRefresh.xcodeproj -destination "platform=macOS,arch=$arch" -derivedDataPath build/DerivedData)
for scheme in DNSRefresh DNSStore; do
    xcodebuild test -scheme "$scheme" "${common[@]}" -quiet
done
xcodebuild archive -scheme DNSStore "${common[@]}" -configuration Release \
  -archivePath "$PWD/build/Preview.xcarchive" CODE_SIGN_IDENTITY=- \
  STORE_PRIVACY_URL=https://example.org/privacy -quiet
python3 scripts/verify.py "build/Preview.xcarchive/Products/Applications/DNS Refresh.app" --preview
