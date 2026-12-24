#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")/.."
tmp="$(mktemp -d)"
trap 'rm -rf "$tmp"' EXIT
kit=NotchPrompterKit/Sources/NotchPrompterKit
run_suite() {
    local name="$1"
    shift
    xcrun swiftc -module-cache-path "$PWD/.module-cache" "Tools/${name}Tests/main.swift" "$@" -o "$tmp/$name"
    "$tmp/$name"
}
run_suite Pacing NotchPrompter/ScrollPacing.swift
run_suite Caption NotchPrompter/Subtitles.swift
run_suite Notes "$kit/NoteMarkup.swift" "$kit/VoiceMatcher.swift" "$kit/ScriptLibrary.swift"
run_suite Matcher "$kit/VoiceMatcher.swift"
