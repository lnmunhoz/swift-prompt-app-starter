#!/usr/bin/env bash
# Refreshes the agent skills in .agents/skills from their GitHub repos (all MIT) and records the
# commit each came from in .agents/skills/SOURCES.md. Claude Code reads them through the
# symlinks in .claude/skills.
set -euo pipefail
cd "$(dirname "$0")/.."
skills=(
  "swiftui-pro|twostraws/SwiftUI-Agent-Skill|swiftui-pro"
  "swiftdata-pro|twostraws/SwiftData-Agent-Skill|swiftdata-pro"
  "swift-concurrency|AvdLee/Swift-Concurrency-Agent-Skill|skills/swift-concurrency"
  "swift-testing-expert|AvdLee/Swift-Testing-Agent-Skill|swift-testing-expert"
)
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
{
  echo "# Where these skills come from"
  echo
  echo "Copied by \`make skills\` on $(date +%Y-%m-%d). Each is MIT-licensed; its LICENSE is in its folder."
  echo
  echo "| Skill | Repo | Commit |"
  echo "|---|---|---|"
} > "$tmp/SOURCES.md"
for entry in "${skills[@]}"; do
  IFS='|' read -r skill repo path <<<"$entry"
  git clone -q --depth 1 "https://github.com/$repo.git" "$tmp/$skill-repo"
  commit="$(git -C "$tmp/$skill-repo" rev-parse --short HEAD)"
  rm -rf ".agents/skills/$skill"
  cp -R "$tmp/$skill-repo/$path" ".agents/skills/$skill"
  cp "$tmp/$skill-repo/LICENSE" ".agents/skills/$skill/LICENSE"
  ln -sfn "../../.agents/skills/$skill" ".claude/skills/$skill"
  echo "| $skill | [$repo](https://github.com/$repo) | $commit |" >> "$tmp/SOURCES.md"
  echo "$skill ← $repo@$commit"
done
mv "$tmp/SOURCES.md" .agents/skills/SOURCES.md
