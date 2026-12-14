#!/bin/bash
# Intended only for a fresh, hosted GitHub macOS runner.
set -euo pipefail
umask 077
[[ "${RUNNER_ENVIRONMENT:-}" == github-hosted && "${GITHUB_REF:-}" == refs/heads/main ]] || exit 1
: "${APPLE_TEAM_ID:?}" "${MAC_CERTIFICATES_P12_BASE64:?}" "${MAC_CERTIFICATES_PASSWORD:?}"
: "${MAC_PROFILE_BASE64:?}" "${PRIVACY_URL:?}" "${RUNNER_TEMP:?}"
[[ "$PRIVACY_URL" =~ ^https://[^/]+/ && "$APPLE_TEAM_ID" =~ ^[A-Z0-9]{10}$ ]] || exit 1

work=$(mktemp -d "$RUNNER_TEMP/dns.XXXXXXXX")
chain="$work/signing.keychain-db"
profile=""
cleanup() {
  security delete-keychain "$chain" >/dev/null 2>&1 || true
  if [[ -n "$profile" ]]; then rm -f "$profile"; fi
  rm -rf "$work"
}
trap cleanup EXIT
printf '%s' "$MAC_CERTIFICATES_P12_BASE64" | base64 -D > "$work/keys.p12"
printf '%s' "$MAC_PROFILE_BASE64" | base64 -D > "$work/store.provisionprofile"
security cms -D -i "$work/store.provisionprofile" -o "$work/profile.plist"
uuid=$(plutil -extract UUID raw "$work/profile.plist")
[[ "$uuid" =~ ^[0-9A-Fa-f-]{36}$ ]] || exit 1
[[ "$(plutil -extract TeamIdentifier.0 raw "$work/profile.plist")" == "$APPLE_TEAM_ID" ]]
profiles="$HOME/Library/Developer/Xcode/UserData/Provisioning Profiles"
mkdir -p "$profiles"
[[ ! -e "$profiles/$uuid.provisionprofile" ]] || exit 1
profile="$profiles/$uuid.provisionprofile"
cp "$work/store.provisionprofile" "$profile"

password=$(openssl rand -hex 32)
security create-keychain -p "$password" "$chain"
security set-keychain-settings -lut 3600 "$chain"
security unlock-keychain -p "$password" "$chain"
security import "$work/keys.p12" -k "$chain" -P "$MAC_CERTIFICATES_PASSWORD" \
  -T /usr/bin/codesign -T /usr/bin/productbuild -T /usr/bin/security
security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k "$password" "$chain" >/dev/null
security list-keychains -d user -s "$chain" "$HOME/Library/Keychains/login.keychain-db"
unset MAC_CERTIFICATES_PASSWORD MAC_CERTIFICATES_P12_BASE64 MAC_PROFILE_BASE64
identities=$(security find-identity -v "$chain")
application=$(awk '/"Apple Distribution: |"3rd Party Mac Developer Application: / {print $2; exit}' <<< "$identities")
installer=$(awk '/"3rd Party Mac Developer Installer: |"Mac Installer Distribution: / {print $2; exit}' <<< "$identities")
: "${application:?Missing application signing certificate}" "${installer:?Missing installer certificate}"
archive="$PWD/build/Distribution.xcarchive"
build_number=$((1000 + GITHUB_RUN_NUMBER * 10 + GITHUB_RUN_ATTEMPT))
xcodebuild archive -project DNSRefresh.xcodeproj -scheme DNSStore -configuration Release \
  -destination 'generic/platform=macOS' -derivedDataPath build/DerivedData -archivePath "$archive" \
  CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM="$APPLE_TEAM_ID" CODE_SIGN_IDENTITY="$application" \
  PROVISIONING_PROFILE_SPECIFIER="$uuid" CURRENT_PROJECT_VERSION="$build_number" \
  STORE_PRIVACY_URL="$PRIVACY_URL" -quiet
app="$archive/Products/Applications/DNS Refresh.app"
python3 scripts/verify.py "$app" --distribution
productbuild --component "$app" /Applications --sign "$installer" --keychain "$chain" build/DNSRefresh.pkg
pkgutil --check-signature build/DNSRefresh.pkg
