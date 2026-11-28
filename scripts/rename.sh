#!/usr/bin/env bash
# Makes the template your app: sets the name people see and the bundle ID's last part.
#   make rename NAME="Recipe Box"   → shows "Recipe Box", bundle ID <prefix>.recipebox
# The Xcode target stays PromptApp (internal only); your prefix comes from make setup.
set -euo pipefail
cd "$(dirname "$0")/.."
name="${1:-}"
[ -n "$name" ] || { echo 'Usage: make rename NAME="Recipe Box"'; exit 1; }
id="$(printf '%s' "$name" | tr '[:upper:]' '[:lower:]' | tr -cd 'a-z0-9')"
[ -n "$id" ] || { echo "The name needs at least one letter or digit."; exit 1; }

sed -i '' -E "s/^APP_DISPLAY_NAME = .*/APP_DISPLAY_NAME = $name/" Config/Base.xcconfig
sed -i '' -E "s/^APP_BUNDLE_NAME = .*/APP_BUNDLE_NAME = $id/" Config/Base.xcconfig
sed -i '' -E "s/(static let title = )\".*\"/\1\"$name\"/" PromptApp/App/AppConfig.swift
echo "Renamed to \"$name\" (bundle ID ends in .$id)."
echo "Next: edit PromptApp/App/AppConfig.swift, PromptApp/Card/, README.md and SPEC.md for your app."
