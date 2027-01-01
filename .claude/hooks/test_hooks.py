"""Self-test for watchdog.py and report_gate.py (#656). Run: python .claude/hooks/test_hooks.py
Prints HOOKS OK. Feeds the hooks the same JSON the harness sends and checks the answers.
"""
import json, os, subprocess, sys, tempfile, time, uuid

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
os.environ["ZLOMIARZ_WATCHDOG_DIR"] = tempfile.mkdtemp()  # never touch real runs' state
os.environ["CLAUDE_PROJECT_DIR"] = tempfile.mkdtemp()     # nor the real worker log
import registry, report_gate, watchdog


def run(script, data, env=None):
    r = subprocess.run([sys.executable, os.path.join(HERE, script)], input=json.dumps(data),
                       capture_output=True, text=True, env={**os.environ, **(env or {})})
    assert r.returncode == 0, r.stderr
    return json.loads(r.stdout) if r.stdout.strip() else None


def call(key, tool, inp, agent="zlomiarz-dev"):
    return run("watchdog.py", {"agent_id": key, "agent_type": agent, "tool_name": tool, "tool_input": inp})


# 1. identical call three times in a row is refused; a different call in between resets it
k = "test-" + uuid.uuid4().hex
assert call(k, "Bash", {"command": "ls"}) is None
assert call(k, "Bash", {"command": "ls"}) is None
out = call(k, "Bash", {"command": "ls"})
assert out["hookSpecificOutput"]["permissionDecision"] == "deny", out
assert call(k, "Read", {"file_path": "a"}) is None
assert call(k, "Bash", {"command": "ls"}) is None

assert all(call(k, "mcp__Claude_Browser__computer", {"action": "screenshot"}) is None for _ in range(4))

# 2. same command 5 times with edits between: one warning, no refusal
k = "test-" + uuid.uuid4().hex
outs = []
for i in range(5):
    outs.append(call(k, "Bash", {"command": "godot -s res://test/smoke.gd"}))
    call(k, "Edit", {"file_path": "a.gd", "old_string": str(i), "new_string": "x"})
assert outs[:4] == [None] * 4 and "same command 5 times" in outs[4]["hookSpecificOutput"]["additionalContext"], outs

# 3. many steps without a change: one warning for builders, none for the planner
for agent, expect in (("zlomiarz-dev", True), ("zlomiarz-plan", False)):
    st = watchdog.load("fresh-" + uuid.uuid4().hex)
    got = [watchdog.check({"agent_type": agent, "tool_name": "Read", "tool_input": {"file_path": str(i)}}, st, time.time())
           for i in range(45)]
    assert ([g for g in got if g[0] == "warn"] != []) == expect, agent
    assert len([g for g in got if g[0] == "warn"]) <= 1

# 4. time budget: a warning at the budget, a second at twice the budget, then silence
st = watchdog.load("fresh-" + uuid.uuid4().hex)
t0 = st["start"]
step = lambda m, i: watchdog.check({"agent_type": "zlomiarz-quick", "tool_name": "Edit", "tool_input": {"n": i}}, st, t0 + m * 60)
assert step(5, 1)[0] is None
assert "Wrap up" in step(11, 2)[1]
assert step(12, 3)[0] is None
assert "Stop now" in step(21, 4)[1]
assert step(30, 5)[0] is None

# 5. the conductor (no agent type) only gets the repeat rule
st = watchdog.load("fresh-" + uuid.uuid4().hex)
assert all(watchdog.check({"tool_name": "Read", "tool_input": {"f": i}}, st, time.time() + 9e4)[0] is None for i in range(80))

# 6. report shape
good = "PR: https://x (656-a)\nPlayer sees: a\nFiles: a; shared: none\nTested: smoke -> SMOKE OK\nNOT tested / marginal: sound\nQuestions: none"
assert report_gate.report_problems("zlomiarz-dev", good) == []
assert report_gate.report_problems("zlomiarz-dev", "needs: high, collision maths") == []
assert len(report_gate.report_problems("zlomiarz-dev", "All done, it works great!")) == 3
assert report_gate.report_problems("zlomiarz-plan", "a draft") == []
assert any("empty" in p for p in report_gate.report_problems("zlomiarz-dev", good.replace("smoke -> SMOKE OK", "")))

# 7. the gate sends back once, then lets go and writes the log line
with tempfile.TemporaryDirectory() as tmp:
    k = "test-" + uuid.uuid4().hex
    call(k, "Edit", {"file_path": "a"})
    stop = {"agent_id": k, "agent_type": "zlomiarz-dev", "cwd": tmp, "last_assistant_message": "Done!"}
    env = {"CLAUDE_PROJECT_DIR": tmp}
    assert run("report_gate.py", stop, env)["decision"] == "block"
    assert run("report_gate.py", stop, env) is None
    row = json.loads(open(os.path.join(tmp, ".claude", "logs", "workers.jsonl")).read())
    assert row["sent_back"] and row["steps"] == 1 and len(row["problems"]) == 3, row
    assert not os.path.exists(watchdog.state_path(k))

    # 8. git checks in a worker worktree: uncommitted work and an unpushed branch are named
    wt = os.path.join(tmp, ".claude", "worktrees", "w")
    os.makedirs(wt)
    g = lambda *a: subprocess.run(["git", "-C", wt, "-c", "user.name=t", "-c", "user.email=t@t", *a], capture_output=True, check=True)
    g("init", "-q", "-b", "main"); open(os.path.join(wt, "a.txt"), "w").write("1"); g("add", "."); g("commit", "-qm", "a")
    g("update-ref", "refs/remotes/origin/main", "HEAD"); g("checkout", "-qb", "1-x")
    assert report_gate.git_problems(wt) == []
    open(os.path.join(wt, "a.txt"), "w").write("2")
    assert "not committed" in report_gate.git_problems(wt)[0]
    g("commit", "-qam", "b")
    assert "never pushed" in report_gate.git_problems(wt)[0]
    assert report_gate.git_problems(tmp) == []  # not a worktree: left alone

# quiet_godot.py (#733): a plain windowed Godot start is refused, headless / quiet.py / other commands pass
def quiet(cmd):
    r = subprocess.run([sys.executable, os.path.join(HERE, "quiet_godot.py")], input=json.dumps({"tool_input": {"command": cmd}}),
                       capture_output=True, text=True, env={**os.environ, "QUIET_GODOT_FORCE_NT": "1"})
    return r.returncode

G = "/c/Godot/Godot_v4.8-stable_win64.exe"
assert quiet(G + " --path godot -s res://tools/shot.gd -- cellar out.png") == 2
assert quiet(G + " --headless --path godot --import && " + G + " --path godot -s res://tools/menu_shot.gd -- title t.png") == 2
assert quiet(G + " --headless --path godot -s res://test/smoke.gd 2>&1 | tail -3") == 0
assert quiet("python godot/tools/quiet.py -s res://tools/shot.gd -- cellar out.png") == 0
assert quiet("QUIET_SHOW=1 " + G + " --path godot -s res://tools/shot.gd -- cellar out.png") == 0
assert quiet("ls /c/Godot/ && grep -rn Godot_v4.8-stable_win64.exe docs") == 0

# 9. loops of two and of three calls: warned on the third round, refused on the fourth
def steps(st, calls, agent="zlomiarz-dev", at=0.0):
    return [watchdog.check({"agent_type": agent, "tool_name": t, "tool_input": i}, st, st["start"] + at * 60)
            for t, i in calls]

def fresh():
    return watchdog.load("fresh-" + uuid.uuid4().hex)

A, B, C = ("Bash", {"command": "a"}), ("Read", {"file_path": "b"}), ("Grep", {"pattern": "c"})
for block in ([A, B], [A, B, C]):
    got = steps(fresh(), block * 4)
    n = len(block)
    assert [g[0] for g in got[:n * 3 - 1]] == [None] * (n * 3 - 1), got
    assert got[n * 3 - 1][0] == "warn" and "loop" in got[n * 3 - 1][1], got
    assert got[n * 4 - 1][0] == "deny", got
    assert len([g for g in got if g[0] == "warn" and "loop:" in g[1]]) == 1, got

# 10. ping-pong edit: warned when the text comes back, refused if it goes on; one spot 4 times warns once
def edit(old, new):
    return ("Edit", {"file_path": "p.gd", "old_string": old, "new_string": new})

got = []
st = fresh()
for i, e in enumerate([edit("1", "2"), edit("2", "1"), edit("1", "2"), edit("2", "1")]):
    got += steps(st, [e, ("Grep", {"pattern": str(i)})])
assert [g[0] for g in got[::2]] == [None, "warn", None, "deny"] and "ping-pong" in got[2][1], got
got = steps(fresh(), [edit(str(i), str(i + 1)) for i in range(6)])
assert [g[0] for g in got] == [None, None, None, "warn", None, None], got

# 11. no false alarm: edit-test rounds that change the file each time; a commit clears the slate
got = steps(fresh(), [c for i in range(4) for c in (edit(f"line{i}", f"new{i}"), A)])
assert all(g[0] is None for g in got), got
got = steps(fresh(), [edit("1", "2"), ("Bash", {"command": "git commit -m x"}), edit("2", "1")])
assert all(g[0] is None for g in got), got

# 12. failures: 4 in a row, the same error 3 times, and a success resets the count
def post(st, error=None, stdout=""):
    d = {"tool_name": "Bash", "tool_input": {"command": "x"}}
    d.update({"hook_event_name": "PostToolUseFailure", "error": error} if error
             else {"hook_event_name": "PostToolUse", "tool_response": {"stdout": stdout, "stderr": ""}})
    return watchdog.check_result(d, st)[0]

st = fresh()
assert [post(st, f"Exit code 1\nboom {i}") for i in range(6)] == [None] * 3 + ["warn", None, None]
st = fresh()
assert [post(st, "Exit code 1\nboom 1"), post(st, "Exit code 1\nboom 2"), post(st, "Exit code 1\nboom 3"),
        post(st), post(st, "Exit code 1\nboom 4")] == [None] * 5 and st["fails"] == 1
st = fresh()
assert [post(st, stdout="SCRIPT ERROR: bad thing\nok") for _ in range(3)] == [None, None, "warn"]
assert watchdog.check_result({"hook_event_name": "PostToolUse"}, fresh()) == (None, None)  # no response field
k = "test-" + uuid.uuid4().hex
outs = [run("watchdog.py", {"agent_id": k, "hook_event_name": "PostToolUseFailure", "tool_name": "Bash",
                            "tool_input": {}, "error": "Exit code 2\nnope", "is_interrupt": False}) for _ in range(3)]
assert outs[:2] == [None, None] and outs[2]["hookSpecificOutput"]["hookEventName"] == "PostToolUseFailure", outs

# 13. slow: the fallback with an empty log, then a log of past runs (slow mark 14 min, budget 30)
def edits_at(st, minutes):
    return [steps(st, [edit(f"a{m}", f"b{m}")], at=m)[0] for m in minutes]

got = edits_at(fresh(), [29, 31, 32])  # one warning only: the budget one, not a second "slow"
assert [g[0] for g in got] == [None, "warn", None] and "budgeted" in got[1][1] and "slow:" not in got[1][1], got
logs = os.path.join(os.environ["CLAUDE_PROJECT_DIR"], ".claude", "logs")
os.makedirs(logs)
with open(os.path.join(logs, "workers.jsonl"), "w") as f:
    f.writelines(json.dumps({"agent": "zlomiarz-dev", "minutes": m}) + "\n" for m in (5, 6, 7, 8, 14))
got = edits_at(fresh(), [13, 15, 16, 31])
assert [g[0] for g in got] == [None, "warn", None, "warn"] and "slow:" in got[1][1] and "usually takes 7" in got[1][1], got

# 14. duplicates: same issue running, finished a moment ago, different issues
def brief(use, issue, event="PreToolUse", response=None, agent="zlomiarz-dev"):
    out = run("watchdog.py", {"session_id": "boss", "hook_event_name": event, "tool_name": "Agent", "tool_use_id": use,
                              "tool_response": response,
                              "tool_input": {"subagent_type": agent, "description": f"Build #{issue}",
                                             "prompt": f"Task #{issue}.\nRules as in #656.\nBranch: `{issue}-thing`"}})
    return out["hookSpecificOutput"].get("additionalContext", "") if out else ""

assert brief("u1", 900) == ""
brief("u1", 900, "PostToolUse", {"status": "async_launched", "agentId": "w1"})
assert brief("u2", 901) == ""
assert "already running since" in brief("u3", 900, agent="zlomiarz-art")
registry.finish("w1", "zlomiarz-dev", {"calls": 7}, time.time())
brief("u3", 900, "PostToolUse", {"status": "completed", "agentId": "w3"})
assert "finished 0 min ago" in brief("u5", 900)

# 14b. only the brief's own task counts (#873): the four false alarms, shortened
def fresh_registry():
    if os.path.exists(registry.path()):
        os.remove(registry.path())

def send(use, prompt, description="", event="PreToolUse"):
    out = run("watchdog.py", {"session_id": "boss", "hook_event_name": event, "tool_name": "Agent", "tool_use_id": use,
                              "tool_input": {"subagent_type": "zlomiarz-dev", "description": description, "prompt": prompt}})
    return out["hookSpecificOutput"].get("additionalContext", "") if out else ""

for neighbour, sentence in ((827, "Another worker is adding the sample scene `827-plots-sample`."),
                            (676, "The next stage is #676 and needs these functions."),
                            (786, "Note: issue #786 is being built in parallel."),
                            (775, "PR #775 is the donor; closes #775 is not yours, see origin/775-old.")):
    fresh_registry()
    send("n", f"Build #{neighbour}.\nBranch: `{neighbour}-plots-sample`")
    got = send("m", f"Stage one #900.\n{sentence}\nBranch: `900-mine`, from the latest `origin/main`.")
    assert got == "", (neighbour, got)
assert registry.names("", "Do #900.\nBranch: `900-mine`, from the latest `origin/main`.") == (["900"], ["900-mine"])
assert registry.names("", "Fix it.\nSee #5.\nIssue: #901\nIssue: #902") == (["901"], [])
assert registry.names("", "Fix it, see the notes.\nBackground: #5.") == ([], [])

# An audit of work just finished or still running is never called a duplicate, and gets medium effort and a budget.
fresh_registry()
send("w", "Build #920.\nBranch: `920-x`")
assert registry.hook({"hook_event_name": "PreToolUse", "tool_use_id": "aud", "tool_input": {
    "subagent_type": "zlomiarz-audit", "description": "Audit PR #921 (#920)", "prompt": "Audit #920.\nBranch: 920-x"}}, time.time()) is None
got = run("pick_effort.py", {"tool_input": {"subagent_type": "zlomiarz-audit", "description": "Audit PR #1", "prompt": "typo"}})
assert got["hookSpecificOutput"]["updatedInput"]["effort"] == "medium", got
assert watchdog.LIMITS["zlomiarz-audit"] == {"minutes": 25, "idle": None}

for first, again in (({"description": "Build #910"}, {"description": "Redo #910"}),
                     ({"prompt": "Task #910."}, {"prompt": "Follow-up #910."}),
                     ({"prompt": "Task.\nBranch: `910-x`"}, {"prompt": "More.\nbranch: 910-x, from main"})):
    fresh_registry()
    send("a", first.get("prompt", "go"), first.get("description", ""))
    assert "already running" in send("b", again.get("prompt", "go"), again.get("description", "")), again
fresh_registry()
send("a", "Task #911.")
registry.finish(None, "zlomiarz-dev", {}, time.time())
assert "finished 0 min ago" in send("b", "Task #911.")

# a refused or errored Agent call leaves nothing running, and the retry is not warned about
fresh_registry()
send("a", "Task #912.")
send("a", "Task #912.", event="PostToolUseFailure")
assert all(e["end"] for e in registry.load(time.time()))
assert "refused" in subprocess.run([sys.executable, os.path.join(HERE, "task_status.py")], capture_output=True, text=True).stdout
assert send("b", "Task #912.") == ""
fresh_registry()
brief("u1", 900)
brief("u2", 901)
brief("u3", 900)
registry.finish(None, "zlomiarz-dev", {"calls": 7}, time.time())
send("n", "Look around.")
assert registry.load(time.time())[-1]["issues"] == []

# 15. the status command lists them; a broken registry is read as empty
def status():
    return subprocess.run([sys.executable, os.path.join(HERE, "task_status.py")],
                          capture_output=True, text=True, check=True).stdout

out = status()
assert "finished" in out and "duplicate" in out and "#901" in out, out
open(registry.path(), "w").write("{broken")
assert registry.load(time.time()) == [] and "worker" in status()

print("HOOKS OK")
