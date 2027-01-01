"""Hook on every tool: notices a worker (or the conductor) spinning without progress (#656, #776).

Why: a stuck worker burns tokens quietly and only the conductor notices, late.
What it does, per agent run (state in the temp folder, one small file per run):
  1. the SAME call three times in a row            -> the call is refused, with a hint
  2. the same shell command 5 times in one run     -> one warning (the "three tries" rule)
  3. many steps with no file change or commit      -> one warning (workers that build)
  4. over the time budget for this kind of worker  -> one warning; at twice the budget a second one
  5. a cycle of 2-4 calls three times over, or a file edited back and forth
     -> one warning; if it goes on for another full cycle, refused (#776)
  6. 4 failed commands in a row, or the same error line 3 times  -> one warning (PostToolUse*)
  7. slower than this kind of worker usually is (workers.jsonl)  -> one warning
  8. a new brief for an issue or branch already being worked on  -> a note to the conductor
Warnings are added to what the worker reads next; only rules 1 and 5 refuse a call.
`task_status.py` prints the state of every run.
Tune the numbers in LIMITS; nothing else needs to change.
"""
import hashlib, json, os, re, sys, tempfile, time

# minutes: time budget (tune from `worker_stats.py`); idle: steps with no file change or commit.
LIMITS = {
    "zlomiarz-quick":   {"minutes": 10, "idle": 25},
    "zlomiarz-plan":    {"minutes": 25, "idle": None},  # read-only by design
    "zlomiarz-audit":   {"minutes": 25, "idle": None},  # read-only by design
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
HISTORY = 16        # calls remembered: four rounds of a four-call cycle
SAME_SPOT_WARN = 4  # edits of one spot without a commit
FAIL_ROW = 4        # failed commands in a row
SAME_ERROR = 3      # times the same error line in one run
MIN_RUNS = 5        # fewer logged runs of a kind: "slow" falls back to its budget
# Only lines that start like an error count in the output of a command that succeeded.
ERROR_LINE = r"^\s*(SCRIPT ERROR:|ERROR:|FATAL:|fatal:|error:|[A-Za-z]*(Error|Exception):)"
STATE_DIR = os.environ.get("ZLOMIARZ_WATCHDOG_DIR") or os.path.join(tempfile.gettempdir(), "zlomiarz-watchdog")


def safe(key):
    return re.sub(r"[^\w-]", "_", key)


def state_path(key):
    return os.path.join(STATE_DIR, safe(key) + ".json")


def load(key):
    try:
        with open(state_path(key), encoding="utf-8") as f:
            return json.load(f)
    except Exception:
        return {"start": time.time(), "calls": 0, "last": "", "repeat": 0,
                "idle": 0, "cmds": {}, "warned": [], "denied": 0}


def save(key, st):
    os.makedirs(STATE_DIR, exist_ok=True)
    # Swap in whole: a half-written file read by a parallel call would reset the run.
    tmp = f"{state_path(key)}.{os.getpid()}"
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(st, f)
    os.replace(tmp, state_path(key))


def digest(text):
    return hashlib.sha1(text.encode("utf-8", "replace")).hexdigest()[:16]


def project_root():
    root = os.environ.get("CLAUDE_PROJECT_DIR") or os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "..")
    # The worker log lives in the main checkout, not in a worktree (see report_gate).
    return re.split(r"[\\/]\.claude[\\/]worktrees[\\/]", os.path.abspath(root))[0]


def slow_mark(agent):
    """(typical, slow, from_log) minutes for this kind of worker, or None."""
    try:
        import worker_stats
        rows = worker_stats.read_rows(os.path.join(project_root(), ".claude", "logs", "workers.jsonl"))[-50:]
        mins = [r.get("minutes", 0) for r in rows if r.get("agent") == agent]
        if len(mins) >= MIN_RUNS:
            return (*worker_stats.typical_slow(mins), True)
    except Exception:
        pass
    lim = LIMITS.get(agent)
    return (lim["minutes"], lim["minutes"], False) if lim else None


def find_cycle(hist):
    """(period, rounds) of the cycle of 2-4 different calls the history ends in, or None."""
    for p in (2, 3, 4):
        if len(hist) < p * 3:
            break
        block = [h[0] for h in hist[-p:]]
        if len(set(block)) < 2 or any(h[1] not in REPEAT_TOOLS for h in hist[-p:]):
            continue
        n = p
        while n < len(hist) and hist[-n - 1][0] == hist[-n - 1 + p][0]:
            n += 1
        if n >= p * 3:
            return p, n / p
    return None


def check_edit(tool, inp, st):
    """Follows each edited spot through its texts: ("deny"|"warn", text) on ping-pong, else (None, None)."""
    path = inp.get("file_path") or ""
    if tool == "Edit":
        old, new = digest(path + "\0" + str(inp.get("old_string"))), digest(path + "\0" + str(inp.get("new_string")))
    elif tool == "Write":
        old, new = st["files"].get(path), digest(path + "\0" + str(inp.get("content")))
        st["files"][path] = new
    else:
        return None, None
    if old == new:
        return None, None
    before = st["spots"].pop(old, None) or [old]
    back = new in before
    chain = (before + [new])[-12:]
    st["spots"][new] = chain
    name = os.path.basename(path)
    if back and len(chain) - len(set(chain)) >= 3:
        del st["spots"][new]  # the refused edit never happens
        st["spots"][old] = before
        return "deny", (f"Watchdog: {name} keeps going back and forth between the same texts. Choose one, or stop: "
                        "commit what works and report the numbers you saw.")
    tag = "spot:" + name
    if tag not in st["warned"] and (back or len(chain) > SAME_SPOT_WARN):
        st["warned"].append(tag)
        return "warn", (f"{name} " + ("was edited back to a text it had before (ping-pong)."
                                      if back else f"had the same spot edited {len(chain) - 1} times without a commit.")
                        + " Decide what the right value is and why before editing again.")
    return None, None


def check_result(data, st):
    """PostToolUse / PostToolUseFailure of a shell command: ("warn", text) or (None, None)."""
    failed = data.get("hook_event_name") == "PostToolUseFailure"
    if data.get("is_interrupt"):
        return None, None
    if failed:
        out = str(data.get("error") or "")
    else:
        r = data.get("tool_response")
        out = f"{r.get('stdout') or ''}\n{r.get('stderr') or ''}" if isinstance(r, dict) else str(r or "")
    lines = [l.strip() for l in out.splitlines() if l.strip() and not re.match(r"\s*Exit code \d+\s*$", l)]
    err = next((l for l in lines if re.match(ERROR_LINE, l)), lines[-1] if failed and lines else "")[:200]
    st["fails"] = st.get("fails", 0) + 1 if failed else 0
    seen = 0
    if err:
        errors = st.setdefault("errors", {})
        seen = errors[digest(err)] = errors.get(digest(err), 0) + 1
    elif not failed:
        st.setdefault("flags", {}).pop("failing", None)
    if st["fails"] < FAIL_ROW and seen < SAME_ERROR:
        return None, None
    st.setdefault("flags", {})["failing"] = True
    warned = st.setdefault("warned", [])
    if "failing" in warned:
        return None, None
    warned.append("failing")
    what = (f"{st['fails']} commands in a row failed" if st["fails"] >= FAIL_ROW
            else f"the same error came {seen} times: {err[:120]}")
    return "warn", (f"Watchdog: {what}. Change the approach, or stop: commit and push what works and report "
                    "the numbers you saw.")


def check(data, st, now):
    """Returns ("deny", text), ("warn", text) or (None, None); updates st."""
    tool = data.get("tool_name") or ""
    inp = data.get("tool_input") or {}
    agent = data.get("agent_type") or ""
    sig = digest(tool + json.dumps(inp, sort_keys=True, default=str))
    for k, v in (("hist", []), ("spots", {}), ("files", {}), ("flags", {})):
        st.setdefault(k, v)
    st["calls"] += 1
    st["agent"] = agent
    st["repeat"] = st["repeat"] + 1 if sig == st["last"] else 1
    st["last"] = sig
    cmd = inp.get("command") or "" if tool in ("Bash", "PowerShell") else ""
    committed = bool(cmd and re.search(PROGRESS_CMD, cmd))
    if tool in PROGRESS_TOOLS or committed:
        st["idle"] = 0
        st["changed"] = now
    else:
        st["idle"] += 1
    if committed:
        st["spots"], st["files"], st["hist"] = {}, {}, []
        st["flags"].pop("loop", None)
    label = f"{tool} {os.path.basename(str(inp.get('file_path') or '')) or str(cmd or inp.get('pattern') or '')[:30]}"
    st["hist"] = (st["hist"] + [[sig, tool, label.strip()]])[-HISTORY:]

    if st["repeat"] >= REPEAT_DENY and tool in REPEAT_TOOLS:
        st["denied"] += 1
        return "deny", (f"Watchdog: this exact {tool} call was just made {st['repeat'] - 1} times in a row; "
                        "repeating it will not change the result. Change the approach, or stop: commit and push "
                        "what works and report the numbers you saw (three tries rule).")
    warns = []
    cycle = find_cycle(st["hist"])
    if cycle:
        p, rounds = cycle
        names = " -> ".join(h[2] for h in st["hist"][-p:])
        tag = "loop:" + "".join(sorted(h[0] for h in st["hist"][-p:]))
        st["flags"]["loop"] = True
        if rounds >= 4:
            st["denied"] += 1
            return "deny", (f"Watchdog: these {p} steps are going round in a loop ({names}). Another round will not "
                            "help. Change the approach, or stop: commit and push what works and report the numbers.")
        if tag not in st["warned"]:
            st["warned"].append(tag)
            warns.append(f"loop: the same {p} steps came three times ({names}). Change something, "
                         "another round will be refused.")
    kind, text = check_edit(tool, inp, st)
    if kind:
        st["flags"]["loop"] = True
        if kind == "deny":
            st["denied"] += 1
            return "deny", text
        warns.append(text)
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
    if "slow" not in st:
        st["slow"] = slow_mark(agent) if agent else None
    if st["slow"]:
        typical, slow, from_log = st["slow"]
        mins = (now - st["start"]) / 60
        if mins >= slow and "slow" not in st["warned"]:
            st["warned"].append("slow")
            # The budget warnings already speak for their own minute marks.
            marks = {lim["minutes"], lim["minutes"] * 2} if lim else set()
            if from_log and round(slow) not in marks and not any("budgeted" in w for w in warns):
                warns.append(f"slow: {mins:.0f} min so far; this kind of worker usually takes {typical:.0f} min and "
                             f"nine runs in ten end within {slow:.0f}. Wrap up, or say in the report what takes long.")
    return ("warn", "Watchdog: " + " Also: ".join(warns)) if warns else (None, None)


def main():
    data = json.loads(sys.stdin.buffer.read().decode("utf-8", "replace"))
    event = data.get("hook_event_name") or "PreToolUse"
    tool = data.get("tool_name") or ""
    key = data.get("agent_id") or data.get("session_id")
    note = None
    if tool in ("Agent", "Task"):
        try:
            import registry
            note = registry.hook(data, time.time())
        except Exception:
            pass  # the other checks still run
    kind = text = None
    if key and event == "PreToolUse":
        st = load(key)
        kind, text = check(data, st, time.time())
        save(key, st)
    elif key and tool in ("Bash", "PowerShell"):
        st = load(key)
        kind, text = check_result(data, st)
        save(key, st)
    if kind == "deny":
        print(json.dumps({"hookSpecificOutput": {"hookEventName": event,
              "permissionDecision": "deny", "permissionDecisionReason": text}}))
        return
    text = " ".join(t for t in (text, note) if t)
    if text:
        print(json.dumps({"hookSpecificOutput": {"hookEventName": event, "additionalContext": text}}))


if __name__ == "__main__":
    try:
        main()
    except Exception:
        pass  # a broken watchdog must never block work
