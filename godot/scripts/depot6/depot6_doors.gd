# The doors of depot 6: a leaf (scripts/swing_door.gd) in every person-sized gap of the outer walls, the office, the canteen and
# store strip and the workshop rooms. The gaps come from what the builder already made, so a moved wall moves its door.
#   - A doorway where the leaf would hit furniture on both sides gets hinges on the other post, or no door at all (`skipped`).
#   - The player: E, away from him; crouched = slow and nearly silent. A guard opens a shut door his path goes through.
#   - In a joint raid the host decides (scripts/net_doors.gd); offline this node does.
# Made after the walkable mesh is parsed, so the mesh still runs through every doorway. Numbers: data/doors.json. Test: test/doors_test.gd.
class_name Depot6Doors
extends Node3D

const GameData := preload("res://scripts/game_data.gd")
const ThrowingScript := preload("res://scripts/throwing.gd")

static var start_open := false  # tests that walk through the rooms: every door begins open

var place_id := "depot"  # the id on the map (data/travel_places.json), which a joint raid goes by; the scene is called depot6
var doors: Array[SwingDoor] = []  # the index is the door's number in the network messages
var skipped: Array = []           # gaps without room for a leaf, read by the test
var net_doors: Node = null        # tests put their own NetDoors here

var _cfg: Dictionary
var _acc := 0.0

func build(builder: Node3D, segs: Array) -> void:
	name = "Doors"
	builder.add_child(self)
	_cfg = GameData.load_data("doors")["DOORS"]
	var boxes := _boxes(builder)
	var outer_end := float(((builder.get("cfg") as Dictionary)["streaming"] as Dictionary)["range"])
	for g in _gaps(builder, segs):
		var bar_door: bool = g["from"] == "bar"  # its own leaf, opens only inwards (#1123)
		var fit := {"flip": g.get("flip", false), "free": {1: true, -1: false}} if bar_door else _fit(g, boxes)
		if fit.is_empty():
			skipped.append(g)
			continue
		var d: SwingDoor = (builder.get("bar") as Depot6Bar).new_door() if bar_door else SwingDoor.new()
		d.name = "Door%03d" % doors.size()
		d.setup(g["axis"], g["a"], g["b"], (g["c0"] + g["c1"]) / 2.0, g["y"], g["top"], String(_cfg["kinds"][g["from"]]), fit["flip"],
				outer_end if g["from"] in ["outer", "bar"] else float(_cfg["drawIndoor"]))
		d.free_sides = fit["free"]
		add_child(d)
		if bar_door:
			(builder.get("bar") as Depot6Bar).dress_door()
		if g["from"] == "tunnel":
			d.name = "CellarDoor"
			d.only_from = 1 if d.to_local(Vector3(d.global_position.x - 1.0, d.global_position.y, d.global_position.z)).z > 0.0 else -1
		d.set_want((1 if start_open else 0) if bar_door else (0 if d.only_from != 0 else _start_of(d)), true, true)  # the closed bar starts shut
		d.occupied_fn = _occupied.bind(d)
		d.asked.connect(_on_asked)
		doors.append(d)
	var net := NetDoors.shared(self)
	if net != null:
		net.arrived(self)

# --- where the doors go --------------------------------------------------------------------------------------------------

# Every gap a person walks through: {axis, a, b, c0, c1 (the wall's two faces), y, top, from}.
func _gaps(builder: Node3D, segs: Array) -> Array:
	var out := []
	var shells: Dictionary = builder.get("cfg")
	for d in (builder.get("info") as Dictionary)["doors"]:
		for s in segs:  # the wall it was cut out of (same rule as Depot6Walls.emit_walls)
			if s["kind"] == "step" or s["axis"] != d["axis"] or absf(s["c"] - d["c"]) > 0.05 or s["a0"] > d["a"] + 0.05 or s["a1"] < d["b"] - 0.05:
				continue
			if not Depot6Walls.open_wall(s, shells).is_empty():
				continue
			if (shells.get("noLeaf", []) as Array).has(s["owner"]["id"]):  # its door is torn off (#1103)
				break
			var t := float(s["T"])
			var c0: float = d["c"] - t / 2.0
			if s["kind"] == "outer":
				c0 = d["c"] if s["side"] in ["W", "S"] else d["c"] - t
			_add(out, d["axis"], d["a"], d["b"], c0, c0 + t, 0.0, minf(d["top"], s["h"] - 0.3), "outer")
			break
	var office: Dictionary = GameData.load_data("depot6/office")
	for p in (builder.get("office") as Dictionary)["partitions"]:
		var bb: AABB = p["aabb"]
		var z: bool = p["axis"] == "z"
		for g in p["gaps"]:
			_add(out, p["axis"], g[0], g[1], bb.position.x if z else bb.position.z, bb.end.x if z else bb.end.z, bb.position.y, float(office["doorTop"]), "office")
	for p in (builder.get("strip") as Dictionary)["partitions"]:
		for r in p["doors"]:
			_add_rect(out, r, (p["aabb"] as AABB).size.x < (p["aabb"] as AABB).size.z, 0.0, float(GameData.load_data("depot6/strip")["doorTop"]), "strip")
	var ws: Dictionary = GameData.load_data("depot6/buildings")["STRIP"]
	for g in (builder.get("wstrip") as Dictionary)["gaps"]:
		var r: Rect2 = g["rect"]
		_add_rect(out, r, r.size.x < r.size.y, float(ws["floors"][g["floor"]]["h0"]), float(ws["doorTop"]), "workshop")
	for r: Rect2 in (builder.get("annex") as Dictionary)["gaps"]:
		_add_rect(out, r, true, 0.0, float(GameData.load_data("depot6/buildings")["ANNEX"]["doorTop"]), "workshop")
	for g: Dictionary in (builder.get("works") as Dictionary)["gaps"]:
		_add(out, g["axis"], g["a"], g["b"], g["c0"], g["c1"], g["y"], g["top"], "works")
	for g: Dictionary in Depot6Walks.data()["doors"]:  # from a pipe walkway into the foundry (#1165)
		_add(out, g["axis"], g["a"], g["b"], g["c0"], g["c1"], g["y"], g["top"], "works")
	var c: Dictionary = GameData.load_data("depot6/buildings")["ANNEX"]["cellarDoor"]  # at the foot of the annex stairs, bolted from the corridor behind it (#1164)
	out.append({"axis": "z", "a": c["z0"], "b": c["z1"], "c0": float(c["x"]) - 0.075, "c1": float(c["x"]) + 0.075, "y": c["y"], "top": c["top"], "from": "tunnel"})
	out.append((builder.get("bar") as Depot6Bar).door_gap())  # LAST: a door's number is the same on every computer
	return out

func _add_rect(out: Array, r: Rect2, along_z: bool, y: float, top: float, from: String) -> void:
	if along_z:
		_add(out, "z", r.position.y, r.end.y, r.position.x, r.end.x, y, top, from)
	else:
		_add(out, "x", r.position.x, r.end.x, r.position.y, r.end.y, y, top, from)

func _add(out: Array, axis: String, a: float, b: float, c0: float, c1: float, y: float, top: float, from: String) -> void:
	if b - a > float(_cfg["maxWidth"]) or top > float(_cfg["maxTop"]):
		return  # a gate or a garage
	for g in out:  # two walls back to back with one hole through both: one door
		if g["axis"] == axis and absf(g["y"] - y) < 0.5 and minf(g["b"], b) - maxf(g["a"], a) > 0.1 and maxf(g["c0"], c0) - minf(g["c1"], c1) < 0.3:
			g["a"] = maxf(g["a"], a)
			g["b"] = minf(g["b"], b)
			g["c0"] = minf(g["c0"], c0)
			g["c1"] = maxf(g["c1"], c1)
			return
	out.append({"axis": axis, "a": a, "b": b, "c0": c0, "c1": c1, "y": y, "top": top, "from": from})

# All solid boxes of the map: [centre, size, yaw, pitch].
func _boxes(builder: Node3D) -> Array:
	var out := []
	for z in (builder.get("zones") as Dictionary).values():
		out.append_array((z as Depot6Zone).boxes)
	for c in (builder.get("cells") as Depot6Cells).cells:
		out.append_array((c["zone"] as Depot6Zone).boxes)
	return out

# Which post gets the hinges and to which sides the leaf can swing: {flip, free}; {} = nowhere.
func _fit(g: Dictionary, boxes: Array) -> Dictionary:
	var mid_a: float = (g["a"] + g["b"]) / 2.0
	var mid_c: float = (g["c0"] + g["c1"]) / 2.0
	var mid := Vector3(mid_a, g["y"] + g["top"] / 2.0, mid_c) if g["axis"] == "x" else Vector3(mid_c, g["y"] + g["top"] / 2.0, mid_a)
	var near := boxes.filter(func(bx: Array) -> bool:
		var reach := Vector2(bx[1].x, bx[1].z).length() / 2.0 + 2.0
		return Vector2(bx[0].x - mid.x, bx[0].z - mid.z).length() < reach and absf(bx[0].y - mid.y) < bx[1].y / 2.0 + g["top"] / 2.0 - 0.1)
	var best := {}
	for flip in [false, true]:
		var free := {1: _swings(g, mid_c, flip, 1, near), -1: _swings(g, mid_c, flip, -1, near)}
		var n := int(free[1]) + int(free[-1])
		if n > 0 and (best.is_empty() or n > int(best["n"])):
			best = {"flip": flip, "free": free, "n": n}
	return best

# Points of the leaf at every few degrees of its swing, tested against the solid boxes round the door.
func _swings(g: Dictionary, c: float, flip: bool, side: int, near: Array) -> bool:
	var w: float = g["b"] - g["a"]
	var hinge: float = g["b"] - 0.06 if flip else g["a"] + 0.06
	for deg in range(5, int(_cfg["openDeg"]) + 1, 5):
		for k in range(2, 11):
			var r := (w - 0.1) * k / 10.0
			var u := hinge + (-1.0 if flip else 1.0) * r * cos(deg_to_rad(deg))
			var v := c - (-1.0 if flip else 1.0) * side * r * sin(deg_to_rad(deg)) * (1.0 if g["axis"] == "x" else -1.0)
			for y in [0.1, 0.6, 1.1, 1.6, g["top"] - 0.1]:
				var p := Vector3(u, g["y"] + y, v) if g["axis"] == "x" else Vector3(v, g["y"] + y, u)
				for bx in near:
					var q: Vector3 = Basis.from_euler(Vector3(bx[3], bx[2], 0.0)).inverse() * (p - bx[0])
					var h: Vector3 = bx[1] / 2.0
					if absf(q.x) < h.x and absf(q.y) < h.y and absf(q.z) < h.z:
						return false
	return true

# Shut or open at the start of a raid: from the position, so it is the same on every computer.
func _start_of(d: SwingDoor) -> int:
	var h := hash("%.1f|%.1f|%.1f" % [d.position.x, d.position.y, d.position.z])
	if not start_open and float(h % 1000) / 1000.0 < float(_cfg["closedShare"]):
		return 0
	var side := 1 if (h / 1000) % 2 == 0 else -1
	return side if d.free_sides[side] else -side

# --- using them ------------------------------------------------------------------------------------------------------------

func _on_asked(d: SwingDoor) -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	if player != null:
		use(d, player)

## The player uses a door: opens it away from himself or shuts it (not while he stands in the doorway).
func use(d: SwingDoor, player: Node3D) -> void:
	if d.is_open() and d.in_doorway(player.global_position):
		return
	if d.only_from != 0 and (d.is_open() or d.bolted_for(player.global_position)):
		return
	var to := 0 if d.is_open() else d.side_away_from(player.global_position)
	var quiet := player.has_method("stealth_state") and bool((player.call("stealth_state") as Dictionary).get("crouched", false))
	if player.has_method("hand_door_push"):
		player.call("hand_door_push")
	var stealth: Node = player.get("stealth")
	if stealth != null:
		stealth.call("bump_noise", _level(to, quiet), float(_cfg["noise"]["hold"]))  # the noise bar shows it
	var net := NetDoors.shared(self)
	if net != null:
		net.ask(self, doors.find(d), to, quiet)
	else:
		apply(doors.find(d), to, quiet, true)

## Moves door `i`. heard = the guards may hear it (a player did it; only the host's guards have brains).
func apply(i: int, to: int, quiet: bool, heard: bool, instant := false) -> void:
	if i < 0 or i >= doors.size() or doors[i].want == to:
		return
	var d := doors[i]
	d.set_want(to, quiet, instant)
	if heard:
		ThrowingScript.make_noise(get_tree(), d.middle() + Vector3.UP, _level(to, quiet))

func _level(to: int, quiet: bool) -> float:
	var n: Dictionary = _cfg["noise"]
	return float(n["quiet"] if quiet else (n["shut"] if to == 0 else n["open"]))

# Me, a friend or a guard in the doorway.
func _occupied(d: SwingDoor) -> bool:
	for group in ["player", "guard"]:
		for n in get_tree().get_nodes_in_group(group):
			if d.in_doorway((n as Node3D).global_position):
				return true
	var net := get_node_or_null("/root/Net/NetView")
	if net != null:
		for a in (net.get("avatars") as Dictionary).values():
			if a.in_my_place and d.in_doorway((a as Node3D).global_position):
				return true
	return false

# --- guards ----------------------------------------------------------------------------------------------------------------

func _physics_process(delta: float) -> void:
	_acc += delta
	if _acc < float(_cfg["guardCheckSeconds"]):
		return
	_acc = 0.0
	_bolts()
	for n in get_tree().get_nodes_in_group("guard"):
		var g := n as GuardPatrol
		if g != null and g.agent != null and g.get_state() in ["patrol", "goto"]:
			_open_for(g)

# What a bolted door says depends on the side you stand on; once open it has nothing more to say.
func _bolts() -> void:
	var player := get_tree().get_first_node_in_group("player") as Node3D
	for d in doors:
		if d.only_from == 0 or player == null:
			continue
		var text := "" if d.is_open() else String(GameData.load_data("depot6/buildings")["ANNEX"]["cellarDoor"]["text"]) if d.bolted_for(player.global_position) else String(_cfg["texts"]["open"])
		if d.interactable.prompt_text != text:
			d.interactable.prompt_text = text

# Opens the shut doors on the next stretch of his path, away from him. A bolted one too, from either side (he has the key): his mesh
# leads through it, and a man who had chased you into the cellar stood behind it for good (#1165). No noise for the guards: he knows it is him.
func _open_for(g: GuardPatrol) -> void:
	var from := g.global_position
	var left := float(_cfg["guardAhead"])
	var path := g.agent.get_current_navigation_path()
	for i in range(g.agent.get_current_navigation_path_index(), path.size()):
		var step := path[i] - from
		var to := path[i] if step.length() <= left else from + step.normalized() * left
		for k in doors.size():
			var d := doors[k]
			if not d.is_open() and _crosses(d, from, to):
				var side := d.side_away_from(g.global_position)
				var net := NetDoors.shared(self)
				if net != null:
					net.host_set(self, k, side, false)
				else:
					apply(k, side, false, false)
		left -= step.length()
		if left <= 0.0:
			return
		from = path[i]

static func _crosses(d: SwingDoor, from: Vector3, to: Vector3) -> bool:
	if absf(d.global_position.y - from.y) > 1.5 or d.global_position.distance_squared_to(from) > 16.0:
		return false
	var a := d.to_local(from)
	var b := d.to_local(to)
	if a.z * b.z > 0.0 or absf(a.z - b.z) < 0.001:
		return false
	var x := lerpf(a.x, b.x, a.z / (a.z - b.z))
	return x > -0.2 and x < d.width + 0.2
