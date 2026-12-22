"""PreToolUse hook on every tool: notices a worker (or the conductor) spinning without progress (#656).

Why: a stuck worker burns tokens quietly and only the conductor notices, late.
What it does, per agent run (state in the temp folder, one small file per run):
  1. the SAME call three times in a row            -> the call is refused, with a hint
  2. the same shell command 5 times in one run     -> one warning (the "three tries" rule)
  3. many steps with no file change or commit      -> one warning (workers that build)
  4. over the time budget for this kind of worker  -> one warning; at twice the budget a second one
Warnings are added to what the worker reads next; only rule 1 refuses a call.
Tune the numbers in LIMITS; nothing else needs to change.
"""
import hashlib, json, os, re, sys, tempfile, time

# minutes: time budget (tune from `worker_stats.py`); idle: steps with no file change or commit.
LIMITS = {
    "zlomiarz-quick":   {"minutes": 10, "idle": 25},
    "zlomiarz-plan":    {"minutes": 25, "idle": None},  # read-only by design
    "zlomiarz-dev":     {"minutes": 30, "idle": 40},
    "zlomiarz-stealth": {"minutes": 40, "idle": 40},
    "zlomiarz-art":     {"minutes": 60, "idle": 50},
}
REPEAT_DENY = 3     # identical calls in a row
# Only these count for the repeat rule: a browser screenshot or a wait is repeated on purpose.
REPEAT_TOOLS = {"Bash", "PowerShell", "Read", "Grep", "Glob", "Edit", "Write"}
SAME_CMD_WARN = 5   # identical shell command in one run, with other steps between
PROGRESS_TOOLS = {"Edit", "Write", "NotebookEdit"}
PROGRESS_CMD = r"\bgit\s+(\S+\s+)*?(commit|push)\b|\bgh\s+pr\s+create\b"
STATE_DIR = os.path.join(tempfile.gettempdir(), "zlomiarz-watchdog")


def state_path(key):
    return os.path.join(STATE_DIR, re.sub(r"[^\w-]", "_", key) + ".json")


def load(key):
    try:
        with open(state_path(key), encoding="utf-8") as f:
            return json.load(f)
    except Exception:
        return {"start": time.time(), "calls": 0, "last": "", "repeat": 0,
                "idle": 0, "cmds": {}, "warned": [], "denied": 0}


def save(key, st):
    os.makedirs(STATE_DIR, exist_ok=True)
    with open(state_path(key), "w", encoding="utf-8") as f:
        json.dump(st, f)


def check(data, st, now):
    """Returns ("deny", text), ("warn", text) or (None, None); updates st."""
    tool = data.get("tool_name") or ""
    inp = data.get("tool_input") or {}
    agent = data.get("agent_type") or ""
    sig = hashlib.sha1((tool + json.dumps(inp, sort_keys=True, default=str)).encode()).hexdigest()[:16]
    st["calls"] += 1
    st["repeat"] = st["repeat"] + 1 if sig == st["last"] else 1
    st["last"] = sig
    cmd = inp.get("command") or "" if tool in ("Bash", "PowerShell") else ""
    if tool in PROGRESS_TOOLS or (cmd and re.search(PROGRESS_CMD, cmd)):
        st["idle"] = 0
    else:
        st["idle"] += 1

    if st["repeat"] >= REPEAT_DENY and tool in REPEAT_TOOLS:
        st["denied"] += 1
        return "deny", (f"Watchdog: this exact {tool} call was just made {st['repeat'] - 1} times in a row; "
                        "repeating it will not change the result. Change the approach, or stop: commit and push "
                        "what works and report the numbers you saw (three tries rule).")
    warns = []
    if cmd:
        n = st["cmds"][sig] = st["cmds"].get(sig, 0) + 1
        if n == SAME_CMD_WARN:
            warns.append(f"you ran the same command {n} times in this run. If it keeps failing, stop: commit and "
                         "push what works, report the numbers (three tries rule). The conductor decides the next step.")
    lim = LIMITS.get(agent)
    if lim:
        if lim["idle"] and st["idle"] >= lim["idle"] and "idle" not in st["warned"]:
            st["warned"].append("idle")
            warns.append(f"{st['idle']} steps with no file change or commit. Trust the brief's pointers; if they are "
                         "wrong or a decision is missing, stop and report the question instead of surveying the repo.")
        mins = (now - st["start"]) / 60
        for mult, tag in ((2, "time2"), (1, "time1")):
            if mins >= lim["minutes"] * mult and tag not in st["warned"]:
                st["warned"] += ["time1", tag]
                warns.append(f"{mins:.0f} min on a task budgeted at {lim['minutes']} min. "
                             + ("Stop now: " if mult == 2 else "Wrap up: ")
                             + "commit, push, and report what is done and what is left, with numbers.")
                break
    return ("warn", "Watchdog: " + " Also: ".join(warns)) if warns else (None, None)


def main():
    data = json.load(sys.stdin)
    key = data.get("agent_id") or data.get("session_id")
    if not key:
        return
    st = load(key)
    kind, text = check(data, st, time.time())
    save(key, st)
    if kind == "deny":
        print(json.dumps({"hookSpecificOutput": {"hookEventName": "PreToolUse",
              "permissionDecision": "deny", "permissionDecisionReason": text}}))
    elif kind == "warn":
        print(json.dumps({"hookSpecificOutput": {"hookEventName": "PreToolUse", "additionalContext": text}}))


if __name__ == "__main__":
    try:
        main()
    except Exception:
        pass  # a broken watchdog must never block work
