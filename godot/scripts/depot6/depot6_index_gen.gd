# Builds the short index page of godot/data/depot6/**/*.json (#613): ids, file:line, position, floor, which building.
# Workers read INDEX.md instead of 20k lines of JSON. Generic on purpose: reads every *.json in the folder
# (#605 splits them per hall) and skips shapes it doesn't know. Deterministic: sorted, 0.1 m, no timestamps.
extends RefCounted

const DIR := "res://data/depot6"
const MAX_DEPTH := 6

# Number rounded to 0.1 m (half away from zero, so Godot and any script agree), trailing ".0" dropped.
static func fmt(v: float) -> String:
	var r := floorf(absf(v) * 10.0 + 0.5) / 10.0
	if v < 0.0 and r > 0.0:
		r = -r
	var s := "%.1f" % r
	return s.trim_suffix(".0")

static func _nums(a: Variant) -> bool:
	if not (a is Array) or (a as Array).is_empty():
		return false
	for e in a:
		if not (e is float or e is int):
			return false
	return true

# Grows [lo, hi] (empty array = nothing yet).
static func _grow(r: Array, v: float) -> void:
	if r.is_empty():
		r.append(v)
		r.append(v)
	else:
		r[0] = minf(r[0], v)
		r[1] = maxf(r[1], v)

static func _pt(r: Dictionary, x: Variant, z: Variant) -> void:
	if (x is float or x is int) and (z is float or z is int):
		_grow(r.x, float(x))
		_grow(r.z, float(z))

# Whatever position a dictionary has: rect / area / pts / at / c / x,z / x0..x2,z0..z2. Never returns the points.
static func extent(d: Dictionary) -> Dictionary:
	var r := {"x": [], "z": [], "y": [], "pts": 0, "start": "", "end": ""}
	for k in ["rect", "area"]:
		var v: Variant = d.get(k)
		if v is Dictionary:
			var rd: Dictionary = v
			for kk in ["x0", "x1"]:
				if rd.get(kk) is float or rd.get(kk) is int:
					_grow(r.x, float(rd[kk]))
			for kk in ["z0", "z1"]:
				if rd.get(kk) is float or rd.get(kk) is int:
					_grow(r.z, float(rd[kk]))
		elif _nums(v) and (v as Array).size() == 4:
			_grow(r.x, float(v[0]))
			_grow(r.x, float(v[1]))
			_grow(r.z, float(v[2]))
			_grow(r.z, float(v[3]))
	for k in ["pts", "points"]:
		var v: Variant = d.get(k)
		if v is Array and not (v as Array).is_empty():
			r.pts = (v as Array).size()
			for p in v:
				if p is Dictionary:
					_pt(r, p.get("x"), p.get("z"))
				elif p is Array and (p as Array).size() >= 2:
					_pt(r, p[0], p[1])
			var f: Variant = v[0]
			var l: Variant = v[(v as Array).size() - 1]
			r.start = _pstr(f)
			r["end"] = _pstr(l)
	for k in ["at", "c", "start", "end", "from", "to"]:
		var v: Variant = d.get(k)
		if _nums(v) and (v as Array).size() == 2:
			_pt(r, v[0], v[1])
	for k in ["x", "x0", "x1", "x2"]:
		if d.get(k) is float or d.get(k) is int:
			_grow(r.x, float(d[k]))
	for k in ["z", "z0", "z1", "z2"]:
		if d.get(k) is float or d.get(k) is int:
			_grow(r.z, float(d[k]))
	for k in ["y", "h", "roofY"]:
		if d.get(k) is float or d.get(k) is int:
			r.y.append("%s %s" % [k, fmt(float(d[k]))])
	if d.get("to") is float or d.get("to") is int:
		r.y.append("to %s" % fmt(float(d["to"])))
	return r

static func _pstr(p: Variant) -> String:
	if p is Dictionary and (p.get("x") is float) and (p.get("z") is float):
		return "%s,%s" % [fmt(p.x), fmt(p.z)]
	if p is Array and (p as Array).size() >= 2 and (p[0] is float) and (p[1] is float):
		return "%s,%s" % [fmt(p[0]), fmt(p[1])]
	return ""

static func _range(r: Array) -> String:
	if r.is_empty():
		return ""
	if is_equal_approx(r[0], r[1]) or fmt(r[0]) == fmt(r[1]):
		return fmt(r[0])
	return "%s…%s" % [fmt(r[0]), fmt(r[1])]

static func _short(s: String, n: int) -> String:
	s = s.split("\n")[0].strip_edges()
	return s if s.length() <= n else s.substr(0, n - 1) + "…"

static func _label(d: Dictionary) -> String:
	var parts: Array[String] = []
	for k in ["kind", "label", "text", "name", "type", "k"]:
		if d.get(k) is String and d[k] != "" and not parts.has(d[k]):
			parts.append(_short(d[k], 28))
		if parts.size() == 2:
			break
	return "/".join(parts)

static func _has_extent(e: Dictionary) -> bool:
	return not e.x.is_empty() or not e.z.is_empty()

# Finds `needle` at or after cursor[0] and returns its 1-based line; moves the cursor on. Falls back to a search from the top.
static func _line(text: String, needles: Array, cursor: Array) -> int:
	for from in [cursor[0], 0]:
		for n in needles:
			var p := text.find(n, from)
			if p >= 0:
				cursor[0] = p + 1
				return text.count("\n", 0, p) + 1
	return 0

# Walks a value; every dict with a string `id` (or a dict-of-dicts keyed by id, at depth <= 2) becomes an entry.
static func _walk(v: Variant, depth: int, out: Array, text: String, cursor: Array) -> void:
	if depth > MAX_DEPTH:
		return
	if v is Array:
		for e in v:
			if e is Dictionary or e is Array:
				_walk(e, depth + 1, out, text, cursor)
	elif v is Dictionary:
		var d: Dictionary = v
		if d.get("id") is String:
			var id: String = d.id
			var ln := _line(text, ['"id": "%s"' % id, '"id":"%s"' % id, '"%s"' % id], cursor)
			out.append({"id": id, "line": ln, "d": d})
		elif depth >= 1 and depth <= 2 and _keyed(d):
			for k in d.keys():
				var ln := _line(text, ['"%s":' % k], cursor)
				out.append({"id": str(k), "line": ln, "d": d[k]})
			return
		for k in d.keys():
			if k == "pts" or k == "points":
				continue
			var c: Variant = d[k]
			if c is Dictionary or c is Array:
				_walk(c, depth + 1, out, text, cursor)

# A dict whose values are all dicts and at least one has a position: objects keyed by id.
static func _keyed(d: Dictionary) -> bool:
	if d.size() < 2 or d.has("id"):
		return false
	var any := false
	for k in d.keys():
		if not (d[k] is Dictionary):
			return false
		if _has_extent(extent(d[k])):
			any = true
	return any

static func _read(path: String) -> String:
	var f := FileAccess.open(path, FileAccess.READ)
	return f.get_as_text() if f != null else ""

static func _scalar(v: Variant) -> String:
	if v is Array:
		return "L%d" % (v as Array).size()
	if v is Dictionary:
		return "D%d" % (v as Dictionary).size()
	if v is float:
		return fmt(v)
	if v is String:
		return '"%s"' % _short(v, 16)
	return str(v)

# Building footprints (buildings.json ITEMS rects) for "contained in".
static func _footprints(files: Dictionary) -> Array:
	var res: Array = []
	# Every buildings.json counts: the top one and the per-hall parts in halls/<hall>/ (#605).
	for n in files.keys():
		if not str(n).get_file() == "buildings.json":
			continue
		var b: Variant = files[n]
		if not (b is Dictionary and (b as Dictionary).get("ITEMS") is Array):
			continue
		for it in b.ITEMS:
			if it is Dictionary and it.get("id") is String and it.get("rect") is Dictionary:
				var e := extent(it)
				if e.x.size() == 2 and e.z.size() == 2:
					res.append({"id": it.id, "x": e.x, "z": e.z, "a": (e.x[1] - e.x[0]) * (e.z[1] - e.z[0])})
	res.sort_custom(func(a, b): return a.id < b.id)
	return res

# All *.json under DIR, sub-folders too (halls/<hall>/*.json since #605), as paths relative to DIR.
static func _json_files(rel: String) -> Array[String]:
	var out: Array[String] = []
	var dir := DIR if rel == "" else "%s/%s" % [DIR, rel]
	for f in DirAccess.get_files_at(dir):
		if f.ends_with(".json"):
			out.append(f if rel == "" else "%s/%s" % [rel, f])
	for sub in DirAccess.get_directories_at(dir):
		out.append_array(_json_files(sub if rel == "" else "%s/%s" % [rel, sub]))
	return out

static func _container(self_id: String, e: Dictionary, fps: Array) -> String:
	if e.x.size() < 2 or e.z.size() < 2:
		return ""
	var cx: float = (e.x[0] + e.x[1]) * 0.5
	var cz: float = (e.z[0] + e.z[1]) * 0.5
	var best := ""
	var best_a := INF
	for f in fps:
		if f.id == self_id:
			continue
		if cx >= f.x[0] and cx <= f.x[1] and cz >= f.z[0] and cz <= f.z[1] and f.a < best_a:
			best_a = f.a
			best = f.id
	return best

static func _entry_line(en: Dictionary, fps: Array) -> String:
	var d: Variant = en.d
	if not (d is Dictionary):
		return ""
	var e := extent(d)
	if not _has_extent(e):
		return "" # nothing to locate: the keys line already points at it
	var parts: Array[String] = ["- %s" % en.id, "L%d" % en.line]
	var lab := _label(d)
	if lab != "":
		parts.append(lab)
	if not e.x.is_empty():
		parts.append("x " + _range(e.x))
	if not e.z.is_empty():
		parts.append("z " + _range(e.z))
	for y in e.y:
		parts.append(y)
	if e.pts > 0:
		var s := "%d pts" % e.pts
		if e.pts > 2 and e.start != "":
			s += " %s→%s" % [e.start, e["end"]]
		parts.append(s)
	var inn := _container(en.id, e, fps)
	for k in ["host", "in"]:
		if d.get(k) is String and inn == "":
			inn = d[k]
	if inn != "":
		parts.append("in " + inn)
	return " · ".join(parts)

static func _keys_block(text: String, data: Variant) -> Array[String]:
	var lines: Array[String] = []
	if not (data is Dictionary):
		return lines
	var cursor := [0]
	var cur := ""
	for k in (data as Dictionary).keys():
		var ln := _line(text, ['\n  "%s":' % k, '"%s":' % k], cursor)
		var s := "%s@%d %s" % [k, ln, _scalar(data[k])]
		if cur != "" and cur.length() + s.length() > 150:
			lines.append(cur)
			cur = ""
		cur = s if cur == "" else cur + " · " + s
	if cur != "":
		lines.append(cur)
	return lines

static func generate() -> String:
	var names := _json_files("")
	names.sort()
	var files := {}
	var texts := {}
	for n in names:
		texts[n] = _read("%s/%s" % [DIR, n])
		files[n] = JSON.parse_string(texts[n])
	var fps := _footprints(files)
	var o: Array[String] = []
	o.append("# Depot 6 data index (generated, do not edit)")
	o.append("")
	o.append("Regenerate: `godot --headless --path godot -s res://tools/depot6_index.gd` (the test `depot6_index_test.gd` fails when this page is stale).")
	o.append("Coordinates: x west→east, z south→north, y up, metres, rounded to 0.1. `Lnnn` = line in that file: read only that part with `sed -n`.")
	o.append("`in X` = the centre lies inside building X (ITEMS of every buildings.json). Track points are never listed: only count, start→end.")
	for n in names:
		var data: Variant = files[n]
		var text: String = texts[n]
		o.append("")
		o.append("## %s (%d lines)" % [n, text.count("\n") + (0 if text.ends_with("\n") or text == "" else 1)])
		if data == null:
			o.append("(not valid JSON or empty)")
			continue
		for l in _keys_block(text, data):
			o.append(l)
		if not (data is Dictionary or data is Array):
			continue
		# Objects per top-level key (or for a top-level list, the whole file).
		var groups: Array = []
		if data is Dictionary:
			for k in (data as Dictionary).keys():
				groups.append([k, data[k]])
		else:
			groups.append(["(root)", data])
		var cursor := [0]
		for g in groups:
			var found: Array = []
			var d0 := 0 if data is Array else 1
			_walk_top(g[1], d0, found, text, cursor, str(g[0]))
			if found.is_empty():
				continue
			found = found.filter(func(en): return en.d is Dictionary and _has_extent(extent(en.d)))
			if found.is_empty():
				continue
			found.sort_custom(func(a, b): return a.id < b.id or (a.id == b.id and a.line < b.line))
			o.append("### %s (%d)" % [g[0], found.size()])
			for en in found:
				var l := _entry_line(en, fps)
				if l != "":
					o.append(l)
	return "\n".join(o) + "\n"

# Top-level value of a key: depth 1 means "inside the file's dict", so a dict-of-dicts at the top of a key counts as depth 1.
static func _walk_top(v: Variant, depth: int, out: Array, text: String, cursor: Array, key: String) -> void:
	# Position the cursor at this key so the id lookups start in the right section.
	var p := text.find('"%s":' % key, 0)
	if p >= 0 and key != "(root)":
		var q := text.find('\n  "%s":' % key, 0)
		cursor[0] = (q if q >= 0 else p)
	_walk(v, depth, out, text, cursor)
