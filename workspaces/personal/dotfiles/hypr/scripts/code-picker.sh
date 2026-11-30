#!/usr/bin/env bash
set -euo pipefail

spec=$(mktemp /tmp/qs-code-picker-XXXXXX.json)
trap 'rm -f "$spec"' EXIT

cat > "$spec" <<'JSON'
{
  "prompt": "VS Code",
  "preset": "tiles",
  "items": [
    { "label": "Python",  "info": "Python",  "glyph": "", "accent": "#33ccff" },
    { "label": "Typst",   "info": "Typst",   "glyph": "󰈙", "accent": "#00ff99" },
    { "label": "Rust",    "info": "Rust",    "glyph": "", "accent": "#e5c07b" },
    { "label": "C++",     "info": "C++",     "glyph": "", "accent": "#f7768e" },
    { "label": "Flutter", "info": "Flutter", "glyph": "", "accent": "#33ccff" },
    { "label": ".NET",    "info": ".NET",    "glyph": "󰪮", "accent": "#bb9af7" },
    { "label": "Web",     "info": "Web",     "glyph": "󰖟", "accent": "#00ff99" }
  ]
}
JSON

raw=$("$HOME/code/projects/rig/configs/bin/qs-dmenu" --spec-json "$spec") || exit 0
choice=$(printf '%s\n' "$raw" | jq -r '.info // empty')
[ -n "$choice" ] && exec code --profile "$choice"
