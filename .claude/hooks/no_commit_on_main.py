"""PreToolUse hook on Bash: refuses `git commit` while the checkout is on `main`.

Why: CLAUDE.md says never commit to main directly; this enforces it for every
session and worker, so a forgotten `git checkout -b` can't land work on main.
Exit code 2 blocks the call and shows the message to Claude, which then makes a
branch named after the issue (e.g. `12-stove-burning`) and commits there.
"""
import json, re, subprocess, sys

try:
    data = json.load(sys.stdin)
except Exception:
    sys.exit(0)
cmd = (data.get("tool_input") or {}).get("command") or ""
# `git commit` as a command (start of line, or after `&&`, `;`, `|`), also with `-C dir`;
# not the words inside a quoted string such as `grep "git commit"`.
if not re.search(r"(?:^|[;&|(])\s*git(\s+-C\s+\S+)?\s+commit\b", cmd, re.M):
    sys.exit(0)
# `-C dir` or a leading `cd dir &&` would commit elsewhere; check that folder's branch.
m = re.search(r"\bgit\s+-C\s+(\"[^\"]+\"|'[^']+'|\S+)", cmd) or re.match(r"\s*cd\s+(\"[^\"]+\"|'[^']+'|\S+)\s*&&", cmd)
where = m.group(1).strip("\"'") if m else (data.get("cwd") or ".")
try:
    branch = subprocess.run(["git", "-C", where, "branch", "--show-current"],
                            capture_output=True, text=True, timeout=4).stdout.strip()
except Exception:
    sys.exit(0)  # no git here: nothing to guard
# A command that switches branch first (`git checkout -b x && git commit`) is fine.
if branch == "main" and not re.search(r"\bgit\s+(checkout|switch)\s+(-b|-c|--create)\b", cmd):
    print("Blocked: you are on `main`. CLAUDE.md: never commit to main. "
          "Make a branch named after the issue first: `git checkout -b <issue>-<short-name>`, then commit there.",
          file=sys.stderr)
    sys.exit(2)
sys.exit(0)
