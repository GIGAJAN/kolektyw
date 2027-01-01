#!/usr/bin/env python3
"""Runs the headless Godot tests listed in ci_tests.txt, several at a time (#737).

  python godot/test/run_tests.py              all of them, 4 at a time
  python godot/test/run_tests.py stove depot6 only the tests whose line contains one of these words
  python godot/test/run_tests.py --jobs 1     one after another (to rule out a clash between tests)
  python godot/test/run_tests.py --part 2/4   the second of four equal parts (GitHub runs each on its own machine)

Why: the `godot` check ran 90 tests one after another on a 4-core machine (about 10 of its 13 minutes).
Each test here gets its own empty save folder (user://), so tests cannot read each other's save
or settings, whatever the order. A test passes on the rules of its line in ci_tests.txt.
Prints every log (folded on GitHub), the failures again at the end, and the times. Exit code 1 on any failure.
Godot is found in: --godot, $GODOT, C:/Godot/Godot_v4.8-stable_win64.exe, then `godot` on PATH.
"""
import argparse
import os
import re
import shlex
import shutil
import subprocess
import sys
import tempfile
import threading
import time
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
PROJECT = os.path.dirname(HERE)
WIN_EXE = "C:/Godot/Godot_v4.8-stable_win64.exe"
ERRORS = {"none": None, "script": r"SCRIPT ERROR|Parse Error", "all": r"SCRIPT ERROR|Parse Error|ERROR:"}
TIMEOUT = 300  # seconds per test: the slowest takes about 70 on GitHub


def find_godot(given: str) -> str:
    exe = given or os.environ.get("GODOT") or (WIN_EXE if os.name == "nt" and os.path.exists(WIN_EXE) else shutil.which("godot"))
    if not exe:
        sys.exit("run_tests.py: Godot not found (use --godot or set GODOT)")
    return exe


def read_list(path: str) -> list[dict]:
    tests = []
    for n, raw in enumerate(open(path, encoding="utf-8"), 1):
        line = raw.strip()
        if not line or line.startswith("#"):
            continue
        cols = [c.strip() for c in line.split(" | ")]
        if len(cols) < 3 or cols[2].split("+")[0] not in ERRORS:
            sys.exit("run_tests.py: %s:%d is not `script | OK line | errors [| lock or hint]`" % (path, n))
        last = cols[3] if len(cols) > 3 else ""
        lock = re.match(r"(lock=(\S+)|alone)\s*", last)
        tests.append({"args": cols[0], "ok": cols[1], "errors": cols[2].split("+")[0], "exit": cols[2].endswith("+exit"),
                      "lock": (lock.group(2) or "") if lock else "", "alone": bool(lock) and lock.group(1) == "alone",
                      "hint": last[lock.end():] if lock else last,
                      "name": re.sub(r"^res://\w+/|\.gd\b|res://scenes/places/|\.tscn", "", cols[0]).replace(" -- ", " ")})
    return tests


def take_part(tests: list[dict], part: str) -> list[dict]:
    """Part "2/4": every fourth test, starting with the second. Dealt out in turn because the slow tests stand
    together at the top of the list; the `alone` ones are dealt last, so they spread over the parts too."""
    m = re.fullmatch(r"(\d+)/(\d+)", part)
    if not m or not 1 <= int(m.group(1)) <= int(m.group(2)):
        sys.exit("run_tests.py: --part is not like 2/4: %s" % part)
    return sorted(tests, key=lambda t: t["alone"])[int(m.group(1)) - 1::int(m.group(2))]


def run_one(t: dict, godot: str, logs: str, locks: dict) -> None:
    home = tempfile.mkdtemp(prefix="zlomiarz_test_")
    env = dict(os.environ)
    # user:// lives under these: an empty one per test, so no test sees another's save.json or settings.
    env["XDG_DATA_HOME"] = env["XDG_CONFIG_HOME"] = env["APPDATA"] = home
    t["log"] = os.path.join(logs, re.sub(r"\W+", "_", t["name"]) + ".log")
    flags = subprocess.BELOW_NORMAL_PRIORITY_CLASS if os.name == "nt" else 0  # a person's PC stays usable
    cmd = [godot, "--headless", "--path", PROJECT, "-s"] + shlex.split(t["args"])
    with locks.get(t["lock"]) or threading.Lock():
        t0 = time.monotonic()
        code = None
        with open(t["log"], "wb") as out:
            try:
                code = subprocess.run(cmd, stdout=out, stderr=subprocess.STDOUT, stdin=subprocess.DEVNULL, env=env,
                                      creationflags=flags, timeout=TIMEOUT).returncode
            except subprocess.TimeoutExpired:
                pass
        t["secs"] = time.monotonic() - t0
    shutil.rmtree(home, ignore_errors=True)
    text = open(t["log"], encoding="utf-8", errors="replace").read()
    why = []
    if code is None:
        why.append("no end after %d s (stopped)" % TIMEOUT)
    if not re.search(r"^" + re.escape(t["ok"]), text, re.M):
        why.append(t["hint"] or "no `%s` line" % t["ok"])
    if ERRORS[t["errors"]] and re.search(ERRORS[t["errors"]], text):
        why.append("errors in the log")
    if t["exit"] and code not in (0, None):
        why.append("exit code %s" % code)
    t["why"] = "; ".join(why)
    t["text"] = text
    print("%s %5.1fs  %s%s" % ("FAIL" if why else "ok  ", t["secs"], t["name"], "  <- " + t["why"] if why else ""), flush=True)


def main() -> int:
    ap = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    ap.add_argument("only", nargs="*", help="run only tests whose line contains one of these words")
    ap.add_argument("--jobs", type=int, default=min(4, os.cpu_count() or 1))
    ap.add_argument("--part", default="1/1", help="run only this part of the tests, e.g. 2/4")
    ap.add_argument("--godot", default="")
    ap.add_argument("--list", default=os.path.join(HERE, "ci_tests.txt"))
    ap.add_argument("--logs", default="", help="folder for the logs (default: a temporary one)")
    a = ap.parse_args()
    tests = [t for t in read_list(a.list) if not a.only or any(w in t["args"] for w in a.only)]
    if not tests:
        sys.exit("run_tests.py: no test matches %s" % a.only)
    tests = take_part(tests, a.part)
    if not tests:
        sys.exit("run_tests.py: no test in part %s" % a.part)
    logs = a.logs or tempfile.mkdtemp(prefix="zlomiarz_logs_")
    os.makedirs(logs, exist_ok=True)
    godot = find_godot(a.godot)
    locks = {t["lock"]: threading.Lock() for t in tests if t["lock"]}
    gh = bool(os.environ.get("GITHUB_ACTIONS"))
    t0 = time.monotonic()
    with ThreadPoolExecutor(max_workers=max(1, a.jobs)) as pool:
        list(pool.map(lambda t: run_one(t, godot, logs, locks), [t for t in tests if not t["alone"]]))
    for t in tests:  # `alone`: tests that measure time run after the others, with the machine to themselves
        if t["alone"]:
            run_one(t, godot, logs, locks)
    wall = time.monotonic() - t0
    failed = [t for t in tests if t["why"]]
    if gh:  # every log, folded, so a passing test's numbers can still be read on GitHub
        for t in tests:
            print("::group::%s (%.1fs)%s\n%s\n::endgroup::" % (t["name"], t["secs"], " FAILED" if t["why"] else "", t["text"].rstrip()))
    for t in failed:
        print("\n===== FAILED: %s: %s =====\n%s" % (t["name"], t["why"], t["text"].rstrip()[-6000:]))
        if gh:
            print("::error::%s: %s" % (t["name"], t["why"]))
    print("\nslowest: " + ", ".join("%s %.0fs" % (t["name"], t["secs"]) for t in sorted(tests, key=lambda t: -t["secs"])[:6]))
    print("TESTS %s: %d passed, %d failed, %.0f s (one after another it would be %.0f s), %d at a time, logs in %s" % (
        "FAIL" if failed else "OK", len(tests) - len(failed), len(failed), wall, sum(t["secs"] for t in tests), a.jobs, logs))
    return 1 if failed else 0


if __name__ == "__main__":
    sys.exit(main())
