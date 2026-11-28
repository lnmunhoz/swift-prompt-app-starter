#!/bin/bash
# Renders docs/diagrams/*.mmd to light and dark PNGs for the README. GitHub's own Mermaid
# rendering doesn't show in its mobile app, so the README uses these images instead.
# Needs Node and Google Chrome.
set -euo pipefail
cd "$(dirname "$0")/../docs/diagrams"
chrome="/Applications/Google Chrome.app/Contents/MacOS/Google Chrome"
[ -x "$chrome" ] || { echo "Google Chrome is missing: it draws the diagrams."; exit 1; }
config=$(mktemp)
echo "{\"executablePath\": \"$chrome\"}" >"$config"
for source in *.mmd; do
  for theme in light dark; do
    PUPPETEER_SKIP_DOWNLOAD=1 npx -y @mermaid-js/mermaid-cli@12.2.0 -q -i "$source" \
      -o "${source%.mmd}-$theme.png" -c "theme-$theme.json" -p "$config" -b transparent -s 2
  done
done
rm "$config"
echo "Rendered: $(ls ./*.png | tr '\n' ' ')"
