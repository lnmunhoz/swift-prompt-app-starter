#!/usr/bin/env bash
# One-time setup on a new Mac or a fresh copy of the template. Asks for your Apple team ID, bundle
# ID prefix, Xcode and iPhone, and saves them in git-ignored files:
#   Config/Local.xcconfig  DEVELOPMENT_TEAM, APP_BUNDLE_PREFIX
#   Local.mk               DEVELOPER_DIR, DEVICE, SIM
# Non-interactive: TEAM_ID=… BUNDLE_PREFIX=… XCODE=… DEVICE=… make setup
set -euo pipefail
cd "$(dirname "$0")/.."

ask() { # ask <var> <question> <default>
  local current="${!1:-}"
  if [ -n "$current" ]; then printf '%s\n' "$current"; return; fi
  if [ -t 0 ]; then
    local answer; read -r -p "$2 [${3}]: " answer </dev/tty; printf '%s\n' "${answer:-$3}"
  else
    printf '%s\n' "$3"
  fi
}

# Newest Xcode in /Applications that has the iOS 26 SDK; falls back to xcode-select.
default_xcode="$(xcode-select -p)"
for app in $(ls -d /Applications/Xcode*.app 2>/dev/null | sort -V -r); do
  sdk="$(DEVELOPER_DIR="$app/Contents/Developer" xcrun --sdk iphoneos --show-sdk-version 2>/dev/null || true)"
  if [ "${sdk%%.*}" -ge 26 ] 2>/dev/null; then default_xcode="$app/Contents/Developer"; break; fi
done

team="$(ask TEAM_ID "Apple Developer team ID (Xcode > Settings > Accounts; blank for Simulator only)" "")"
prefix="$(ask BUNDLE_PREFIX "Bundle ID prefix, like com.yourname" "com.example")"
xcode="$(ask XCODE "Xcode developer folder" "$default_xcode")"
echo "Connected iPhones:"; DEVELOPER_DIR="$xcode" xcrun devicectl list devices 2>/dev/null | sed -n '1,8p' || true
device="$(ask DEVICE "iPhone identifier for make device (blank to skip)" "")"

cat > Config/Local.xcconfig <<CFG
// Written by make setup. Git-ignored: your own signing details.
DEVELOPMENT_TEAM = $team
APP_BUNDLE_PREFIX = $prefix
CFG

cat > Local.mk <<MK
# Written by make setup. Git-ignored.
DEVELOPER_DIR := $xcode
DEVICE := $device
MK

git config core.hooksPath .githooks 2>/dev/null && echo "Pre-commit hook on (make lint before each commit)."
command -v xcodegen >/dev/null || echo "Install XcodeGen: brew install xcodegen"
command -v swiftlint >/dev/null || echo "Optional: brew install swiftlint (make lint skips it without)"
[ -f Config/Secrets.xcconfig ] || echo "Optional: cp Config/Secrets.xcconfig.example Config/Secrets.xcconfig to use Claude."
echo "Done. Next: make run"
