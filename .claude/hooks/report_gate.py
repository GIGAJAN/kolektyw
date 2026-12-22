"""SubagentStop hook: a quality gate on what a worker hands back (#656).

Why: "done" reports with work that was never pushed, never tested, or left on one
computer cost a second run. The gate checks the cheap, certain things before the
conductor reads the report:
  - the report has the agreed shape (PR / Tested / NOT tested), or is an honest early
    stop (`needs: ...`, a question);
  - in the worker's own worktree: nothing left uncommitted, the branch is not `main`,
    and every commit is pushed.
If something is missing the worker is sent back ONCE with the list; a second stop
always passes, with the problems written to the log for the conductor.
Every finished run adds one line to `.claude/logs/workers.jsonl` (minutes, steps,
refusals, gate result): `worker_stats.py` turns that into real durations for ETAs.
"""
import json, os, re, subprocess, sys, time

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import watchdog  # shares the per-run state file

BUILDERS = {"zlomiarz-dev", "zlomiarz-stealth", "zlomiarz-art"}
EARLY_STOP = r"\bneeds\s*:|\bquestions?\s*:\s*(?!none)\S|\bblocked\b|no godot"
MAX_LINES = {"zlomiarz-quick": 10, "zlomiarz-dev": 20, "zlomiarz-stealth": 20, "zlomiarz-art": 24}


def git(cwd, *args):
    r = subprocess.run(["git", "-C", cwd, *args], capture_output=True, text=True, timeout=8)
    return r.returncode, r.stdout.strip()


def report_problems(agent, text):
    if agent not in BUILDERS or not text.strip():
        return []
    out = []
    if not re.search(EARLY_STOP, text, re.I):
        for label, pat in (("PR:", r"^\s*PR\s*:"), ("Tested:", r"^\s*Tested\s*:"),
                           ("NOT tested / marginal:", r"^\s*NOT tested")):
            if not re.search(pat, text, re.M | re.I):
                out.append(f"the report has no `{label}` line")
        if re.search(r"^\s*Tested\s*:\s*(none|nothing|-|n/?a)?\s*$", text, re.M | re.I):
            out.append("`Tested:` is empty: run the test named in the brief, or say exactly why it could not run")
    lines = [l for l in text.splitlines() if l.strip()]
    if len(lines) > MAX_LINES.get(agent, 99):
        out.append(f"the report is {len(lines)} lines; the agreed shape is at most 12")
    return out


def git_problems(cwd):
    # Only a worker's own worktree: the main checkout belongs to a person and may be dirty on purpose.
    if not cwd or "/.claude/worktrees/" not in cwd.replace("\\", "/"):
        return []
    out = []
    code, branch = git(cwd, "branch", "--show-current")
    if code != 0:
        return []
    # Godot rewrites *.import on every open; those are noise, not work.
    _, dirty = git(cwd, "status", "--porcelain", "--untracked-files=no")
    changed = [l[3:] for l in dirty.splitlines() if l[3:] and not l.rstrip('"').endswith(".import")]
    if changed:
        out.append(f"{len(changed)} changed file(s) not committed (e.g. {changed[0]}): commit them on the issue's branch or revert them")
    _, ahead_main = git(cwd, "rev-list", "--count", "origin/main..HEAD")
    if branch == "main" and ahead_main not in ("", "0"):
        out.append("commits sit on `main`: move them to a branch named after the issue")
    elif branch and branch != "main":
        code, unpushed = git(cwd, "rev-list", "--count", "@{u}..HEAD")
        if code != 0:
            if ahead_main not in ("", "0"):
                out.append(f"branch `{branch}` was never pushed: `git push -u origin {branch}`")
        elif unpushed != "0":
            out.append(f"{unpushed} commit(s) on `{branch}` not pushed")
    return out


def log_run(data, st, problems, sent_back):
    root = os.environ.get("CLAUDE_PROJECT_DIR") or data.get("cwd") or "."
    # A worktree's log would vanish with the worktree: write to the main checkout.
    root = re.split(r"[\\/]\.claude[\\/]worktrees[\\/]", root)[0]
    folder = os.path.join(root, ".claude", "logs")
    os.makedirs(folder, exist_ok=True)
    with open(os.path.join(folder, "workers.jsonl"), "a", encoding="utf-8") as f:
        f.write(json.dumps({
            "when": time.strftime("%Y-%m-%d %H:%M"), "agent": data.get("agent_type"),
            "minutes": round((time.time() - st.get("start", time.time())) / 60, 1),
            "steps": st.get("calls", 0), "refused": st.get("denied", 0),
            "warned": st.get("warned", []), "sent_back": sent_back, "problems": problems,
        }) + "\n")


def main():
    data = json.load(sys.stdin)
    agent = data.get("agent_type") or ""
    key = data.get("agent_id") or ""
    st = watchdog.load(key) if key else {}
    text = data.get("last_assistant_message") or ""
    problems = report_problems(agent, text)
    if agent in BUILDERS:
        try:
            problems += git_problems(data.get("cwd") or "")
        except Exception:
            pass
    again = bool(data.get("stop_hook_active")) or bool(st.get("gate_sent_back"))
    if problems and not again:
        st["gate_sent_back"] = True
        st["gate_problems"] = problems
        if key:
            watchdog.save(key, st)
        print(json.dumps({"decision": "block", "reason":
              "Quality gate, before you hand back (you are asked once): " + "; ".join(problems)
              + ". Fix what you can in a few steps, then report in the agreed shape. "
                "What you cannot fix goes under `NOT tested / marginal:` with the reason."}))
        return
    log_run(data, st, problems, bool(st.get("gate_sent_back")))
    try:
        import registry
        registry.finish(key, agent, st, time.time())
    except Exception:
        pass
    if key:
        try:
            os.remove(watchdog.state_path(key))
        except OSError:
            pass


if __name__ == "__main__":
    try:
        main()
    except Exception:
        pass  # never trap a worker because of this hook
