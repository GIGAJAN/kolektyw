"""PreToolUse hook on the Agent tool: picks low/medium/high effort per task.

Why: workers should spend only the effort a task needs, without the conductor
having to remember. Order: an explicit `effort` in the call wins, then an
`Effort: x` or `needs: x` line in the brief, then keyword rules below.
Tune the word lists here; nothing else needs to change.
"""
import json, re, sys

HIGH = r"collision|collider|stairs|jump|rotation|quaternion|raycast|line of sight|pathing|guard ai|\bai\b|stealth|detection|multiplayer|\bnet\b|sync|failed (once|twice)|again after|regression"
MEDIUM = r"shader|texture|wear|atlas|bake|feature|new (room|place|prop|building|screen|item|minigame)|bug|browser test|refactor|several files"
# Whole words only: a bare "text" also matched "texture", so texture tasks ran on low until 2026-12-20.
LOW = r"\bsmall (feature|fix|change)|\b(typo|rename|label|text|price|number|value|colou?r)s?\b|moodboard line|lookup|smoke check|diff stat"
CHEAP_AGENTS = {"zlomiarz-quick", "Explore", "web-fetch", "statusline-setup"}
# How things look is judged by eye and expensive to redo: never below medium by itself, and high is allowed.
LOOK_AGENTS = {"zlomiarz-art"}

def pick(agent, text):
    m = re.search(r"\b(?:effort|needs)\s*:\s*(low|medium|high)\b", text, re.I)
    if m:
        level = m.group(1).lower()
        first = text.strip().split("\n", 1)[0].lower()
        # Effort: high from the conductor only counts for hard topics and looks; a worker's needs: high always counts.
        if (level == "high" and m.group(0).lower().startswith("effort")
                and agent not in LOOK_AGENTS and not re.search(HIGH, first)):
            return "medium", "Effort: high ignored: no hard topic in the task line"
        return level, "brief says so"
    if agent in ("zlomiarz-plan", "zlomiarz-audit"):
        return "medium", "planning drafts and audits need medium"
    if agent in CHEAP_AGENTS:
        return "low", f"{agent} is a cheap agent"
    # Only the task line counts: briefs mention colliders etc. as pointers.
    t = text.strip().split("\n", 1)[0].lower()
    if re.search(HIGH, t):
        return "high", "hard topic: " + re.search(HIGH, t).group(0)
    if agent in LOOK_AGENTS:
        return "medium", "how it looks: at least medium"
    if re.search(LOW, t):
        # Hint for the log: exact small jobs belong to the Haiku worker (CLAUDE.md).
        hint = "; consider zlomiarz-quick" if agent in ("zlomiarz-dev", "zlomiarz-stealth") else ""
        return "low", "small exact task" + hint
    # Godot files (the JS version is an archive, #420).
    files = len(set(re.findall(r"[\w/.-]+\.(?:gd|tscn|tres|gdshader|json)\b", text.lower())))
    if files > 3 or re.search(MEDIUM, t):
        return "medium", f"normal task ({files} files)"
    return "low", "small exact task"

def main():
    data = json.load(sys.stdin)
    inp = data.get("tool_input") or {}
    if inp.get("effort") or inp.get("subagent_type") == "fork":
        return  # conductor chose explicitly, or a fork (inherits effort)
    effort, why = pick(inp.get("subagent_type", ""), inp.get("description", "") + " | " + inp.get("prompt", ""))
    print(json.dumps({"hookSpecificOutput": {
        "hookEventName": "PreToolUse",
        "permissionDecision": "allow",
        "permissionDecisionReason": f"effort {effort}: {why}",
        "updatedInput": {**inp, "effort": effort},
    }}))

try:
    main()
except Exception:
    pass  # never block a worker because of this hook
