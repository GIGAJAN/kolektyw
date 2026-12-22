# The photo look of the material store (#869, "photo": true on a prop in data/depot6/strip.json), ground floor and mezzanine:
# every rack, crate and the bed and load of the hand trolley has it, and it changes ONLY the look. Same shapes and colliders, the same goods
# (they all share the room's rng), nothing plain left on them, nothing else in the room touched, dirt climbs from the floor they stand on.
#   godot --headless --path godot -s res://test/depot6_store_rack_test.gd      prints "DEPOT6_STORE_RACK OK"
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const OPR := preload("res://scripts/depot6/depot6_office_props.gd")
const WORN := ["rack", "crate", "wagonik"]
const OVERHANG := 0.12  # m, the last box on a shelf may stick out past the end of its rack
const TROLLEY_TRIS := 36  # the bed of the trolley and the two boxes on it, 12 triangles each

var _fails := 0
var _parts: Array

func _initialize() -> void:
	_parts = (Depot6PropPhoto.cfg()["parts"] as Dictionary).keys()
	var d: Dictionary = GameData.load_data("depot6/strip")
	for kind: String in WORN:  # the workshop strip borrows these kinds (depot6_workshop_strip.gd), a switch here would reach it
		_check(not d["kinds"][kind].has("photo"), "the switch is on the kind '%s', not on the props" % kind)
	for id: String in ["store", "mezz"]:
		_room(d, (d["rooms"] as Array).filter(func(r: Dictionary) -> bool: return r["id"] == id)[0])
	print("DEPOT6_STORE_RACK OK" if _fails == 0 else "DEPOT6_STORE_RACK FAIL: %d" % _fails)
	quit(0 if _fails == 0 else 1)

func _room(d: Dictionary, room: Dictionary) -> void:
	var id := String(room["id"])
	var plain := room.duplicate(true)
	for p: Dictionary in plain["props"]:
		p.erase("photo")
	var a := _build(d, plain)
	var b := _build(d, room)
	_check(a["dropped"].is_empty() and b["dropped"].is_empty(), "%s: props left out: %s" % [id, b["dropped"]])
	_check(a["boxes"] == b["boxes"], "%s: the colliders changed" % id)
	_check(a["count"] == b["count"], "%s: %d triangles, %d without the switch" % [id, b["count"], a["count"]])
	var was: Dictionary = a["tris"]
	var now: Dictionary = b["tris"]
	var moved := now.keys().filter(func(t: String) -> bool: return not was.has(t)).size() + was.keys().filter(func(t: String) -> bool: return not now.has(t)).size()
	_check(moved == 0, "%s: %d triangles moved" % [id, moved])
	_check(was.values().all(func(t: Dictionary) -> bool: return not _store(t["look"])), "%s: the store's parts are worn without the switch" % id)
	var feet: Array = room["props"].map(func(p: Dictionary) -> Rect2: return _foot(d, p))
	var worn := {}  # prop number -> triangles in the store's look
	var wears := {}  # prop number -> its kinds of wear
	for t: String in now:
		var tri: Dictionary = now[t]
		var c: Vector3 = tri["at"]
		var i := -1
		var near := OVERHANG
		for j in feet.size():
			var out := Vector2(c.x, c.z).distance_to(Vector2(c.x, c.z).clamp(feet[j].position, feet[j].end))
			if out < near:
				near = out
				i = j
		var kind := String(room["props"][i]["k"]) if i >= 0 else ""
		if _store(tri["look"]):
			_check(kind in WORN, "%s: photo part %s outside the racks and crates at %s" % [id, tri["look"], c])
			if not tri["under"]:  # an underside counts from the top of its box
				_check(absf(tri["low"] - float(room["y"]) - tri["foot"]) < 0.005, "%s: dirt on %s at %s climbs from another floor" % [id, tri["look"], c])
			worn[i] = int(worn.get(i, 0)) + 1
			wears.get_or_add(i, {})[tri["seed"]] = true
		else:
			_check(kind not in ["rack", "crate"], "%s: plain %s left on the %s at %s" % [id, tri["look"], kind, c])
			_check(was.has(t) and was[t]["look"] == tri["look"], "%s: %s changed at %s" % [id, tri["look"], c])
	var seen := {}
	for i in feet.size():
		var kind := String(room["props"][i]["k"])
		if kind not in WORN:
			continue
		_check(worn.get(i, 0) == TROLLEY_TRIS if kind == "wagonik" else worn.get(i, 0) > 0, "%s: %s at %s has %d triangles in the store's look" % [id, kind, room["props"][i]["at"], worn.get(i, 0)])
		var key := str(wears.get(i, {}).keys())
		_check(not seen.has(key), "%s: two props are worn alike (%s at %s)" % [id, kind, room["props"][i]["at"]])
		seen[key] = true
	print("%s: %d colliders, %d of %d triangles in the store's look on %d props" % [id, b["boxes"].size(), worn.values().reduce(func(x: int, y: int) -> int: return x + y, 0), b["count"], worn.size()])

func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		if _fails < 20:
			print("FAIL: " + what)

func _store(look: String) -> bool:
	return look.begins_with("prop:store_")

# Footprint of a prop, whichever way it faces (the crates' corner posts stick out 1 cm).
func _foot(d: Dictionary, p: Dictionary) -> Rect2:
	var k: Dictionary = d["kinds"][p["k"]]
	var vv: Vector2 = OPR.FACES[String(p["face"])][0]
	var uv: Vector2 = OPR.FACES[String(p["face"])][1]
	var half := (uv * float(p.get("w", k["w"])) + vv * float(p.get("d", k["d"]))).abs() * 0.5
	return Rect2(Vector2(p["at"][0], p["at"][1]) - half, half * 2.0).grow(0.02)

# {boxes: colliders, count: triangles, dropped, tris: triangle as text -> {look, at: its centre, low: its lowest point, under: faces down, foot, seed}}
func _build(d: Dictionary, room: Dictionary) -> Dictionary:
	var zone := Depot6Zone.new("rack_test", GameData.load_data("depot6/shells"), 0.0)
	var info := {"keep_hard": [], "keep_soft": [], "props_dropped": [], "colliders": [], "props_placed": 0}
	Depot6Strip._room(zone, d, room, info)
	var tris := {}
	var count := 0
	for b: Dictionary in zone.merge._b.values():
		var v: PackedVector3Array = b["v"]
		count += v.size() / 3
		for i in range(0, v.size(), 3):
			var t := {"look": String(b["colour"]), "at": (v[i] + v[i + 1] + v[i + 2]) / 3.0, "low": minf(v[i].y, minf(v[i + 1].y, v[i + 2].y)), "under": (b["n"] as PackedVector3Array)[i].y < -0.5}
			if b["colour"] == Depot6PropPhoto.OBJ:
				t["look"] = "prop:" + String(_parts[int(b["uv"][i].x)])
				t["seed"] = b["uv"][i].y
				t["foot"] = b["ft"][i].x
			tris["%v %v %v" % [v[i], v[i + 1], v[i + 2]]] = t
	return {"boxes": zone.boxes, "count": count, "dropped": info["props_dropped"], "tris": tris}
