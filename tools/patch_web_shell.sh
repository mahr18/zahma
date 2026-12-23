#!/usr/bin/env bash
# Run after every web export: the Godot shell is regenerated each time, so the
# page centring and the paper background have to be re-applied.
set -euo pipefail
HTML="build/web/index.html"
OLD='	background-color: black;
	overflow: hidden;
	touch-action: none;
}'
NEW='	background-color: #E7DFD0;
	overflow: hidden;
	touch-action: none;
	display: flex;
	align-items: center;
	justify-content: center;
}'
grep -qF "$OLD" "$HTML" || { echo "patch anchor missing"; exit 1; }
python3 - "$HTML" <<'PY'
import sys, pathlib
p = pathlib.Path(sys.argv[1]); s = p.read_text()
old = """	background-color: black;
	overflow: hidden;
	touch-action: none;
}"""
new = """	background-color: #E7DFD0;
	overflow: hidden;
	touch-action: none;
	display: flex;
	align-items: center;
	justify-content: center;
}"""
p.write_text(s.replace(old, new, 1))
PY
echo "shell patched"
