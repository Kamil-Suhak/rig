#!/usr/bin/env bash
set -euo pipefail

if [ "${1:-}" != "--json" ]; then
  exec qs ipc call keybinds toggle
fi

CONF="$HOME/.config/hypr/keybinds.lua"
[ -f "$CONF" ] || exit 1

python3 - "$CONF" <<'PY'
import json
import re
import sys
from pathlib import Path

KEY_LABELS = {"equal": "=", "minus": "-", "slash": "/"}
text = Path(sys.argv[1]).read_text(encoding="utf-8", errors="replace")
pat = re.compile(
    r'hl\.bind\(\s*(?:mainMod\s*\.\.\s*"\s*\+\s*([^"]+)"|"([^"]+)")\s*,\s*(.+?)\)\s*(?:--\s*(.*))?$'
)
rows = []
for line in text.splitlines():
    m = pat.search(line.strip())
    if not m:
        continue
    key = f"SUPER + {m.group(1)}" if m.group(1) else m.group(2)
    parts = key.split(" + ")
    parts[-1] = KEY_LABELS.get(parts[-1], parts[-1])
    key = " + ".join(parts)
    comment = (m.group(4) or "").strip()
    desc = comment if comment else re.sub(r'^hl\.dsp\.exec_cmd\((.*)\)$', r'\1', m.group(3).strip()).strip('"\'')
    rows.append({"key": key, "desc": desc})
print(json.dumps(rows))
PY
