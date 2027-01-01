# Survey for #1234 (a measurement, changes nothing): where the real places have 6-13 cm ledges the scrap cart would roll
# down, and which areas it could get into but not out of. The cart only gets to depot 6 and the allotments (the
# scrapyard is a 2D screen, PGR and the car park make no cart).
#   godot --headless --path godot -s res://tools/cart_ledge_survey.gd [-- depot6|plots]
# Rule of the flood: a step of 0.1 m may go up at most UP, down at most DOWN, onto floor with room for the cart. Run twice:
# "point" = only that; "fit" = a drop of over UP also needs the whole cart to fit flat on the lower ground straight ahead.
# Swing doors count as open (also locked ones), people, dogs and the bike as absent. Ends "CART LEDGE SURVEY DONE".
extends SceneTree

const CELL := 0.1
const UP := 0.05
const LEDGE_MIN := 0.055
const DOWN := 0.135
const ABRUPT := 0.04        # a ledge drops this much more than the ground on either side of it; less is just a steep slope
const FLAT := 0.05          # how level the landing has to be under the whole cart
const FIT_LONG := 12        # cells: the cart's 1.2 m
const FIT_HALF := 4         # cells each side: its 0.84 m
const MIN_AREA_M2 := 0.5    # smaller one-way bits are only counted
const DIRS: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
const AROUND: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1), Vector2i(1, 1), Vector2i(-1, -1), Vector2i(1, -1), Vector2i(-1, 1)]
const PLACES := {
	"depot6": {"scene": "res://scenes/places/depot6.tscn", "rect": Rect2(-110, -40, 220, 205)},
	"plots": {"scene": "res://scenes/places/plots.tscn", "rect": Rect2(-60, -60, 120, 120)},
}

var _rect: Rect2
var _w := 0
var _h := 0
var _y := PackedFloat32Array()      # floor height per cell, NAN = none
var _body := PackedInt32Array()     # which collider shape was hit (index into _names)
var _names: Array[String] = []
var _free := PackedByteArray()      # 0 = not asked yet, 1 = room, 2 = no room
var _skip: Array[RID] = []
var _space: PhysicsDirectSpaceState3D
var _shape := CylinderShape3D.new()

func _initialize() -> void:
	_shape.radius = 0.4
	_shape.height = 0.5
	_run.call_deferred()

func _run() -> void:
	var gs := root.get_node("GameState")
	gs.save_path = "user://cart_survey_save.json"   # never the person's save
	root.get_node("Places").autostart = false
	var only := OS.get_cmdline_user_args()
	for id: String in PLACES:
		if only.is_empty() or only.has(id):
			await _survey(id, gs)
	DirAccess.remove_absolute(gs.save_path)
	print("CART LEDGE SURVEY DONE")
	quit(0)

func _survey(id: String, gs: Node) -> void:
	gs.state["cart"] = {}
	gs.state["cart_repaired"] = true
	var scene: Node = (load(PLACES[id]["scene"]) as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	for i in 60:
		await physics_frame
	var cart := get_first_node_in_group("scrap_cart") as Node3D
	if cart == null:
		print("== %s: NO CART in the built place" % id)
		scene.free()
		return
	_space = (scene as Node3D).get_world_3d().direct_space_state
	_skip.clear()
	for n: Node in scene.find_children("*", "CollisionObject3D", true, false):
		if n is CharacterBody3D or n == cart or String(scene.get_path_to(n)).begins_with("Doors/") or String(scene.get_path_to(n)).begins_with("RaidRun"):
			_skip.append((n as CollisionObject3D).get_rid())
	var starts := {"cart.json": cart.global_position}
	if id == "depot6":
		var entries: Array = load("res://scripts/game_data.gd").load_data("depot6/entries")["entries"]
		for e: Dictionary in entries:
			starts[e["id"]] = Vector3(e["cart"]["x"], 0.0, e["cart"]["z"])
	_scan(scene, id)
	print("== %s: grid %d x %d, cart starts %s" % [id, _w, _h, str(starts)])
	for fit: bool in [false, true]:
		_analyse(id, starts, fit)
	root.remove_child(scene)
	scene.free()
	await physics_frame

func _floor_level(id: String, x: float, z: float) -> float:
	return (load("res://scripts/depot6/depot6_relief.gd") as GDScript).call("at", x, z) if id == "depot6" else 0.0

func _scan(scene: Node, id: String) -> void:
	_rect = PLACES[id]["rect"]
	_w = int(_rect.size.x / CELL)
	_h = int(_rect.size.y / CELL)
	_y.resize(_w * _h)
	_body.resize(_w * _h)
	_free.resize(_w * _h)
	_free.fill(0)
	_names.clear()
	var seen := {}
	var q := PhysicsRayQueryParameters3D.new()
	q.collision_mask = 1
	q.exclude = _skip
	for j in _h:
		if j % 400 == 0:
			print("  %s: rays, row %d / %d" % [id, j, _h])
		for i in _w:
			var p := _at(j * _w + i)
			var base := _floor_level(id, p.x, p.y)
			q.from = Vector3(p.x, base + 1.0, p.y)
			q.to = Vector3(p.x, base - 1.0, p.y)
			var hit := _space.intersect_ray(q)
			if hit.is_empty():
				_y[j * _w + i] = NAN
				continue
			_y[j * _w + i] = (hit["position"] as Vector3).y
			var key := "%d:%d" % [(hit["collider"] as Object).get_instance_id(), hit["shape"]]
			if not seen.has(key):
				seen[key] = _names.size()
				_names.append(_describe(scene, hit["collider"] as CollisionObject3D, hit["shape"]))
			_body[j * _w + i] = seen[key]

# Node path, and which of the body's shapes (a zone of depot 6 is one body with hundreds of boxes).
func _describe(scene: Node, body: CollisionObject3D, shape: int) -> String:
	var owner := body.shape_owner_get_owner(body.shape_find_owner(shape)) as Node3D
	var text := String(scene.get_path_to(body))
	if owner is CollisionShape3D:
		var s := (owner as CollisionShape3D).shape
		var at := owner.global_position
		text += " [%s%s at %.1f,%.2f,%.1f]" % [s.get_class().trim_suffix("Shape3D"), (" %.2fx%.2fx%.2f" % [s.size.x, s.size.y, s.size.z]) if s is BoxShape3D else "", at.x, at.y, at.z]
	return text

func _at(c: int) -> Vector2:
	@warning_ignore("integer_division")
	return _rect.position + Vector2((c % _w) + 0.5, (c / _w) + 0.5) * CELL

func _cell(x: int, z: int) -> int:
	return -1 if x < 0 or z < 0 or x >= _w or z >= _h else z * _w + x

func _next(c: int, d: Vector2i) -> int:
	@warning_ignore("integer_division")
	return _cell(c % _w + d.x, c / _w + d.y)

func _room(c: int) -> bool:
	if _free[c] == 0:
		var p := _at(c)
		var q := PhysicsShapeQueryParameters3D.new()
		q.shape = _shape
		q.transform = Transform3D(Basis.IDENTITY, Vector3(p.x, _y[c] + 0.45, p.y))  # 0.2 .. 0.7 m over the floor
		q.collision_mask = 1
		q.exclude = _skip
		_free[c] = 1 if _space.intersect_shape(q, 1).is_empty() else 2
	return _free[c] == 1

# May the cart go from a to its neighbour b (direction d)?
func _step(a: int, b: int, d: Vector2i, fit: bool) -> bool:
	if a < 0 or b < 0 or is_nan(_y[a]) or is_nan(_y[b]):
		return false
	var rise := _y[b] - _y[a]
	if rise > UP or rise < -DOWN or not _room(b):
		return false
	if fit and rise < -UP:
		var side := Vector2i(d.y, d.x)
		for k in FIT_LONG:
			for l in range(-FIT_HALF, FIT_HALF + 1):
				var c := _next(b, d * k + side * l)
				if c < 0 or is_nan(_y[c]) or absf(_y[c] - _y[b]) > FLAT or not _room(c):
					return false
	return true

# Cells reached from `from`; back = walk the steps the other way round (cells that can get TO `from`), only inside `inside`.
func _flood(from: Array, fit: bool, back: bool, inside: PackedByteArray) -> PackedByteArray:
	var seen := PackedByteArray()
	seen.resize(_w * _h)
	var queue := PackedInt32Array()
	for c: int in from:
		seen[c] = 1
		queue.append(c)
	var head := 0
	while head < queue.size():
		var a := queue[head]
		head += 1
		for d: Vector2i in DIRS:
			var b := _next(a, d)
			if b < 0 or seen[b] == 1 or (back and inside[b] == 0):
				continue
			if _step(b, a, -d, fit) if back else _step(a, b, d, fit):
				seen[b] = 1
				queue.append(b)
	return seen

# Groups of touching cells.
func _groups(cells: Dictionary, around: Array[Vector2i]) -> Array:
	var out := []
	var done := {}
	for first: int in cells:
		if done.has(first):
			continue
		done[first] = true
		var group: Array[int] = [first]
		var head := 0
		while head < group.size():
			for d: Vector2i in around:
				var n := _next(group[head], d)
				if cells.has(n) and not done.has(n):
					done[n] = true
					group.append(n)
			head += 1
		out.append(group)
	return out

func _box_of(group: Array[int]) -> String:
	var r := Rect2(_at(group[0]), Vector2.ZERO)
	for c in group:
		r = r.expand(_at(c))
	return "centre %.1f,%.1f box x %.1f..%.1f z %.1f..%.1f" % [r.get_center().x, r.get_center().y, r.position.x, r.end.x, r.position.y, r.end.y]

func _top_names(count: Dictionary, n: int) -> String:
	var keys := count.keys()
	keys.sort_custom(func(a, b): return count[a] > count[b])
	return "; ".join(keys.slice(0, n).map(func(k): return _names[k]))

func _analyse(id: String, starts: Dictionary, fit: bool) -> void:
	var from: Array = []
	for s: String in starts:
		var p: Vector3 = starts[s]
		var c := _cell(int((p.x - _rect.position.x) / CELL), int((p.z - _rect.position.y) / CELL))
		if c < 0 or is_nan(_y[c]) or not _room(c):
			print("  start %s at %s: no floor or no room there, left out" % [s, p])
		else:
			from.append(c)
	if from.is_empty():
		return
	var reach := _flood(from, fit, false, PackedByteArray())
	var home := _flood([from[0]], fit, true, reach)   # can get back to the first start
	var apart := from.filter(func(c): return home[c] == 0)
	var trap := {}
	var total := 0
	var edge := 0
	for c in _w * _h:
		if reach[c] == 1:
			total += 1
			if home[c] == 0:
				trap[c] = true
			@warning_ignore("integer_division")
			if c % _w == 0 or c % _w == _w - 1 or c / _w == 0 or c / _w == _h - 1:
				edge += 1
	print("-- %s, rule '%s': reached %.0f m2, can come back from %.0f m2; starts that cannot get to the first: %d; cells at the grid edge: %d" % [id, "fit" if fit else "point", total * 0.01, (total - trap.size()) * 0.01, apart.size(), edge])
	if not fit:
		_ledges(reach)
	var areas := _groups(trap, DIRS).filter(func(g): return g.size() * 0.01 >= MIN_AREA_M2)
	areas.sort_custom(func(a, b): return a.size() > b.size())
	var shown := 0
	for g: Array in areas:
		shown += g.size()
	print("  one-way areas of %.1f m2 and over: %s (%.0f m2 of %.0f; the rest are small bits)" % [MIN_AREA_M2, str(areas.size()) if not areas.is_empty() else "none", shown * 0.01, trap.size() * 0.01])
	for g: Array[int] in areas.slice(0, 20):
		var inside := {}
		for c in g:
			inside[c] = true
		var lips := {}   # the high cells of the drops that lead in
		var names := {}
		for c in g:
			for d: Vector2i in DIRS:
				var a := _next(c, d)
				if a >= 0 and not inside.has(a) and reach[a] == 1 and _y[a] - _y[c] > UP and _step(a, c, -d, fit):
					lips[a] = true
					names[_body[a]] = int(names.get(_body[a], 0)) + 1
		var lead := _groups(lips, AROUND)
		lead.sort_custom(func(a, b): return a.size() > b.size())
		print("  AREA %.1f m2, %s; in by %d ledge(s): %s | high side: %s" % [g.size() * 0.01, _box_of(g), lead.size(),
				" / ".join(lead.slice(0, 3).map(func(l): return _box_of(l))) if not lead.is_empty() else "only through another one-way area", _top_names(names, 2)])

func _ledges(reach: PackedByteArray) -> void:
	var high := {}   # high cell -> [edges, smallest drop, biggest drop]
	var slopes := 0  # edges as high as a ledge that are only steep ground
	for c in _w * _h:
		if is_nan(_y[c]):
			continue
		for d: Vector2i in DIRS:
			var n := _next(c, d)
			if n < 0 or is_nan(_y[n]):
				continue
			var drop := _y[c] - _y[n]
			if drop >= LEDGE_MIN and drop <= DOWN:
				var before := _next(c, -d)
				var after := _next(n, d)
				var around := 0.0   # how much the ground drops just before and just after
				if before >= 0 and not is_nan(_y[before]):
					around = maxf(around, _y[before] - _y[c])
				if after >= 0 and not is_nan(_y[after]):
					around = maxf(around, _y[n] - _y[after])
				if drop - around < ABRUPT:
					slopes += 1
					continue
				var e: Array = high.get(c, [0, drop, drop])
				high[c] = [e[0] + 1, minf(e[1], drop), maxf(e[2], drop)]
	var all := _groups(high, AROUND)
	var rows := []
	for g: Array[int] in all:
		var edges := 0
		var lo := 1.0
		var hi := 0.0
		var names := {}
		var played := false   # the cart can get onto its high side
		for c in g:
			edges += high[c][0]
			lo = minf(lo, high[c][1])
			hi = maxf(hi, high[c][2])
			names[_body[c]] = int(names.get(_body[c], 0)) + 1
			played = played or reach[c] == 1
		if played:
			rows.append([edges * CELL, g, lo, hi, names])
	rows.sort_custom(func(a, b): return a[0] > b[0])
	var long := rows.filter(func(r): return r[0] >= 1.0).size()
	print("  (left out as steep slope, not a ledge: %.0f m of edge)" % (slopes * CELL))
	print("  ledge clusters: %d in all, %d the cart can get onto (%d of them 1 m or longer); top 15 by length:" % [all.size(), rows.size(), long])
	for r: Array in rows.slice(0, 15):
		print("  LEDGE %.1f m, %.0f-%.0f cm, %s | %s" % [r[0], r[2] * 100.0, r[3] * 100.0, _box_of(r[1]), _top_names(r[4], 2)])
