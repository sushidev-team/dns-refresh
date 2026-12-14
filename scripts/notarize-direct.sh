#!/bin/bash
# Only a protected GitHub environment supplies the Developer ID identity.
set -euo pipefail
umask 077
[[ "${RUNNER_ENVIRONMENT:-}" == github-hosted && "${GITHUB_REPOSITORY:-}" == sushidev-team/dns-refresh ]] || exit 1
: "${DEVELOPER_ID_P12_BASE64:?}" "${DEVELOPER_ID_PASSWORD:?}" "${APPLE_TEAM_ID:?}"
: "${NOTARY_KEY_ID:?}" "${NOTARY_ISSUER_ID:?}" "${NOTARY_KEY_P8_BASE64:?}" "${RUNNER_TEMP:?}"
[[ "$APPLE_TEAM_ID" =~ ^[A-Z0-9]{10}$ && "$NOTARY_KEY_ID" =~ ^[A-Za-z0-9]+$ ]]
work=$(mktemp -d "$RUNNER_TEMP/dns-notary.XXXXXXXX")
chain="$work/signing.keychain-db"
cleanup() {
  security delete-keychain "$chain" >/dev/null 2>&1 || true
  rm -rf "$work"
}
trap cleanup EXIT
printf '%s' "$DEVELOPER_ID_P12_BASE64" | base64 -D > "$work/identity.p12"
printf '%s' "$NOTARY_KEY_P8_BASE64" | base64 -D > "$work/notary.p8"
password=$(openssl rand -hex 32)
security create-keychain -p "$password" "$chain"
security set-keychain-settings -lut 1800 "$chain"
security unlock-keychain -p "$password" "$chain"
security import "$work/identity.p12" -k "$chain" -P "$DEVELOPER_ID_PASSWORD" \
  -T /usr/bin/codesign -T /usr/bin/security
security set-key-partition-list -S apple-tool:,apple:,codesign: -s -k "$password" "$chain" >/dev/null
unset DEVELOPER_ID_PASSWORD DEVELOPER_ID_P12_BASE64 NOTARY_KEY_P8_BASE64
identity=$(security find-identity -v -p codesigning "$chain" | awk -v team="($APPLE_TEAM_ID)" \
  '/"Developer ID Application: / && index($0,team) {print $2; exit}')
[[ "$identity" =~ ^[A-Fa-f0-9]{40}$ ]] || { echo 'Missing Developer ID Application identity for this team'; exit 1; }

app="build/DerivedData/Build/Products/Release/DNS Refresh.app"
codesign --force --keychain "$chain" --sign "$identity" --timestamp --options runtime "$app"
codesign --verify --strict --deep "$app"
codesign --display --verbose=4 "$app" 2>&1 | grep -Fx "TeamIdentifier=$APPLE_TEAM_ID"
ditto -c -k --keepParent "$app" "$work/submission.zip"
xcrun notarytool submit "$work/submission.zip" --key "$work/notary.p8" --key-id "$NOTARY_KEY_ID" \
  --issuer "$NOTARY_ISSUER_ID" --wait --timeout 35m --output-format json > "$work/result.json"
[[ "$(plutil -extract status raw "$work/result.json")" == Accepted ]] || {
  echo "Apple did not accept the app. Review the submission in your developer account."
  exit 1
}
xcrun stapler staple "$app"
mkdir -p build/download
ditto -c -k --keepParent "$app" build/download/DNS-Refresh-macOS.zip
ditto -x -k build/download/DNS-Refresh-macOS.zip "$work/check"
checked="$work/check/DNS Refresh.app"
codesign --verify --strict --deep "$checked"
xcrun stapler validate "$checked"
spctl --assess --type execute --verbose=2 "$checked"
(cd build/download && shasum -a 256 DNS-Refresh-macOS.zip > SHA256SUMS)
