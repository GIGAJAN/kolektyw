"""Prints how worker runs really went, from `.claude/logs/workers.jsonl` (#656).

Run: python .claude/hooks/worker_stats.py [last N runs, default 50]
Use the "typical" and "slow" minutes for ETAs and for spotting a worker that is
taking too long; a high "sent back" or "refused" count means briefs need work.
"""
import json, os, statistics, sys

PATH = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "logs", "workers.jsonl")


def read_rows(path=PATH):
    rows = []
    with open(path, encoding="utf-8") as f:
        for line in f:
            try:
                rows.append(json.loads(line))
            except ValueError:
                pass  # a half-written line must not hide the rest
    return rows


def typical_slow(mins):
    """Median and the mark nine runs in ten stay under (also used by watchdog.py)."""
    mins = sorted(mins)
    return statistics.median(mins), mins[min(len(mins) - 1, int(len(mins) * 0.9))]


def main():
    try:
        rows = read_rows()
    except OSError:
        sys.exit("No runs logged yet (.claude/logs/workers.jsonl appears after the first worker finishes).")
    rows = rows[-int(sys.argv[1]) if len(sys.argv) > 1 else -50:]
    by = {}
    for r in rows:
        by.setdefault(r.get("agent") or "?", []).append(r)
    print(f"{'worker':18} runs  typical  slow   steps  sent back  refused  over time")
    for agent, rs in sorted(by.items()):
        typical, slow = typical_slow(r.get("minutes", 0) for r in rs)
        print(f"{agent:18} {len(rs):4}  {typical:5.0f} m  {slow:3.0f} m  "
              f"{statistics.median(r.get('steps', 0) for r in rs):5.0f}  {sum(1 for r in rs if r.get('sent_back')):9}  "
              f"{sum(r.get('refused', 0) for r in rs):7}  {sum(1 for r in rs if 'time1' in r.get('warned', [])):9}")
    left = [r for r in rows if r.get("problems") and r.get("sent_back")]
    if left:
        print(f"\nHanded back with problems still open ({len(left)}):")
        for r in left[-5:]:
            print(f"  {r['when']} {r['agent']}: {'; '.join(r['problems'])}")


if __name__ == "__main__":
    main()
