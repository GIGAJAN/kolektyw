"""Self-test for watchdog.py and report_gate.py (#656). Run: python .claude/hooks/test_hooks.py
Prints HOOKS OK. Feeds the hooks the same JSON the harness sends and checks the answers.
"""
import json, os, subprocess, sys, tempfile, time, uuid

HERE = os.path.dirname(os.path.abspath(__file__))
sys.path.insert(0, HERE)
import report_gate, watchdog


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

print("HOOKS OK")
