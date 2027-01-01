"""Team hub: turns the repo's issues and pull requests into data.json + small pictures.
Reads GitHub only, writes only into the output folder. Run by .github/workflows/hub.yml, or by hand:
  GH_TOKEN=$(gh auth token) uv run --with pillow --with tzdata python hub/build.py hub/data
Pictures are kept from the previous run; one is made again only when its pull request changed."""
import collections, concurrent.futures, datetime as dt, hashlib, io, json, os, re, sys, time, urllib.error, urllib.request
from pathlib import Path
from urllib.parse import quote, unquote
from zoneinfo import ZoneInfo
from PIL import Image

REPO = "GIGAJAN/kolektyw"
OUT = Path(sys.argv[1]); (OUT / "thumbs").mkdir(parents=True, exist_ok=True)
PL = ZoneInfo("Europe/Warsaw")
IDEA_PRS = {813}        # an open pull request that is really an idea to discuss
PEOPLE_TESTS = {1039}   # an issue that is really a test for people
AREAS = {"🔦 raider": "raid", "🔥 cellar": "piwnica", "💰 trader": "handel", "🤝 together": "wspolne"}

def get(url, token=None):
    """Bytes, or None for a file that isn't there. Anything else that keeps failing stops the run: old data beats half data."""
    h = {"User-Agent": "hub-build"} | ({"Authorization": f"Bearer {token}", "Accept": "application/vnd.github+json"} if token else {})
    for wait in (2, 8, None):
        try: return urllib.request.urlopen(urllib.request.Request(url, headers=h), timeout=40).read()
        except urllib.error.HTTPError as e:
            if e.code in (400, 404): return None
            if wait is None: raise
        except OSError:
            if wait is None: raise
        time.sleep(wait)
def api(path):
    raw = get(f"https://api.github.com/repos/{REPO}/{path}", os.environ["GH_TOKEN"])
    assert raw is not None, f"GitHub has no {path}"
    return json.loads(raw)
def pages(path):
    out, k = [], 1
    while True:
        got = api(f"{path}{'&' if '?' in path else '?'}per_page=100&page={k}"); out += got; k += 1
        if len(got) < 100: return out

day = lambda s: dt.datetime.fromisoformat(s.replace("Z", "+00:00")).astimezone(PL).date().isoformat()
ALL = {x["number"]: x for x in pages("issues?state=all&sort=created&direction=asc")}.values()  # keyed: a page can shift while reading
for x in ALL: x["body"] = (x["body"] or "").replace("\r", "")
I = [x for x in ALL if "pull_request" not in x]; P = [x for x in ALL if "pull_request" in x]
HEAD = {p["number"]: p["head"] for p in pages("pulls?state=open")}
FILES = [f["path"] for f in api("git/trees/main?recursive=1")["tree"] if f["path"].startswith(("docs/shots/", "docs/img/"))]

area = lambda x: [AREAS[l["name"]] for l in x["labels"] if l["name"] in AREAS]
who = lambda x: (x["user"] or {"login": "ghost"})["login"]
cap = lambda s: s[:1].upper() + s[1:]
def plain(s):
    s = re.sub(r"!\[[^\]]*\]\([^)]*\)|<[^>]+>", "", s); s = re.sub(r"\[([^\]]+)\]\([^)]*\)", r"\1", s)
    return re.sub(r"\s+", " ", re.sub(r"[*`_]{1,3}|^[#>\-\s]+", "", s)).strip()
def short(body, n=230):
    for line in body.splitlines():
        if re.match(r"\s*(#|\||!\[|<|---|closes|fixes|part of|co-authored)", line, re.I): continue
        t = plain(line)
        if len(t) > 45: return t if len(t) <= n else t[:n].rsplit(" ", 1)[0] + "…"
    return ""
def steps(body):
    m = re.search(r"^[#*\s]*[^\n]*(?:how to test|jak (?:to )?(?:sprawdz|przetest))[^\n]*\n(.*?)(?=^#{1,4} |\Z)", body, re.I | re.M | re.S)
    out = [plain(x) for x in re.findall(r"^\s{0,3}(?:\d+[.)]|[-*])\s+(?:\[.\]\s*)?(.+)$", m[1], re.M)] if m else []
    return [x[:420] for x in out if len(x) > 8][:12]
closes = lambda p: sorted({int(n) for n in re.findall(r"(?:closes|fixes|part of)\s+#(\d+)", p["body"], re.I) + re.findall(r"#(\d+)", p["title"])})

def pictures(p):
    out = []
    for u in re.findall(r"!\[[^\]]*\]\((\S+?)\)|<img[^>]+src=\"([^\"]+)\"", p["body"]):
        m = re.search(r"kolektyw/(?:raw/|blob/)?(.+?)/(docs/[^?]+)", unquote(u[0] or u[1]))
        if m: out.append((m[1].removeprefix("refs/heads/"), m[2]))
    for n in closes(p):
        d = [f for f in FILES if re.search(rf"/{n}[/_-]", f) and f.lower().endswith((".png", ".jpg", ".webp"))]
        out += [("main", f) for f in sorted(d, key=lambda f: ("before" in f, "after" not in f, f))]
    return list(dict.fromkeys(out))[:14]
OLD = json.loads((OUT / "pictures.json").read_text("utf8")) if (OUT / "pictures.json").exists() else {}
KEPT = {}
def thumbs(p, most):
    src = pictures(p); n = str(p["number"])
    key = hashlib.sha256(json.dumps([src, most, HEAD.get(p["number"], {}).get("sha")]).encode()).hexdigest()[:16]
    old = OLD.get(n)
    if old and old[0] == key and all((OUT / "thumbs" / f).exists() for f in old[1]): KEPT[n] = old; return old[1]
    got = []
    for ref, path in src:
        if len(got) == most: break
        raw = next((r for r in (get(f"https://raw.githubusercontent.com/{REPO}/{quote(x)}/{quote(path)}") for x in dict.fromkeys((ref, "main"))) if r), None)
        if not raw: continue
        try: im = Image.open(io.BytesIO(raw)).convert("RGB")
        except Exception as e: print("picture skipped:", n, path, e); continue
        im.thumbnail((640, 640)); b = io.BytesIO(); im.save(b, "WEBP", quality=72)
        # the name carries the content, so a browser never shows an old picture under a new one's name
        name = f"{n}-{hashlib.sha256(b.getvalue()).hexdigest()[:10]}.webp"
        if name in got: continue
        (OUT / "thumbs" / name).write_bytes(b.getvalue()); got.append(name)
    KEPT[n] = [key, got]; return got

open_pr = [p for p in P if p["state"] == "open"]; merged = sorted((p for p in P if p["pull_request"].get("merged_at")), key=lambda p: p["pull_request"]["merged_at"], reverse=True)
with concurrent.futures.ThreadPoolExecutor(8) as pool:
    jobs = [(p, 4) for p in open_pr if p["number"] not in IDEA_PRS] + [(p, 1) for p in merged]
    PICS = dict(zip((p["number"] for p, _ in jobs), pool.map(lambda j: thumbs(*j), jobs)))

byissue = {}
for p in open_pr:
    m = re.match(r"(\d+)-", HEAD.get(p["number"], {}).get("ref", ""))
    for n in closes(p) + ([int(m[1])] if m else []): byissue.setdefault(n, p)
tasks, talks, plans = [], [], []
state = {i["number"]: i["state"] for i in I}; title = {i["number"]: i["title"] for i in I}
vote = lambda x: dict(yes=x["reactions"]["+1"], no=x["reactions"]["-1"])
for i in I:
    if i["state"] != "open": continue
    t, n = i["title"], i["number"]
    name = re.sub(r"^\[?(Dyskusja|Plan)[^:\]]*[:\]]\s*", "", re.sub(r"^(🧭|🧠)\s*", "", t))
    row = dict(n=n, t=cap(name) or t, a=area(i), by=who(i), up=day(i["updated_at"]), d=short(i["body"]), c=i["comments"])
    refs = [x for x in dict.fromkeys(int(x) for x in re.findall(r"#(\d+)", i["body"])) if x in state and x != n]
    if re.search("dyskusj", t, re.I): talks.append(row | vote(i))
    elif re.search(r"\bplan\b", t, re.I) and len(refs) > 2: plans.append(row | dict(items=[[x, title[x], state[x] != "open"] for x in refs]))
    else:
        p = byissue.get(n)
        tasks.append(row | dict(pr=p and p["number"], prby=p and who(p), who=[a["login"] for a in i["assignees"]], people="dla ludzi" in i["body"].lower()))
assert len(tasks) + len(talks) + len(plans) == sum(i["state"] == "open" for i in I), "an open issue got lost"
for p in open_pr:
    if p["number"] in IDEA_PRS:
        talks.append(dict(n=p["number"], t=cap(re.sub(r"^\W*(pomysł|dyskusja)[^:]*:\s*", "", p["title"], flags=re.I)), a=area(p), by=who(p), up=day(p["updated_at"]), c=p["comments"], pr=True,
                          d=cap(short(p["body"].split("**Pomysł:**")[-1]))) | vote(p))
tests = [dict(n=p["number"], t=p["title"], by=who(p), draft=bool(p["draft"]), a=area(p), at=day(p["created_at"]), up=day(p["updated_at"]), s=steps(p["body"]), d=short(p["body"]), pics=PICS[p["number"]])
         for p in open_pr if p["number"] not in IDEA_PRS]
tests += [dict(n=i["number"], t=i["title"], by=who(i), draft=False, a=area(i), at=day(i["created_at"]), up=day(i["updated_at"]), issue=True, pics=[],
               s=[plain(x) for x in re.findall(r"^\d+\. (.+)$", i["body"], re.M)], d=short(i["body"])) for i in I if i["number"] in PEOPLE_TESTS and i["state"] == "open"]
done = [dict(n=p["number"], t=p["title"], by=who(p), a=area(p), at=day(p["pull_request"]["merged_at"]), d=short(p["body"], 170), pic=(PICS[p["number"]] or [None])[0]) for p in merged]
plans.sort(key=lambda p: all(x[2] for x in p["items"]))
count = collections.Counter(d["at"] for d in done); first = dt.date.fromisoformat(min(count)); today = dt.datetime.now(PL).date()
start = max(first, today - dt.timedelta(59))   # the chart shows the last 60 days at most
data = dict(tasks=tasks, talks=talks, plans=plans, tests=tests, done=done, since=first.isoformat(),
            days=[[str(d), count[str(d)]] for d in (start + dt.timedelta(k) for k in range((today - start).days + 1))],
            n=dict(issues=len(I), open=sum(i["state"] == "open" for i in I), assigned=sum(bool(i["assignees"]) for i in I), prs=len(open_pr), drafts=sum(bool(p["draft"]) for p in open_pr), merged=len(done)))
used = {f for _, names in KEPT.values() for f in names}
for f in (OUT / "thumbs").iterdir():
    if f.name not in used: f.unlink()
(OUT / "pictures.json").write_text(json.dumps(KEPT, sort_keys=True), "utf8")
(OUT / "data.json").write_text(json.dumps(data | dict(made=dt.datetime.now(dt.timezone.utc).isoformat(timespec="minutes")), ensure_ascii=False), "utf8")
print(data["n"], "tasks", len(tasks), "talks", len(talks), "plans", len(plans), "tests", len(tests), "tests without steps", [t["n"] for t in tests if not t["s"]],
      "pictures", len(used), "archive with picture", sum(bool(d["pic"]) for d in done))
