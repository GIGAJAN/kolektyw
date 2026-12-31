"""Which briefs are in work, so two workers don't build the same thing (#776).

watchdog.py calls `hook` on every Agent call, report_gate.py calls `finish`; task_status.py reads it.
Kept in the watchdog's temp folder: local to one computer, never in git, created on first use.
"""
import json, os, re, time

import watchdog

KEEP = 3 * 3600      # briefs remembered
RECENT = 30 * 60     # "only just finished"


def path():
    return os.path.join(watchdog.STATE_DIR, "briefs.registry")


def load(now):
    try:
        with open(path(), encoding="utf-8") as f:
            return [e for e in json.load(f) if now - e["start"] < KEEP]
    except Exception:
        return []


def save(entries):
    os.makedirs(watchdog.STATE_DIR, exist_ok=True)
    tmp = f"{path()}.{os.getpid()}"
    with open(tmp, "w", encoding="utf-8") as f:
        json.dump(entries, f)
    os.replace(tmp, path())


def names(description, prompt):
    """(issues, branches) of the brief's own task. The body cites neighbouring tasks as background (#873),
    so only the description, the first line and a "Branch:" line count; an "Issue:" line is the fallback."""
    first = (prompt.strip().splitlines() or [""])[0]
    issues = set(re.findall(r"#(\d+)", f"{description}\n{first}"))
    if not issues:
        issues = set(re.findall(r"^[ \t]*issue[ \t]*:[ \t]*#?(\d+)", prompt, re.I | re.M)[:1])
    # The first word after "Branch:" only; it needs a - or / so prose ("Branch: your own") is not a name.
    found = re.findall(r"^[ \t]*branch:[ \t]*`?([\w./-]+)", prompt, re.I | re.M)
    branches = {b.rstrip(".") for b in found if "-" in b or "/" in b}
    issues |= {m.group(1) for m in (re.match(r"(\d{1,5})-", b) for b in branches) if m}
    return sorted(issues, key=int), sorted(branches)


def duplicate_note(entries, issues, branches, now):
    def same(e):
        hit = [f"#{i}" for i in issues if i in e["issues"]] or [b for b in branches if b in e["branches"]]
        return hit[0] if hit else None

    matches = [(e, same(e)) for e in reversed(entries) if same(e)]
    for e, what in matches:
        if not e.get("end"):
            return (f"Watchdog: duplicate? {what} is already running since "
                    f"{time.strftime('%H:%M', time.localtime(e['start']))} as {e['agent']}. Fine if this is a follow-up "
                    "on purpose; otherwise stop one of the two.")
    for e, what in matches:
        if not e.get("refused") and now - e["end"] < RECENT:
            return (f"Watchdog: note, {what} was finished {(now - e['end']) / 60:.0f} min ago by {e['agent']}. "
                    "Check its branch first so the work is not done twice.")
    return None


def close(e, st, now):
    e["end"] = now
    if st:
        e["steps"] = st.get("calls", 0)


def hook(data, now):
    """Agent tool events; returns a note for the conductor, or None."""
    event = data.get("hook_event_name") or "PreToolUse"
    inp = data.get("tool_input") or {}
    use = data.get("tool_use_id")
    entries = load(now)
    note = None
    if event == "PreToolUse":
        issues, branches = names(str(inp.get("description") or ""), str(inp.get("prompt") or ""))
        # An audit names the same issue and branch as the work it checks, on purpose: never a duplicate.
        audit = inp.get("subagent_type") == "zlomiarz-audit"
        note = None if audit else duplicate_note([e for e in entries if e["agent"] != "zlomiarz-audit"], issues, branches, now)
        entries.append({"use": use, "id": None, "agent": inp.get("subagent_type") or "general-purpose",
                        "issues": issues, "branches": branches, "start": now, "end": None, "dup": bool(note)})
    else:
        r = data.get("tool_response")
        r = r if isinstance(r, dict) else {}
        for e in entries:
            if e["use"] == use:
                e["id"] = r.get("agentId") or e["id"]
                # A background launch returns at once; anything else means the worker is done.
                if event == "PostToolUseFailure" or r.get("status") != "async_launched":
                    close(e, None, e.get("end") or now)
                # Failed within a minute: refused at the door, so there is no earlier work to warn about.
                if event == "PostToolUseFailure" and now - e["start"] < 60:
                    e["refused"] = True
    save(entries)
    return note


def finish(agent_id, agent, st, now):
    entries = load(now)
    open_ = [e for e in entries if not e.get("end")]
    mine = [e for e in open_ if agent_id and e["id"] == agent_id]
    # A foreground worker has no id yet: take the oldest open brief of its kind.
    mine = mine or [e for e in open_ if not e["id"] and e["agent"] == agent]
    if mine:
        mine[0]["id"] = agent_id or mine[0]["id"]
        close(mine[0], st, now)
        save(entries)
