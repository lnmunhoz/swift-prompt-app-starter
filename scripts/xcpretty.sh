#!/usr/bin/env bash
# Shortens xcodebuild's output to progress, warnings, errors and the result.
grep --line-buffered -E '^(CompileSwift|SwiftCompile|Ld |CodeSign|ProcessInfoPlistFile)|error:|warning:|BUILD (SUCCEEDED|FAILED)|TEST (SUCCEEDED|FAILED)|Test (Suite|Case)|✔|✘|Executed|passed|failed' \
  | grep --line-buffered -v -E 'warning: (Metadata extraction skipped|.*appintentsmetadataprocessor)' \
  | awk '{ print substr($0, 1, 200); fflush() }'
