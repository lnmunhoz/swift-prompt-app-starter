#!/usr/bin/env bash
# swift-format (comes with Xcode) and SwiftLint (brew install swiftlint). Exits non-zero on findings.
set -euo pipefail
cd "$(dirname "$0")/.."
[ -f Local.mk ] && export DEVELOPER_DIR="$(sed -n 's/^DEVELOPER_DIR *[?:]*= *//p' Local.mk | head -1)"
dirs=(PromptApp PromptAppTests PromptAppUITests Packages/PromptKit)
status=0
echo "swift-format…"
xcrun swift-format lint --strict --recursive --parallel "${dirs[@]}" || status=1
if command -v swiftlint >/dev/null; then
  echo "SwiftLint…"
  swiftlint lint --strict --quiet || status=1
else
  echo "SwiftLint not installed (brew install swiftlint); skipped."
fi
[ $status -eq 0 ] && echo "Lint clean."
exit $status
