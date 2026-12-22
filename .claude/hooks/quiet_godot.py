"""PreToolUse hook on Bash: on a person's Windows PC, refuses to start Godot with a window the plain way (#733).

Why: a Godot window started by a session or worker jumps in front of what the person is doing,
takes the keyboard and mouse and plays sounds. `godot/tools/quiet.py` runs the same thing on an
invisible desktop. `--headless` runs have no window and pass. QUIET_SHOW=1 in the command means a
person asked to watch it. Exit code 2 blocks the call and shows the message to Claude.
"""
import json, os, re, sys

try:
    data = json.load(sys.stdin)
except Exception:
    sys.exit(0)
cmd = (data.get("tool_input") or {}).get("command") or ""
# FORCE_NT lets the self-test check this on any system.
if os.name != "nt" and not os.environ.get("QUIET_GODOT_FORCE_NT"):
    sys.exit(0)  # cloud and CI have no screen to disturb
# The Godot executable used as a program that runs something (not `ls C:/Godot`, not a grep for its name).
if not re.search(r"Godot_v[\w.\-]*\.exe[\"']?\s+(\S+\s+)*?(-s|--script|--path|--import|res://\S+\.tscn)\b", cmd):
    sys.exit(0)
if "quiet.py" in cmd or "QUIET_SHOW" in cmd:
    sys.exit(0)
# Every Godot call in the command must be headless: split on the shell's separators.
for part in re.split(r"&&|\|\||[;\n|]", cmd):
    if re.search(r"Godot_v[\w.\-]*\.exe", part) and "--headless" not in part:
        print("Blocked: this would open a Godot window on the person's screen. Run it in the background instead: "
              "`python godot/tools/quiet.py <the same Godot arguments>` (e.g. `python godot/tools/quiet.py -s "
              "res://tools/shot.gd -- cellar out.png`). Tests: add `--headless`. If your branch has no quiet.py yet, call the "
              "main checkout's copy from your folder: `python \"$CLAUDE_PROJECT_DIR/godot/tools/quiet.py\" ...` "
              "(it uses the `godot/` of the folder you run it from).", file=sys.stderr)
        sys.exit(2)
sys.exit(0)
