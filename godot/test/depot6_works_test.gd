# The new works buildings of depot 6 as built (#1163; the numbers alone: depot6_layout_test.gd).
#   godot --headless --path godot -s res://test/depot6_works_test.gd --fixed-fps 60
# Checks: the guards' mesh leads from the east gate into every open room on every floor and into no shut one; the player WALKS from outside
# up to the highest floors and back out, round the back of the garages from the hole in the fence, through the yard path and into the old
# boiler and out; every shut door says so; every other doorway got a leaf; four lorries stand on their wheels.
# Prints "DEPOT6 WORKS OK" (exit 0) or "DEPOT6 WORKS FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const OUT := Vector3(12.0, 0.1, 80.0)   # on the ring road
# [what, from, to]: the player follows the guards' mesh there on foot. "mag_*" are the warehouse floors.
const WALKS := [
	["control room", Vector3(0.45, 0.1, 102.0), Vector3(1.5, 7.0, 95.0)],
	["pattern shop", Vector3(-63.0, 0.1, 120.0), Vector3(-90.0, 8.6, 114.0)],
	["lift cage", Vector3(-90.0, 4.9, 125.0), Vector3(-86.0, 4.9, 125.0)],
	["warehouse wing, upstairs", Vector3(-82.0, 4.9, 112.0), Vector3(-74.0, 4.9, 112.0)],
	["dispatcher's room", Vector3(17.5, 0.1, 115.3), Vector3(21.0, 3.0, 117.5)],
	["dispatcher's room, back out", Vector3(21.0, 3.0, 117.5), Vector3(17.5, 0.1, 115.3)],
	["boiler house from the yard", Vector3(-16.5, 0.1, 94.75), Vector3(-9.0, 0.1, 85.0)],
	["bogie hall", Vector3(-6.0, 0.1, 35.7), Vector3(2.0, 0.1, 50.0)],
	["canteen kitchen", Vector3(15.0, 0.1, 61.15), Vector3(20.0, 0.1, 70.5)],
	["showers", Vector3(17.5, 0.1, 79.5), Vector3(22.0, 0.1, 74.6)],
	["behind the garages, south", Vector3(29.0, 0.1, 104.0), Vector3(17.0, 0.1, 85.5)],
	["behind the garages, north", Vector3(29.0, 0.1, 104.0), Vector3(17.0, 0.1, 121.5)],
	["the overgrown yard", Vector3(-20.4, 0.1, 102.0), Vector3(-20.6, 0.1, 73.5)],
]

var _fails: Array[String] = []
var _b: Node3D
var _player: CharacterBody3D
var _map: RID

func _initialize() -> void:
	load("res://scripts/depot6/depot6_guards.gd").set("roll_places", false)
	Depot6Doors.start_open = true
	DirAccess.remove_absolute("user://save.json")
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame

func _run() -> void:
	_b = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(_b)
	await _ticks(3)
	_player = _b.get_node("Player") as CharacterBody3D
	var nav: Depot6Nav = _b.nav
	if not nav.ready_ok:
		await nav.nav_ready
	_map = nav.region.get_navigation_map()
	_b.guards.process_mode = Node.PROCESS_MODE_DISABLED   # nobody catches the walker
	_rooms()
	_doors()
	for w: Array in WALKS:
		await _walk(w[0], w[1], w[2])
	await _boiler()
	await _yard_ladder()
	await _high()
	await _crane()
	await _beat()
	_check(int(_b.works["yard"]["lorries"]) == 4, "four lorries wanted")
	_growth()
	_skinned()
	_roofs()
	_chimneys()
	_gate_leaves()
	if _fails.is_empty():
		print("DEPOT6 WORKS OK")
		quit(0)
		return
	for f in _fails:
		print("DEPOT6 WORKS FAIL: %s" % f)
	quit(1)

# The boiler works' outer walls (#1175) are baked shapes; their colliders are still the whole wall with nothing but the openings and the
# steps cut out. Every wall of works_looks.json is asked, so the next building is checked too.
func _skinned() -> void:
	var looks: Dictionary = GameData.load_data("depot6/works_looks")
	for b: Dictionary in Depot6Works.data()["BUILDINGS"]:
		if not looks.has(b["id"]):
			continue
		var seen := []
		for key: String in (looks[b["id"]]["walls"] as Dictionary):
			var fit := _named(b, key)
			_check(fit.size() == 1 and not fit[0] in seen, "%s: %s names %d walls, or one that has another key too" % [b["id"], key, fit.size()])
			if fit.size() == 1:
				seen.append(fit[0])
				_skinned_wall(b, fit[0], key)
	_annex()
	for b: Dictionary in Depot6Works.data()["BUILDINGS"]:
		if b["id"] in ["kotlarnia", "elektrownia", "nastElek", "halaWoz"]:
			_check((looks.get(b["id"], {}).get("walls", {}) as Dictionary).size() == (b["walls"] as Array).size(), "%s wants all its outer walls baked" % b["id"])

# The walls a key of works_looks.json names, as find() in tools/depot_works_shapes.py reads it: N = the longest on that side, N60 = the one on
# the line 60, W@57 = the one that has the place 57 along it (two walls on one line: the bogie hall and its annex).
func _named(b: Dictionary, key: String) -> Array:
	var line := key.get_slice("@", 0).substr(1)
	var fit: Array = (b["walls"] as Array).filter(func(w: Dictionary) -> bool:
		var at := float(key.get_slice("@", 1)) if "@" in key else Depot6Works._mid(w)
		return w["side"] == key[0] and (line == "" or absf(float(w["c"]) - float(line)) < 0.05) and at > float(w["a"][0]) and at < float(w["a"][1]))
	if key.length() == 1:
		var long := func(w: Dictionary) -> float: return float(w["a"][1]) - float(w["a"][0])
		fit = fit.filter(func(w: Dictionary) -> bool: return fit.all(func(q: Dictionary) -> bool: return long.call(q) <= long.call(w)))
	return fit

func _skinned_wall(b: Dictionary, w: Dictionary, key: String) -> void:
	var what := "%s %s" % [b["id"], key]
	var cfg: Dictionary = GameData.load_data("depot6/shells")
	_check(Depot6Skins.drawn(b["id"], cfg, w["side"], w["c"], Depot6Works._mid(w)), "%s is not drawn by its shape" % what)
	var name_of := "works_%s_%s" % [b["id"], key.to_lower().replace("@", "-at")]
	var shapes := 0
	for z: Depot6Zone in _b.zones.values():
		shapes += z.shapes.filter(func(p: Dictionary) -> bool: return p["set"] == name_of).size()
	_check(shapes == 1, "%s: %d shapes stand there" % [what, shapes])
	_relief(b, w, key, cfg, name_of)
	_whole_courses(b, w, key, name_of)
	var space := _b.get_world_3d().direct_space_state
	var along_z := Depot6Works.axis_of(w) == "z"
	var into := 1.0 if w["side"] in ["W", "S"] else -1.0
	var hit := func(a: float, y: float) -> bool:
		var q := PhysicsPointQueryParameters3D.new()
		for depth: float in [0.03, 0.2, 0.37]:   # the whole thickness is hard
			var c := float(w["c"]) + into * depth
			q.position = Vector3(c, y, a) if along_z else Vector3(a, y, c)
			if space.intersect_point(q).is_empty():
				return false
		return true
	var holes: Array = (w.get("cut", []) as Array) + (w.get("openings", []) as Array).map(Depot6Works.hole_of)
	var n := ceili((float(w["a"][1]) - float(w["a"][0])) / 0.93)
	var asked := [0, 0]
	for i in n:
		var a := lerpf(w["a"][0], w["a"][1], (i + 0.5) / n)
		for y: float in [1.0, 3.6, 4.4, 5.9, 8.0, 10.4, 11.5, 12.8, 13.9, 14.5, 15.1, 15.8]:
			if y > float(w["y"][1]) - 0.01:
				continue
			var near := func(m: float) -> bool: return holes.any(func(h: Array) -> bool: return a > h[0] - m and a < h[1] + m and y > h[2] - m and y < h[3] + m)
			if near.call(0.08) != near.call(-0.08):
				continue  # on the very edge
			var open: bool = near.call(0.0)
			if open and (w.get("openings", []) as Array).any(func(o: Dictionary) -> bool: return o["kind"] == "gate" and y < float(o["y"]) + float(o["top"]) and absf(a - float(o["at"])) < float(o["w"]) / 2.0):
				continue  # a leaf of the gate may stand there
			asked[int(open)] += 1
			_check(hit.call(a, y) != open, "%s: the collider is %s at %.1f, %.1f" % [what, "shut" if open else "open", a, y])
	print("%s: %d hard points, %d open ones" % [what, asked[0], asked[1]])
	for win: Dictionary in w.get("windows", []):
		var r := Depot6WorksGlass.record(b["id"], w, win)
		_boarded(what, w, win)
		_check(not r.is_empty() and absf(float(r["w"]) - float(win["w"])) < 0.01 and absf(float(r["y0"]) - float(win["sill"])) < 0.01 and absf(float(r["y1"]) + float(r["rise"]) - float(win["sill"]) - float(win["h"])) < 0.01, "%s: the baked window at %s is not the one in works.json" % [what, win["at"]])

# Nobody looks into a shut room (`dark` in works.json): right behind the steel of such a window something solid covers the whole of it, also
# where a pane is gone. Every other window stays open there, or the test would prove nothing.
func _boarded(what: String, w: Dictionary, win: Dictionary) -> void:
	var along_z := Depot6Works.axis_of(w) == "z"
	var into := 1.0 if w["side"] in ["W", "S"] else -1.0
	var from := float(w["c"]) + into * 0.205
	var to := float(w["c"]) + into * 0.27
	var h := Depot6Works.window_hole(win)
	if win.get("arch", false):
		return
	var near := AABB(Vector3(minf(from, to), h[2], h[0]) if along_z else Vector3(h[0], h[2], minf(from, to)), Vector3(absf(to - from), h[3] - h[2], h[1] - h[0]) if along_z else Vector3(h[1] - h[0], h[3] - h[2], absf(to - from)))
	var tris := PackedVector3Array()
	for mi: MeshInstance3D in _b.find_children("*", "MeshInstance3D", true, false):
		if mi.mesh == null or not (mi.global_transform * mi.get_aabb()).intersects(near):
			continue
		for i in mi.mesh.get_surface_count():
			var a := mi.mesh.surface_get_arrays(i)
			var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
			var idx: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
			for k in range(0, idx.size() - 2, 3):
				var t := [mi.global_transform * v[idx[k]], mi.global_transform * v[idx[k + 1]], mi.global_transform * v[idx[k + 2]]]
				if AABB(t[0], Vector3.ZERO).expand(t[1]).expand(t[2]).grow(0.001).intersects(near):
					tris.append_array(PackedVector3Array(t))
	var shut := 0
	var n := 0
	for i in 27:
		for j in 15:
			var a := lerpf(h[0], h[1], (i + 0.51) / 27.0)
			var y := lerpf(h[2], h[3], (j + 0.52) / 15.0)
			var p := Vector3(from, y, a) if along_z else Vector3(a, y, from)
			var q := Vector3(to, y, a) if along_z else Vector3(a, y, to)
			n += 1
			for k in range(0, tris.size(), 3):
				if Geometry3D.segment_intersects_triangle(p, q, tris[k], tris[k + 1], tris[k + 2]) != null:
					shut += 1
					break
	if win.get("dark", false):
		print("%s: the shut room's window at %s, %s is boarded up at %d of %d points" % [what, win["at"], win["sill"], shut, n])
		_check(shut == n, "%s: you can look into the shut room at %s, %s (%d of %d points shut)" % [what, win["at"], win["sill"], shut, n])
	else:
		_check(shut < n / 10, "%s: the window at %s, %s is shut at %d of %d points" % [what, win["at"], win["sill"], shut, n])

# The shape keeps off what stands round it: out of the rooms of a lower house (skins "cover", where the whole wall is still a box), under a
# flat roof, and no further out than 0.25 m where somebody could bump into it.
func _relief(b: Dictionary, w: Dictionary, key: String, cfg: Dictionary, set_name: String) -> void:
	var what := "%s %s" % [b["id"], key]
	var along_z := Depot6Works.axis_of(w) == "z"
	var out := 1.0 if w["side"] in ["N", "E"] else -1.0
	var cover := Depot6Skins.cover(b["id"], cfg, w["side"], w["c"], Depot6Works._mid(w))
	# a flat roof on the whole building, or on this lower part of it
	var flat: bool = (b["roofs"] as Array).all(func(r: Dictionary) -> bool: return r["kind"] == "flat" or float(r["y"]) > float(w["y"][1]) + 0.01)
	var far := 0.0
	var top := 0.0
	var inside := 0
	for z: Depot6Zone in _b.zones.values():
		for p: Dictionary in z.shapes:
			if p["set"] != set_name:
				continue
			var at := Transform3D(Basis(Vector3.UP, p["yaw"]), p["pos"])
			for v: Vector3 in p["layer"]["pos"]:
				var m := at * v
				var a := m.z if along_z else m.x
				top = maxf(top, m.y)
				if m.y < 10.0:
					far = maxf(far, ((m.x if along_z else m.z) - float(w["c"])) * out)
				if not cover.is_empty() and a > cover[0] + 0.01 and a < cover[1] - 0.01 and m.y > cover[2] + 0.01 and m.y < cover[3] - 0.01:
					inside += 1
	print("%s: stands out %.3f m below 10 m, up to %.3f m high" % [what, far, top])
	_check(far < 0.252, "%s: stands out %.3f m where one walks" % [what, far])
	_check(not flat or top < float(w["y"][1]), "%s: reaches into the roof, %.3f m" % [what, top])
	_under_arch(b, w, key, set_name)
	if cover.is_empty():
		return
	_check(inside == 0, "%s: %d points of the shape poke into the house in front of it" % [what, inside])
	var mid := Vector2((cover[0] + cover[1]) / 2.0, (cover[2] + cover[3]) / 2.0)
	_check(Depot6Works._seen(b, w, cfg).any(func(q: Array) -> bool: return q[0].x < mid.x and q[0].y > mid.x and q[2].x < mid.y and q[2].y > mid.y and q[1].is_equal_approx(Depot6Works.faces(w))), "%s: the wall behind the lower house is not whole" % what)

# Under an arched roof the cast beam (look "eave") ends inside the roof's slab all along: lower and the night shows over the wall, higher
# and it comes out of the roof's top.
func _under_arch(b: Dictionary, w: Dictionary, key: String, set_name: String) -> void:
	var looks: Dictionary = GameData.load_data("depot6/works_looks")[b["id"]]
	var look := looks.duplicate()
	look.merge(looks["walls"][key], true)
	var roof: Array = (b["roofs"] as Array).filter(func(r: Dictionary) -> bool: return r["kind"] == "arch")
	if roof.is_empty() or float(roof[0]["y"]) > float(w["y"][1]) + 0.01:   # none, or this wall is a lower part's: another roof
		return
	var q: Array = roof[0]["rect"]
	var t := float(Depot6Works.data()["roofT"])
	if look.get("arch", false):
		_up_to_arch(b, w, set_name, q, roof[0], t)
		return
	var step := (float(q[1]) - float(q[0])) / Depot6WorksRoofs.ARCH_N
	var n := 0
	var bad := 0
	var near := INF
	for v: Vector3 in _points(set_name, true):
		if v.y < float(w["y"][1]) + 0.01:
			continue
		var i := floorf((v.x - float(q[0])) / step)
		var ends := [0.0, 1.0].map(func(k: float) -> float: return Depot6WorksRoofs.arch_y(q[0] + (i + k) * step, q[0], q[1], roof[0]["y"], float(roof[0]["top"]) - t))
		var under := lerpf(ends[0], ends[1], (v.x - float(q[0])) / step - i)
		n += 1
		near = minf(near, v.y - under)
		bad += int(v.y < under + 0.01 or v.y > under + t - 0.05)
	print("%s %s: the beam under the arch goes %.3f m into the roof, %d points" % [b["id"], w["side"], near, n])
	_check(n > 10 and bad == 0, "%s %s: %d of %d points of the beam under the arch miss the roof" % [b["id"], w["side"], bad, n])

# An end wall that goes up into the arched roof (look "arch"): every 10 cm its one brick face is found from under the old top of the wall up
# into the roof's slab, in the wall's own plane, and nothing of it comes out of the roof's top. Behind it only the inner strip is drawn.
func _up_to_arch(b: Dictionary, w: Dictionary, set_name: String, q: Array, roof: Dictionary, t: float) -> void:
	var line: Array[Vector2] = []
	for i in Depot6WorksRoofs.ARCH_N + 1:
		var x := lerpf(q[0], q[1], float(i) / Depot6WorksRoofs.ARCH_N)
		line.append(Vector2(x, Depot6WorksRoofs.arch_y(x, q[0], q[1], roof["y"], float(roof["top"]) - t)))
	var step := line[1].x - line[0].x
	var under := func(x: float) -> float:
		var i := clampi(floori((x - line[0].x) / step), 0, Depot6WorksRoofs.ARCH_N - 1)
		return lerpf(line[i].y, line[i + 1].y, (x - line[i].x) / step)
	var pts := _points(set_name, true)
	var out := 1.0 if w["side"] == "N" else -1.0
	var high := 0
	for v in pts:
		high += int(v.y > under.call(v.x) + t - 0.05)
	_check(high == 0, "%s %s: %d points come out of the arched roof" % [b["id"], w["side"], high])
	var n := 0
	var open := 0
	var x := float(w["a"][0]) + 0.05
	while x < float(w["a"][1]):
		var top: float = under.call(x) + 0.02
		var y := float(w["y"][1]) - 0.05
		while y < top + 0.1:
			var h := minf(y, top)
			var from := Vector3(x + 0.0013, h, float(w["c"]) + out * 0.02)
			var to := Vector3(x + 0.0013, h, float(w["c"]) - out * 0.08)   # a brick gone is still shut at the back, 6 cm in
			n += 1
			var shut := false
			for k in range(0, pts.size(), 3):
				if Geometry3D.segment_intersects_triangle(from, to, pts[k], pts[k + 1], pts[k + 2]) != null:
					shut = true
					break
			open += int(not shut)
			y += 0.1
		x += 0.1
	print("%s %s: brick up to the arch, %d of %d spots open" % [b["id"], w["side"], open, n])
	_check(n > 800 and open == 0, "%s %s: the brick misses %d of %d spots under the arch" % [b["id"], w["side"], open, n])

# Two walls of the bogie hall stand on one line, the tall hall's and its annex's: each has a shape of its own, which claims that wall alone
# (skins "only" with from, to), and behind each only the inner strip is drawn. Where the annex's walls meet the hall's north wall, that one
# goes on whole behind them.
func _annex() -> void:
	var cfg: Dictionary = GameData.load_data("depot6/shells")
	var depth := float(Depot6Skins.of("halaWoz", cfg)["depth"])
	var b: Dictionary = (Depot6Works.data()["BUILDINGS"] as Array).filter(func(q: Dictionary) -> bool: return q["id"] == "halaWoz")[0]
	var west := _named(b, "W") + _named(b, "W@57")
	_check(west.size() == 2 and west[0] != west[1] and west[0]["c"] == west[1]["c"], "the bogie hall's west walls do not stand on one line any more")
	var sets := []
	for w: Dictionary in west:
		var own := Depot6Skins.pieces(Depot6Skins.of("halaWoz", cfg)).filter(func(p: Dictionary) -> bool:
			return (p["only"] as Array).any(func(q: Array) -> bool: return Depot6Skins._is(q, "W", w["c"], Depot6Works._mid(w))))
		_check(own.size() == 1, "halaWoz W %s: %d shapes claim it" % [w["a"], own.size()])
		sets += own.map(func(p: Dictionary) -> String: return p["set"])
		for q: Array in Depot6Works._seen(b, w, cfg):
			_check(is_equal_approx(q[1].x, float(w["c"]) + depth), "halaWoz W %s: more than the inner strip is drawn: %s" % [w["a"], q])
	_check(sets == ["works_halaWoz_w", "works_halaWoz_w-at57"], "the bogie hall's west walls do not have a shape each: %s" % [sets])
	var north: Dictionary = _named(b, "N")[0]
	for y: float in [1.0, 5.0]:
		var boxes := Depot6Works._seen(b, north, cfg).filter(func(q: Array) -> bool: return q[2].x < y and q[2].y > y)
		for x: float in [3.65, 3.95, 4.05, 4.15, 4.35]:
			_check(boxes.any(func(q: Array) -> bool: return q[0].x < x and q[0].y > x), "halaWoz N: a hole in the wall behind the annex at %.2f, %.1f" % [x, y])

# A stretch of bricks gone from a belt or a cornice is a black box from below: their courses run whole from pier to pier, window to window,
# unless the wall asks for gaps (belt_gaps, cornice_gaps in works_looks.json). Every 2 cm something must stand out there as far as the course does.
func _whole_courses(b: Dictionary, w: Dictionary, key: String, set_name: String) -> void:
	var what := "%s %s" % [b["id"], key]
	var looks: Dictionary = GameData.load_data("depot6/works_looks")[b["id"]]
	var look := looks.duplicate()
	look.merge(looks["walls"][key], true)
	var along_z := Depot6Works.axis_of(w) == "z"
	var out := 1.0 if w["side"] in ["N", "E"] else -1.0
	var lo := float(w["a"][0])
	var hi := float(w["a"][1])
	var piers := []   # [from, to] along the wall
	if look["piers"] != null:
		if (look["piers"] as Dictionary).has("at"):
			for q: Array in look["piers"]["at"]:
				piers.append([float(q[0]) - float(q[1]), float(q[0]) + float(q[1])])
		else:
			piers = [[lo, lo + 0.65], [hi - 0.65, hi]]
	var courses := []   # [what, height, how far out at least, where it may stop]
	var belt: Variant = look.get("belt")
	if belt != null and float(belt[0]) >= float(look.get("from", 0.0)) and float(look.get("belt_gaps", 0.0)) == 0.0:
		var stops := piers.duplicate()
		var holes: Array = (w.get("windows", []) as Array).map(Depot6Works.window_hole) + (w.get("free", []) as Array)
		for o: Dictionary in w.get("openings", []):
			var h := Depot6Works.hole_of(o)
			holes.append([h[0], h[1], h[2], float(h[3]) + 0.42])   # with the beam over it
		for c: Array in GameData.load_data("depot6/works_walks")["collars"]:
			var near: Array = c.slice(0, 2) if along_z else c.slice(4, 6)
			var along: Array = c.slice(4, 6) if along_z else c.slice(0, 2)
			if minf(absf(near[0] - float(w["c"])), absf(near[1] - float(w["c"]))) < 0.02 and float(along[0]) < hi and float(along[1]) > lo:
				holes.append([c[4], c[5], c[2], c[3]] if along_z else [c[0], c[1], c[2], c[3]])
		if look.has("cover"):
			holes.append(look["cover"])
		for h: Array in holes:
			if float(h[2]) - 0.15 < float(belt[1]) and float(h[3]) + 0.05 > float(belt[0]):
				stops.append([h[0], h[1]])
		courses.append(["belt, lower course", float(belt[0]) + 0.06, 0.05, stops])
		courses.append(["belt, upper course", (float(belt[0]) + 0.12 + float(belt[1])) / 2.0, 0.1, stops])
	if float(look.get("cornice_gaps", 0.0)) == 0.0:
		for q: Array in look.get("cornice", []):
			courses.append(["cornice, %.2f m under the top" % q[0], float(w["y"][1]) - (float(q[0]) + float(q[1])) / 2.0, float(q[2]), piers if float(q[2]) < 0.25 else []])
	if courses.is_empty():
		return
	var pts := _points(set_name, true)
	for c: Array in courses:
		var bars := []   # [from, to] of every triangle that faces out there, cut at this height
		for k in range(0, pts.size() - 2, 3):
			var t := [pts[k], pts[k + 1], pts[k + 2]]
			if t.any(func(v: Vector3) -> bool: return ((v.x if along_z else v.z) - float(w["c"])) * out < float(c[2]) - 0.01):
				continue
			var cut := []
			for i in 3:
				var p: Vector3 = t[i]
				var q: Vector3 = t[(i + 1) % 3]
				if (p.y > c[1]) != (q.y > c[1]):
					var m := p.lerp(q, (float(c[1]) - p.y) / (q.y - p.y))
					cut.append(m.z if along_z else m.x)
			if cut.size() == 2:
				bars.append([minf(cut[0], cut[1]), maxf(cut[0], cut[1])])
		var stops: Array = c[3].duplicate()
		stops.sort_custom(func(p: Array, q: Array) -> bool: return p[0] < q[0])
		stops.append([hi, hi])
		var x := lo
		var gone := []   # [from, to] of every gap
		var asked := 0
		for s: Array in stops:
			if float(s[0]) - x > 0.35:   # the builder leaves out what is shorter than 0.3 m
				var a := x + 0.03
				while a < float(s[0]) - 0.03:
					asked += 1
					if not bars.any(func(q: Array) -> bool: return a > q[0] - 0.002 and a < q[1] + 0.002):
						if gone.is_empty() or a - float(gone[-1][1]) > 0.03:
							gone.append([a, a])
						gone[-1][1] = a
					a += 0.02
			x = maxf(x, float(s[1]))
		print("%s: %s: %d gaps at %d points %s" % [what, c[0], gone.size(), asked, gone.map(func(q: Array) -> String: return "%.2f..%.2f" % q)])
		_check(asked > 50, "%s: %s: only %d points asked" % [what, c[0], asked])
		_check(gone.is_empty(), "%s: %s has %d gaps, like black boxes from below" % [what, c[0], gone.size()])

# Every corner of one baked set as it stands on the map; tris = three in a row for each triangle.
func _points(set_name: String, tris: bool = false) -> PackedVector3Array:
	var out := PackedVector3Array()
	for z: Depot6Zone in _b.zones.values():
		for p: Dictionary in z.shapes:
			if p["set"] == set_name:
				var at := Transform3D(Basis(Vector3.UP, p["yaw"]), p["pos"]) * (p["layer"]["pos"] as PackedVector3Array)
				if not tris:
					out.append_array(at)
					continue
				for i: int in p["layer"]["idx"]:
					out.append(at[i])
	return out

func _hard(at: Vector3) -> bool:
	var q := PhysicsPointQueryParameters3D.new()
	q.position = at
	return not _b.get_world_3d().direct_space_state.intersect_point(q).is_empty()

# The baked roofs (#1175) are look only: they stay over the plain ceiling the game still draws, between the stepped gables, and their
# cornice and eave stand out no further than they should. The colliders are the flat boxes of works.json as before.
func _roofs() -> void:
	for b: Dictionary in Depot6Works.data()["BUILDINGS"]:
		var look := Depot6WorksRoofs.look(b["id"])
		if look.is_empty():
			continue
		if b["id"] == "halaWoz":
			_arched_roof(b, look)
			continue
		if b["id"] == "sklad2":   # three flat roofs and a shaft (#1272): depot6_magazyn_test.gd
			continue
		if b["id"] in ["stolowka", "laznia"]:
			_tarred_roof(b, look)
			continue
		var r: Dictionary = b["roofs"][0]
		var q: Array = r["rect"]
		var wall: Array = b["rect"]
		var y := float(r["y"])
		var t := float(Depot6Works.data()["roofT"])
		var flat: bool = r["kind"] == "flat"
		var half: float = (q[1] - q[0]) / 2.0
		var box := AABB()
		var inside := 0
		var pts := _points("roofs_%s" % b["id"])
		_check(not pts.is_empty(), "%s has no baked roof" % b["id"])
		for p in pts:
			box = AABB(p, Vector3.ZERO) if box.size == Vector3.ZERO and box.position == Vector3.ZERO else box.expand(p)
			if p.x < wall[0] + 0.01 or p.x > wall[1] - 0.01 or p.z < wall[2] + 0.4 or p.z > wall[3] - 0.4:
				continue
			var under: float = y if flat else lerpf(float(r["ridge"]), y, absf(p.x - (q[0] + q[1]) / 2.0) / half)
			inside += int(p.y < under + float(look["inner"]))
		print("%s roof: x %.2f..%.2f, y %.2f..%.2f, z %.2f..%.2f" % [b["id"], box.position.x, box.end.x, box.position.y, box.end.y, box.position.z, box.end.z])
		_check(inside == 0, "%s: %d points of the roof come through the ceiling" % [b["id"], inside])
		_check(box.position.y > y - 0.35 and box.end.y < (y if flat else float(r["ridge"])) + 1.0, "%s: the roof reaches from %.2f to %.2f m" % [b["id"], box.position.y, box.end.y])
		var free := range(4).map(func(i: int) -> bool: return absf(float(q[i]) - float(wall[i])) > 0.01)   # W, E, S, N: does the plain roof hang over there, or does a higher wall stand there?
		if flat:   # the cast cornice may stand out of the wall, this far, on all free sides alike ("out": a plain slab edge, #1273)
			var far: Array = look.get("out", [0.48, 0.6])
			var outs := [wall[0] - box.position.x, box.end.x - wall[1], wall[2] - box.position.z, box.end.z - wall[3]]
			for i in 4:
				_check(outs[i] > far[0] and outs[i] < far[1] if free[i] else absf(outs[i]) < 0.05, "%s: the cornice stands out %.2f m" % [b["id"], outs[i]])
		else:
			_check(box.position.z > wall[2] and box.end.z < wall[3], "%s: the roof comes out through a gable" % b["id"])
			_check(wall[0] - box.position.x < 0.65 and box.end.x - wall[1] < 0.2, "%s: the eaves stand out too far" % b["id"])
		var mid := Vector3((q[0] + q[1]) / 2.0, y, (q[2] + q[3]) / 2.0)
		_check(_hard(mid + Vector3.UP * (t - 0.02)) and not _hard(mid + Vector3.UP * (t + 0.03)) and not _hard(mid + Vector3.DOWN * 0.03), "%s: the roof's collider is another one" % b["id"])
		var edge := Vector2(q[0], -1.0) if free[0] else Vector2(q[1], 1.0)
		_check(_hard(Vector3(edge.x - 0.02 * edge.y, y + 0.1, mid.z)) and not _hard(Vector3(edge.x + 0.03 * edge.y, y + 0.1, mid.z)), "%s: the roof's collider ends elsewhere" % b["id"])

# The canteen's and the baths' roofs (#1274): tar paper that ends under the tin of the walls' shapes, over the plain ceiling. The baths' plain
# roof begins 0.3 m from the canteen's wall: there the shape is the roof and the ceiling, without a gap.
func _tarred_roof(b: Dictionary, look: Dictionary) -> void:
	var r: Dictionary = b["roofs"][0]
	var q: Array = r["rect"]
	var wall: Array = b["rect"]
	var y := float(r["y"])
	var t := float(Depot6Works.data()["roofT"])
	var box := AABB()
	var inside := 0
	var pts := _points("roofs_%s" % b["id"])
	_check(not pts.is_empty(), "%s has no baked roof" % b["id"])
	for p in pts:
		box = AABB(p, Vector3.ZERO) if box.size == Vector3.ZERO and box.position == Vector3.ZERO else box.expand(p)
		inside += int(p.z > float(q[2]) + 0.1 and p.y < y + float(look["inner"]))
	var high: float = look["stack"]["top"] if look.has("stack") else y + t + 0.85
	print("%s roof: x %.2f..%.2f, y %.2f..%.2f, z %.2f..%.2f" % [b["id"], box.position.x, box.end.x, box.position.y, box.end.y, box.position.z, box.end.z])
	_check(inside == 0, "%s: %d points of the roof come through the ceiling" % [b["id"], inside])
	_check(box.end.y < high + 0.01, "%s: the roof reaches up to %.2f m" % [b["id"], box.end.y])
	_check(box.position.x > q[0] and box.end.x < q[1] and box.position.z > minf(q[2], float(wall[2]) - 0.01) and box.end.z < q[3], "%s: the roof stands out over its edge" % b["id"])
	if look.has("higher"):
		var tris := _points("roofs_%s" % b["id"], true)
		for x: float in [wall[0] + 0.5, (wall[0] + wall[1]) / 2.0 + 0.1, wall[1] - 0.5]:
			for z: float in [wall[2] + 0.02, wall[2] + 0.2, float(q[2]) + Depot6WorksRoofs.INSET]:
				var at := {}   # the heights at which a plumb line meets the shape
				for i in range(0, tris.size(), 3):
					var hit = Geometry3D.segment_intersects_triangle(Vector3(x, y - 1.0, z), Vector3(x, y + 1.0, z), tris[i], tris[i + 1], tris[i + 2])
					if hit != null:
						at["ceiling" if absf(hit.y - y) < 0.01 else "roof"] = true
				_check(at.size() == 2, "%s: only %s over x %.1f, z %.2f" % [b["id"], at.keys(), x, z])
	var mid := Vector3((q[0] + q[1]) / 2.0, y, (q[2] + q[3]) / 2.0)
	_check(_hard(mid + Vector3.UP * (t - 0.02)) and not _hard(mid + Vector3.UP * (t + 0.03)) and not _hard(mid + Vector3.DOWN * 0.03), "%s: the roof's collider is another one" % b["id"])
	_check(_hard(Vector3(q[0] + 0.02, y + 0.1, mid.z)) and not _hard(Vector3(q[0] - 0.03, y + 0.1, mid.z)), "%s: the roof's collider ends elsewhere" % b["id"])

# The bogie hall's gates (#1177): the leaves are baked shapes, their colliders the plain boards they were (written out here as they stood
# before: a change of them must be meant), and no shape leaves its board by more than the limits.
const LEAVES := {   # piece -> [middle, size]: gate 1, gate 2 with its northern leaf open outwards, gate 3
	"g1_s": [Vector3(-3.8, 2.7, 27.225), Vector3(0.06, 5.36, 1.55)], "g1_n": [Vector3(-3.8, 2.7, 28.775), Vector3(0.06, 5.36, 1.55)],
	"g2_s": [Vector3(-3.8, 2.7, 34.225), Vector3(0.06, 5.36, 1.55)], "g2_n": [Vector3(-4.775, 2.7, 36.61), Vector3(1.55, 5.36, 0.06)],
	"g3_s": [Vector3(-3.8, 2.7, 41.225), Vector3(0.06, 5.36, 1.55)], "g3_n": [Vector3(-3.8, 2.7, 42.775), Vector3(0.06, 5.36, 1.55)],
}

func _gate_leaves() -> void:
	for piece: String in LEAVES:
		var board := AABB((LEAVES[piece][0] as Vector3) - (LEAVES[piece][1] as Vector3) / 2.0, LEAVES[piece][1])
		var solid := 0
		var pts := PackedVector3Array()
		var idx := PackedInt32Array()
		for z: Depot6Zone in _b.zones.values():
			solid += z.boxes.filter(func(q: Array) -> bool: return (q[0] as Vector3).distance_to(LEAVES[piece][0]) < 0.001 and (q[1] as Vector3).distance_to(LEAVES[piece][1]) < 0.001 and q[2] == 0.0 and q[3] == 0.0).size()
			for p: Dictionary in z.shapes:
				if p["set"] == "works_gates" and p["piece"] == piece:
					pts.append_array(Transform3D(Basis(Vector3.UP, p["yaw"]), p["pos"]) * (p["layer"]["pos"] as PackedVector3Array))
					idx.append_array(p["layer"]["idx"])
		_check(solid == 1, "gate leaf %s: %d colliders where its board stood" % [piece, solid])
		for why in leaf_faults(board, pts, idx):
			_check(false, "gate leaf %s: %s" % [piece, why])
		# the same leaf 5 cm aside or a little short must be caught, or this check is worth nothing
		_check(not leaf_faults(board, Transform3D(Basis(), Vector3(0.05, 0, 0.05)) * pts, idx).is_empty(), "a gate leaf standing 5 cm aside goes unseen")
		_check(not leaf_faults(board, Transform3D(Basis.from_scale(Vector3(1, 0.99, 1)), Vector3.ZERO) * pts, idx).is_empty(), "a gate leaf 5 cm short goes unseen")
	var all := 0
	for z: Depot6Zone in _b.zones.values():
		all += z.shapes.filter(func(p: Dictionary) -> bool: return p["set"] == "works_gates").size()
	_check(all == LEAVES.size(), "%d baked gate leaves stand in the map" % all)

# What is wrong with a leaf in its board: it ends where the board ends on all four edges; its faces stay within 4 cm of it, only small iron
# (hinges, handle, bolt: no triangle longer than 40 cm) may reach 7 cm.
static func leaf_faults(board: AABB, pts: PackedVector3Array, idx: PackedInt32Array) -> Array[String]:
	var out: Array[String] = []
	if pts.is_empty():
		return ["no shape"] as Array[String]
	var box := AABB(pts[0], Vector3.ZERO)
	for p in pts:
		box = box.expand(p)
	var thin := 0 if board.size.x < board.size.z else 2
	for axis in [1, 2 - thin]:
		if absf(box.position[axis] - board.position[axis]) > 0.002 or absf(box.end[axis] - board.end[axis]) > 0.002:
			out.append("it runs %.3f..%.3f, its board %.3f..%.3f" % [box.position[axis], box.end[axis], board.position[axis], board.end[axis]])
	for i in range(0, idx.size(), 3):
		var tri := [pts[idx[i]], pts[idx[i + 1]], pts[idx[i + 2]]]
		var long := maxf((tri[0] as Vector3).distance_to(tri[1]), maxf((tri[1] as Vector3).distance_to(tri[2]), (tri[2] as Vector3).distance_to(tri[0])))
		var limit := 0.071 if long < 0.4 else 0.041
		for p: Vector3 in tri:
			var off := maxf(board.position[thin] - p[thin], p[thin] - board.end[thin])
			if off > limit:
				out.append("%.3f m out of its board at %s" % [off, p])
				return out
	return out

# The bogie hall's roofs (#1177): an arch and the annex's flat roof, in one set. Straight down on every spot of both the felt lies within 3 cm of the
# collider's top (a curled edge up to 6 cm higher); round the walls the under side lies on the line the walls were baked to; the
# vents keep to the plain ones' outline; under the shape the plain ceiling starts exactly where that under side ends.
func _arched_roof(b: Dictionary, look: Dictionary) -> void:
	var t := float(Depot6Works.data()["roofT"])
	var arch: Dictionary = b["roofs"][0]
	var flat: Dictionary = b["roofs"][1]
	var q: Array = arch["rect"]
	var wall: Array = b["rects"][0]
	var line: Array[Vector2] = []
	for i in Depot6WorksRoofs.ARCH_N + 1:
		var x := lerpf(q[0], q[1], float(i) / Depot6WorksRoofs.ARCH_N)
		line.append(Vector2(x, Depot6WorksRoofs.arch_y(x, q[0], q[1], arch["y"], float(arch["top"]) - t)))
	var under := func(x: float) -> float:
		var i := clampi(floori((x - line[0].x) / (line[1].x - line[0].x)), 0, Depot6WorksRoofs.ARCH_N - 1)
		return lerpf(line[i].y, line[i + 1].y, (x - line[i].x) / (line[i + 1].x - line[i].x))
	var pts := _points("roofs_halaWoz", true)
	_check(pts.size() > 1000 and pts.size() / 3 <= 1500, "halaWoz roof: %d triangles" % (pts.size() / 3))
	var mid: float = (q[0] + q[1]) / 2.0
	var vent := func(x: float, z: float, m: float) -> bool: return absf(x - mid) < m and (arch["vents"] as Array).any(func(v: float) -> bool: return absf(z - v) < m)
	var out := [0, 0]   # spots looked at, spots where the felt is missing or off
	var near := [9.0, -9.0]
	for f: Array in [[q, 0.43], [flat["rect"], 0.27]]:
		var fr: Array = f[0]
		var x := float(fr[0]) + 0.021
		while x < float(fr[1]):
			var z := float(fr[2]) + 0.033
			while z < float(fr[3]):
				if f[0] != q and z < 55.35 or f[0] == q and vent.call(x, z, 0.9):   # turned up against the hall; under a vent
					z += f[1]
					continue
				var want: float = (under.call(x) if f[0] == q else float(flat["y"])) + t
				var hit := _down_on(pts, Vector2(x, z), want + 0.5)
				out[0] += 1
				near = [minf(near[0], hit - want), maxf(near[1], hit - want)]
				out[1] += int(hit < want - 0.03 or hit > want + 0.065)
				z += f[1]
			x += f[1]
	print("halaWoz roof: %d spots of arch and annex, felt %.3f..%.3f m from the collider's top, %d triangles" % [out[0], near[0], near[1], pts.size() / 3])
	_check(out[0] > 2000 and out[1] == 0, "halaWoz roof: the felt misses %d of %d spots" % [out[1], out[0]])
	# seen from below, round the walls: the under side, 2 cm inside the walls' faces and 10 cm outside them
	var bad := 0
	var n := 0
	for e: float in [-0.1, 0.02]:
		var spots: Array[Vector2] = []
		for i in 60:
			spots.append(Vector2(wall[0] + e, lerpf(wall[2] - 0.2, wall[3] + 0.2, i / 59.0)))
			spots.append(Vector2(wall[1] - e, lerpf(wall[2] - 0.2, wall[3] + 0.2, i / 59.0)))
			spots.append(Vector2(lerpf(wall[0] - 0.2, wall[1] + 0.2, i / 59.0) + 0.0017, wall[2] + e))
			spots.append(Vector2(lerpf(wall[0] - 0.2, wall[1] + 0.2, i / 59.0) + 0.0017, wall[3] - e))
		for p in spots:
			n += 1
			bad += int(absf(_up_on(pts, p, float(arch["y"]) - 0.6) - under.call(p.x)) > 0.004)
	_check(bad == 0, "halaWoz roof: the under side is off the walls' line at %d of %d spots" % [bad, n])
	var far := 0
	for p in pts:
		if p.y < float(arch["y"]) - 1.0:   # the annex's
			far += int(p.x < float(flat["rect"][0]) - 0.1 or p.x > float(flat["rect"][1]) + 0.1 or p.z < float(flat["rect"][2]) - 0.01 or p.z > float(flat["rect"][3]) + 0.1 or p.y < float(flat["y"]) - 0.05 or p.y > float(flat["y"]) + t + 0.25)
			continue
		if vent.call(p.x, p.z, 1.0) and p.y > under.call(p.x) + t + 0.1:
			far += int(not vent.call(p.x, p.z, 0.852) or p.y > under.call(mid) + t + 0.9)
		else:
			far += int(p.x < q[0] - 0.1 or p.x > q[1] + 0.1 or p.z < q[2] - 0.1 or p.z > q[3] + 0.1 or p.y < float(arch["y"]) - 0.2 or p.y > under.call(clampf(p.x, q[0], q[1])) + t + 0.065)
	_check(far == 0, "halaWoz roof: %d corners stand out of its outline" % far)
	# the plain ceiling: from wall to wall, its under side on the same line, thinner than the shape
	var c := Depot6WorksRoofs._between(PackedVector2Array(line), wall[0] + Depot6WorksRoofs.INSET, wall[1] - Depot6WorksRoofs.INSET)
	_check(is_equal_approx(c[0].x, wall[0] + Depot6WorksRoofs.INSET) and is_equal_approx(c[c.size() - 1].x, wall[1] - Depot6WorksRoofs.INSET), "halaWoz: the ceiling ends at %s" % [c])
	for p in c:
		_check(absf(p.y - under.call(p.x)) < 0.001, "halaWoz: the ceiling is off the arch at %.2f" % p.x)
	_check(float(look["inner"]) < t - 0.1, "halaWoz: the ceiling comes through the felt")
	# colliders as before: the slab along the arch, the annex's box, nothing at a vent
	for p: Vector2 in [Vector2(-4.25, 30), Vector2(-3.1, 41), Vector2(0.4, 35), Vector2(2.2, 52), Vector2(7.9, 45), Vector2(8.75, 55.2)]:
		var i := clampi(floori((p.x - line[0].x) / (line[1].x - line[0].x)), 0, Depot6WorksRoofs.ARCH_N - 1)
		var top := maxf(line[i].y, line[i + 1].y) + t
		_check(_hard(Vector3(p.x, top - 0.02, p.y)) and not _hard(Vector3(p.x, top + 0.03, p.y)) and not _hard(Vector3(p.x, minf(line[i].y, line[i + 1].y) - 0.03, p.y)), "halaWoz: the arch's collider is another one at %s" % p)
	_check(not _hard(Vector3(mid, float(arch["top"]) + 0.4, arch["vents"][1])), "halaWoz: a vent got a collider")
	_check(not _hard(Vector3(-4.35, 7.3, 40)) and not _hard(Vector3(8.85, 7.3, 40)) and not _hard(Vector3(2, 8.9, 25.65)), "halaWoz: the arch's collider ends elsewhere")
	var fy := float(flat["y"])
	_check(_hard(Vector3(0, fy + t - 0.02, 58)) and not _hard(Vector3(0, fy + t + 0.03, 58)) and _hard(Vector3(-4.28, fy + 0.1, 58)) and not _hard(Vector3(-4.33, fy + 0.1, 58)), "halaWoz: the annex roof's collider is another one")

# The highest point of these triangles on the vertical line through x, z, not above `from`; -99 = none. Only front faces: what the player sees from there.
func _down_on(pts: PackedVector3Array, at: Vector2, from: float) -> float:
	return _through(pts, at, func(y: float, best: float) -> bool: return y <= from and y > best, -99.0, 1.0)

func _up_on(pts: PackedVector3Array, at: Vector2, from: float) -> float:
	return _through(pts, at, func(y: float, best: float) -> bool: return y >= from and y < best, 99.0, -1.0)

func _through(pts: PackedVector3Array, at: Vector2, better: Callable, best: float, face: float) -> float:
	for k in range(0, pts.size(), 3):
		var a := pts[k]
		var b := pts[k + 1]
		var c := pts[k + 2]
		if maxf(a.x, maxf(b.x, c.x)) < at.x or minf(a.x, minf(b.x, c.x)) > at.x or maxf(a.z, maxf(b.z, c.z)) < at.y or minf(a.z, minf(b.z, c.z)) > at.y:
			continue
		if (c - a).cross(b - a).y * face <= 0.0:   # Godot's front is clockwise
			continue
		var w := Geometry2D.point_is_inside_triangle(at, Vector2(a.x, a.z), Vector2(b.x, b.z), Vector2(c.x, c.z))
		if not w:
			continue
		var hit: Variant = Plane(a, b, c).intersects_ray(Vector3(at.x, 100.0, at.y), Vector3.DOWN)
		if hit != null and better.call(hit.y, best):
			best = hit.y
	return best

# Ours narrows to the top and is as wide as ever on the floor; its collider is still the straight one. The foundry's is the plain cylinder it was.
func _chimneys() -> void:
	var list: Array = GameData.load_data("depot6/buildings")["CHIMNEYS"]
	var c: Array = list[0]
	var look := Depot6WorksRoofs.look("chimney")
	var h := 35.0
	var wide := {}   # metre -> the radius of the bricks there
	var top := 0.0
	var far := 0.0
	for p in _points("roofs_chimney"):
		var r := Vector2(p.x - c[0], p.z - c[1]).length()
		top = maxf(top, p.y)
		far = maxf(far, r if p.y < 17.0 else 0.0)
		for y: float in [0.0] + (look["hoops"] as Array):
			if absf(p.y - y) < 0.002:
				wide[y] = minf(wide.get(y, INF), r)
	print("chimney: radius %s, top %.2f, %.2f at most in the hall" % [wide, top, far])
	_check(absf(top - h) < 0.01, "the chimney is %.2f m high" % top)
	_check(absf(wide.get(0.0, 0.0) - float(c[2])) < 0.01, "the chimney's foot is %.2f m round" % wide.get(0.0, 0.0))
	_check(wide.size() >= 8, "only %d joints of the shaft found" % wide.size())
	var last := INF
	for y: float in [0.0] + (look["hoops"] as Array):
		if wide.has(y):
			_check(wide[y] < last, "the chimney does not taper at %.1f m" % y)
			last = wide[y]
	_check(last < 1.22, "the chimney is still %.2f m wide near its top" % last)
	_check(far < 1.62, "something on the shaft stands out %.2f m in the hall" % far)
	for y: float in [18.5, 26.0, 34.9]:
		for d: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.BACK, Vector3.FORWARD]:
			var at := Vector3(c[0], y, c[1])
			_check(_hard(at + d * 1.47) and not _hard(at + d * 1.53), "the chimney's collider is another one at %.1f m" % y)
	_check(not _hard(Vector3(c[0], h + 0.03, c[1])), "the chimney's collider is too high")
	var f: Array = list[1]
	var seen := 0
	for mi: MeshInstance3D in _b.zone_nodes["foundry"].find_children("*", "MeshInstance3D", true, false):
		if not (mi.global_transform * mi.get_aabb()).grow(0.1).has_point(Vector3(f[0], 27.9, f[1])):
			continue
		for i in mi.mesh.get_surface_count():
			for v: Vector3 in mi.mesh.surface_get_arrays(i)[Mesh.ARRAY_VERTEX]:
				var p := mi.global_transform * v
				if p.y > 27.0 and Vector2(p.x - f[0], p.z - f[1]).length() < 3.0:
					seen += 1
					_check(absf(p.y - 28.0) < 0.01 and absf(Vector2(p.x - f[0], p.z - f[1]).length() - float(f[2])) < 0.01, "the foundry's chimney has a corner at %s" % p)
	_check(seen >= 24, "the foundry's chimney has only %d corners at its top" % seen)
	_check(_hard(Vector3(f[0] + 1.07, 27.9, f[1])) and not _hard(Vector3(f[0] + 1.13, 27.9, f[1])), "the foundry's chimney has another collider")

# No trunk before the garages, in a gateway, or against a wall with windows.
func _growth() -> void:
	var clear := [Rect2(9.0, 77.0, 8.5, 48.0), Rect2(-78.0, 115.0, 14.0, 10.0)]
	for d: Array in GameData.load_data("depot6/halls/works/buildings")["ITEMS"].reduce(func(all: Array, it: Dictionary) -> Array: return all + it["doors"], []):
		clear.append(Rect2(minf(d[0], d[2]), minf(d[1], d[3]), absf(d[2] - d[0]), absf(d[3] - d[1])).grow(1.6))
	for r: Dictionary in Depot6Works.rects():
		clear.append(Rect2(r["x0"], r["z0"], r["x1"] - r["x0"], r["z1"] - r["z0"]).grow(0.5))
	for b: Array in (_b.zones["trees"] as Depot6Zone).boxes:
		var at := Vector2(b[0].x, b[0].z)
		for r: Rect2 in clear:
			_check(not r.has_point(at), "a tree at %s stands in the way" % at)

func _path(a: Vector3, b: Vector3) -> PackedVector3Array:
	return Depot6Nav.path_on(_map, a, b)  # as in the game: the plain call gives up after 4096 polygons

func _rooms() -> void:
	for b: Dictionary in Depot6Works.data()["BUILDINGS"]:
		for r: Dictionary in b["rooms"]:
			if r["id"] == "mag_rampa":
				continue
			var q: Array = r["rect"]
			var y: float = maxf(float(r["y"][0]), 0.05)
			var best := INF
			for u: float in [0.2, 0.35, 0.5, 0.65, 0.8]:  # some spot of the room: the middle may be a stair hole
				for v: float in [0.2, 0.35, 0.5, 0.65, 0.8]:
					var p := Vector3(lerpf(q[0], q[1], u), y, lerpf(q[2], q[3], v))
					var way := _path(OUT, p)
					if not way.is_empty():
						best = minf(best, way[-1].distance_to(p))
				if best < 0.3:
					break
			if r.get("closed", false):
				_check(best > 0.3, "the shut room %s can be walked into" % r["id"])
			else:
				_check(best < 0.3, "no way into %s (%.2f m short)" % [r["id"], best])

func _doors() -> void:
	var doors: Depot6Doors = _b.swing_doors
	var mine := func(p: Vector3) -> bool: return Depot6Works.rects().any(func(r: Dictionary) -> bool: return p.x > r["x0"] - 0.1 and p.x < r["x1"] + 0.1 and p.z > r["z0"] - 0.1 and p.z < r["z1"] + 0.1)
	var n := doors.doors.filter(func(d: SwingDoor) -> bool: return mine.call(d.middle())).size()
	_check(n == (_b.works["gaps"] as Array).size(), "%d leaves for %d doorways" % [n, (_b.works["gaps"] as Array).size()])
	for g: Dictionary in doors.skipped:
		_check(g["from"] != "works", "a doorway without a leaf at %s %.2f, y %.1f" % [g["axis"], g["a"], g["y"]])
	for d: SwingDoor in _b.works["locked_doors"]:
		_check(d.interactable.prompt_text == "Zamknięte" and not d.is_open(), "%s does not say that it is shut" % d.name)
		_check(not doors.doors.has(d), "%s can be opened" % d.name)

# On foot along the guards' path, straight from corner to corner.
func _walk(what: String, from: Vector3, to: Vector3) -> void:
	var way := _path(from, to)
	if way.is_empty() or way[-1].distance_to(to) > 0.5:
		_check(false, "%s: no way (ends at %s)" % [what, way[-1] if not way.is_empty() else null])
		return
	await _follow(what, way, to)

func _follow(what: String, way: PackedVector3Array, to: Vector3) -> void:
	_player.global_position = way[0] + Vector3.UP * 0.1
	_player.velocity = Vector3.ZERO
	await _ticks(5)
	Input.action_press("move_forward")
	var i := 1
	var still := 0
	while i < way.size() and still < 240:
		var p := _player.global_position
		var d := Vector2(way[i].x - p.x, way[i].z - p.z)
		if d.length() < (0.12 if still < 60 else 0.3):  # a corner the wall keeps the body off counts as turned
			i += 1
			still = 0
			continue
		still += 1
		_player.rotation.y = atan2(-d.x, -d.y)
		await physics_frame
	Input.action_release("move_forward")
	await _ticks(5)
	var end := _player.global_position
	_check(end.distance_to(to) < 0.8, "%s: got stuck at %s on the way to %s" % [what, end, to])

# The walkways high in the halls (a workman's way, not an obstacle course): on foot from end to end without a jump. The broken bridges
# are dead ends that nobody can jump, a side without a railing lets you fall, and the grating rings.
func _high() -> void:
	var lines := {
		"boiler house, round": [Vector3(-4.0, 7, 91.0), Vector3(-4.0, 7, 85.8), Vector3(-11.42, 7, 85.8), Vector3(-11.42, 7, 89.4), Vector3(-13.0, 7, 89.4)],
		"boiler house, under the roof": [Vector3(-4.0, 10.4, 86.6), Vector3(-4.0, 10.4, 93.5), Vector3(-12.6, 10.4, 93.5)],
		"power station, round": [Vector3(-2.0, 8, 91.5), Vector3(-2.0, 8, 84.5), Vector3(5.77, 8, 84.5), Vector3(5.77, 8, 88.75), Vector3(7.0, 8, 88.75)],
		"power station, under the roof": [Vector3(-2.0, 12.5, 83.7), Vector3(-2.0, 12.5, 80.3), Vector3(6.6, 12.5, 80.3)],
	}
	for what: String in lines:
		await _follow(what, PackedVector3Array(lines[what]), lines[what][-1])
		_check(_player.stealth.surface == "metal", "%s: the grating does not ring" % what)
	for e: Dictionary in GameData.load_data("depot6/halls/works/levels")["ELEVATED"]:
		var r: Dictionary = e["rect"]
		_check(minf(float(r["x1"]) - float(r["x0"]), float(r["z1"]) - float(r["z0"])) > 0.75 or String(e["label"]).contains("zerwany"), "%s is a beam, not a walkway" % e["id"])
	await _leap("boiler house", Vector3(-13.2, 7, 89.4), Vector3(-10.7, 7, 89.4))
	await _leap("boiler house, back", Vector3(-3.7, 7, 89.4), Vector3(-5.0, 7, 89.4))
	await _leap("power station", Vector3(-2.3, 8, 88.75), Vector3(-0.6, 8, 88.75))
	await _leap("power station, back", Vector3(7.3, 8, 88.75), Vector3(5.2, 8, 88.75))
	await _leap("off the hoist walkway", Vector3(-6.5, 10.4, 93.3), Vector3(-6.5, 10.4, 93.9))
	await _leap("through the lost railing", Vector3(-7.9, 7, 85.6), Vector3(-7.9, 7, 86.3))

# The deck of the standing crane (#1177): up one ladder, across, down the other, and back the other way; a floor under every
# step of the deck, its sides hold you, and no part of the crane is where a climber's head goes.
func _crane() -> void:
	var lv := GameData.load_data("depot6/halls/works/levels")
	var deck: Dictionary = (lv["ELEVATED"] as Array).filter(func(e: Dictionary) -> bool: return e["id"] == "wozSuw")[0]
	var r := Depot6Levels.rect(deck["rect"])
	var h := float(deck["h"])
	var space := _b.get_world_3d().direct_space_state
	var holes := 0
	var rays := 0
	for i in int(r.size.x / 0.1) - 1:
		for j in int(r.size.y / 0.1) - 1:
			var at := Vector3(r.position.x + 0.1 * (i + 1), h, r.position.y + 0.1 * (j + 1))
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.05, at + Vector3.DOWN * 0.3, 1))
			rays += 1
			holes += int(hit.is_empty() or absf((hit["position"] as Vector3).y - h) > 0.02)
	print("crane deck: floor under %d of %d points" % [rays - holes, rays])
	_check(holes == 0, "the crane deck: no floor at %d of %d points" % [holes, rays])
	var ends := {}  # id -> the Ladder node
	for l: Dictionary in _b.levels["ladders"]:
		if l["id"] in ["drSuwW", "drSuwE"]:
			for n: Node in _b.find_children("*", "Node3D", true, false):
				if n is Ladder and (n as Ladder).base.is_equal_approx(l["base"]):
					ends[l["id"]] = n
	_check(ends.size() == 2, "the crane's ladders are not there")
	if ends.size() != 2:
		return
	var crane: Dictionary = (Depot6Works.data()["BUILDINGS"] as Array).filter(func(b: Dictionary) -> bool: return b["id"] == "halaWoz")[0]["crane"]
	for l: Ladder in ends.values():
		var y := l.base.y
		while y <= l.top_y:
			var body := AABB(Vector3(l.base.x - 0.35, y, l.base.z - 0.35), Vector3(0.7, 1.85, 0.7))
			for id: String in crane:
				for q: Array in crane[id]["boxes"]:
					_check(not body.intersects(AABB(Vector3(q[0], q[2], q[4]), Vector3(q[1] - q[0], q[3] - q[2], q[5] - q[4]))), "a climber at %s hits the crane's %s" % [Vector3(l.base.x, y, l.base.z), id])
			y += 0.1
	for way: Array in [["drSuwW", "drSuwE"], ["drSuwE", "drSuwW"]]:
		var up: Ladder = ends[way[0]]
		var down: Ladder = ends[way[1]]
		_heal()
		await _climb("%s, up" % way[0], up, "move_forward", up.base)
		_check(absf(_player.global_position.y - h) < 0.1 and r.has_point(Vector2(_player.global_position.x, _player.global_position.z)), "%s: the climb ends at %s, not on the deck" % [way[0], _player.global_position])
		var far := Vector3(down.exit.x, h, down.exit.z)
		await _follow("across the crane from %s" % way[0], PackedVector3Array([_player.global_position, far]), far)
		_check(_player.stealth.surface == "metal", "the crane deck does not ring")
		await _climb("%s, down" % way[1], down, "move_back", far)
		_check(absf(_player.global_position.y - down.base.y) < 0.1, "%s: the climb down ends at %s" % [way[1], _player.global_position])
		print("crane %s -> %s: ends at %s" % [way[0], way[1], _player.global_position])
	for side: float in [r.position.y - 1.0, r.end.y + 1.0]:  # walking into either railing keeps you up
		for x: float in [-1.5, 0.9, 3.3, 5.9]:
			_player.global_position = Vector3(x, h + 0.05, r.get_center().y)
			_player.velocity = Vector3.ZERO
			_player.rotation.y = 0.0 if side < r.get_center().y else PI
			await _ticks(3)
			Input.action_press("move_forward")
			Input.action_press("sprint")
			await _ticks(60)
			Input.action_release("move_forward")
			Input.action_release("sprint")
			_check(absf(_player.global_position.y - h) < 0.1, "off the crane deck through the railing at x %.1f, ends at %s" % [x, _player.global_position])

# The ladder in the overgrown yard to the walkway (#1275): up and down again through the grass.
func _yard_ladder() -> void:
	var found := _b.find_children("*", "Node3D", true, false).filter(func(n: Node) -> bool: return n is Ladder and Vector2((n as Ladder).base.x + 20.5, (n as Ladder).base.z - 85.2).length() < 1.0)
	_check(found.size() == 1, "%d ladders in the yard" % found.size())
	if found.size() == 1:
		var l := found[0] as Ladder
		await _climb("the yard ladder, up", l, "move_forward", l.base)
		_check(absf(_player.global_position.y - 5.0) < 0.2, "the yard ladder ends at %s" % _player.global_position)

# Looks at the ladder from where a player would stand, sees the [E], grabs it and holds `key` until off.
func _climb(what: String, l: Ladder, key: String, from: Vector3) -> void:
	var stand := from
	if from.is_equal_approx(l.base):
		stand = l.base - l.face * 0.6
	_player.global_position = stand + Vector3.UP * 0.05
	_player.velocity = Vector3.ZERO
	await _ticks(3)
	var head := _player.get_node("Head") as Node3D
	var eye := head.global_position
	var aim := Vector3(l.base.x, clampf(eye.y - 0.4, l.base.y + 0.3, l.top_y + 0.5), l.base.z) + l.face * 0.3
	var d := aim - eye
	_player.rotation.y = atan2(-d.x, -d.z)
	head.rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
	await _ticks(5)
	_check(_player.aimed != null and _player.aimed.get_parent() == l, "%s: no [E] on the ladder from %s" % [what, stand])
	head.rotation.x = 0.0
	_player.call("start_climb", l)
	Input.action_press(key)
	for i in 600:
		await physics_frame
		if not _player.ladder_active:
			break
	Input.action_release(key)
	_check(not _player.ladder_active, "%s: still on the ladder at %s" % [what, _player.global_position])
	await _ticks(10)

# The guard of the power station's round (guards.json "zaklady") walks all of it, and between the annex and the coal in
# straight lines that nothing stands in (#1177: it led through the coal yard before).
func _beat() -> void:
	var cfg := GameData.load_data("depot6/guards")
	var poi: Dictionary = (cfg["pois"] as Array).filter(func(p: Dictionary) -> bool: return p["id"] == "zaklady")[0]
	var g := GuardPatrol.create({"id": "T", "route": poi["route"], "speed": 1.6}, cfg.get("tuning", {}))
	g.drive_enabled = false
	_b.add_child(g)
	var n := g.route.size()
	g.global_position = g.route[0].pos + Vector3.UP * 0.05
	for i in 30:
		await physics_frame
	var space := _b.get_world_3d().direct_space_state
	var cap := CapsuleShape3D.new()
	cap.radius = 0.35
	cap.height = 1.7
	for i in range(n - 3, n + 1):  # the legs through the passage
		var a: Vector3 = g.route[i % n].pos
		var b: Vector3 = g.route[(i + 1) % n].pos
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = cap
		q.collision_mask = 1
		var hard := 0
		for k in ceili(a.distance_to(b) / 0.2) + 1:
			q.transform = Transform3D(Basis(), a.move_toward(b, 0.2 * k) + Vector3.UP * 1.0)
			hard += int(not space.intersect_shape(q, 1).is_empty())
		_check(hard == 0, "the guard's way from %s to %s runs into something (%d spots)" % [a, b, hard])
	var steps := 0
	while steps < 60 * 400 and range(n).any(func(i: int) -> bool: return int(g.visits.get(i, 0)) < 1):
		g.step(1.0 / 60.0)
		steps += 1
	print("guard's round 'zaklady': %d of %d points in %.0f s, stuck %d times" % [g.visits.size(), n, steps / 60.0, g.stuck_count])
	_check(g.visits.size() == n, "the guard reaches %d of %d points of his round" % [g.visits.size(), n])
	_check(g.stuck_count == 0, "the guard got stuck %d times on his round" % g.stuck_count)
	g.queue_free()

# Over the edge at a run, with the jump held or without: down you go.
func _leap(what: String, from: Vector3, edge: Vector3) -> void:
	var d := (edge - from).normalized()
	for jump: bool in [true, false]:
		_heal()   # every fall hurts, and after a few you would be carried home
		_player.global_position = from + Vector3.UP * 0.1
		_player.velocity = Vector3.ZERO
		_player.rotation.y = atan2(-d.x, -d.z)
		await _ticks(5)
		Input.action_press("move_forward")
		Input.action_press("sprint")
		for i in 200:
			await physics_frame
			if jump and (edge - _player.global_position).dot(d) < 0.2:
				Input.action_press("jump")
			if _player.global_position.y < edge.y - 2.0:
				break
		for a: String in ["move_forward", "sprint", "jump"]:
			Input.action_release(a)
		await _ticks(5)
		_check(_player.global_position.y < edge.y - 2.0, "%s, %s a jump: does not fall, ends at %s" % [what, "with" if jump else "without", _player.global_position])
		_player.velocity = Vector3.ZERO
	_heal()

func _heal() -> void:
	for zone: String in ["legs", "arms"]:
		_player.health.heal(zone, 100.0)

func _boiler() -> void:
	var b: Dictionary = Depot6Works.data()["BOILER"]
	var x := float(b["x"])
	var out := Vector3(x, 0.05, float(b["z"][1]) + 1.2)
	var deep := Vector3(x, 0.05, float(b["z"][0]) + 0.8)
	await _follow("into the boiler", PackedVector3Array([out, deep]), deep)
	await _follow("out of the boiler", PackedVector3Array([deep, out]), out)
