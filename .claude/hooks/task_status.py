"""One line per known run: who, which issue, how long, and whether it looks stuck (#776).

Run: python .claude/hooks/task_status.py
"""
import glob, json, os, time

import registry, watchdog


def states(now):
    out = {}
    for p in glob.glob(os.path.join(watchdog.STATE_DIR, "*.json")):
        try:
            if now - os.path.getmtime(p) > registry.KEEP:
                continue
            with open(p, encoding="utf-8") as f:
                out[os.path.basename(p)[:-5]] = json.load(f)
        except Exception:
            pass
    return out


def label(st, entry, mins, agent):
    if entry and entry.get("end"):
        return "refused" if entry.get("refused") else "finished"
    flags = (st or {}).get("flags") or {}
    for name in ("loop", "failing"):
        if flags.get(name):
            return name
    if entry and entry.get("dup"):
        return "duplicate"
    mark = (st or {}).get("slow") or (watchdog.slow_mark(agent) if agent else None)
    return "slow" if mark and mins >= mark[1] else "ok"


def row(who, st, entry, now):
    st = st or {}
    agent = (entry or {}).get("agent") or st.get("agent") or ""
    start = (entry or {}).get("start") or st.get("start", now)
    mins = (((entry or {}).get("end") or now) - start) / 60
    issue = ",".join("#" + i for i in (entry or {}).get("issues", [])) or "-"
    steps = st.get("calls", (entry or {}).get("steps", "-"))
    changed = st.get("changed")
    since = f"{(now - changed) / 60:.0f} m" if changed else "-"
    return (f"{agent or who:18} {issue:10} {mins:5.0f} m  {steps!s:>5}  {since:>11}  "
            f"{label(st, entry, mins, agent)}")


def main():
    now = time.time()
    sts = states(now)
    rows = []
    for e in registry.load(now):
        st = sts.pop(watchdog.safe(e["id"]), None) if e["id"] else None
        rows.append(row(e["agent"], st, e, now))
    for key, st in sorted(sts.items(), key=lambda kv: kv[1].get("start", now)):
        rows.append(row("worker" if st.get("agent") else "conductor", st, None, now))
    if not rows:
        print("No runs in the last 3 hours.")
        return
    print(f"{'worker':18} {'issue':10} {'running':>7}  {'steps':>5}  {'last change':>11}  state")
    print("\n".join(rows))


if __name__ == "__main__":
    main()
