# The photo look of the store racks (#869, "photo": true on a rack in data/depot6/strip.json) changes ONLY the look: the same shapes
# and colliders, the same goods on every other rack (they all share the room's rng), no flat colour left on the rack itself.
#   godot --headless --path godot -s res://test/depot6_store_rack_test.gd      prints "DEPOT6_STORE_RACK OK"
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")

var _fails := 0

func _initialize() -> void:
	var d: Dictionary = GameData.load_data("depot6/strip")
	var room: Dictionary = (d["rooms"] as Array).filter(func(r: Dictionary) -> bool: return r["id"] == "store")[0].duplicate(true)
	var plain := room.duplicate(true)
	var racks: Array = room["props"].filter(func(p: Dictionary) -> bool: return p.get("photo", false))
	_check(not racks.is_empty(), "no rack in the store has the photo look")
	for p: Dictionary in plain["props"]:
		p.erase("photo")
	var a := _build(d, plain)
	var b := _build(d, room)
	_check(a["boxes"] == b["boxes"], "the colliders changed")
	_check(not a["tris"].has(Depot6PropPhoto.OBJ), "a rack without the switch wears photo parts")
	var photo: Dictionary = b["tris"].get(Depot6PropPhoto.OBJ, {})
	var was := {}
	for colour: String in a["tris"]:
		var now: Dictionary = b["tris"].get(colour, {})
		for t: String in a["tris"][colour]:
			if not now.has(t):
				was[t] = true
		_check(now.keys().all(func(t: String) -> bool: return a["tris"][colour].has(t)), "%s has new triangles" % colour)
	var moved := was.keys().filter(func(t: String) -> bool: return not photo.has(t)).size() + photo.keys().filter(func(t: String) -> bool: return not was.has(t)).size()
	_check(moved == 0, "%d triangles moved" % moved)
	var inside := 0
	for p: Dictionary in racks:  # all face W or E here: depth along x, width along z
		var k: Dictionary = d["kinds"]["rack"]
		_check(p["face"] in ["W", "E"], "this test knows racks along the side walls only")
		var box := Rect2(float(p["at"][0]) - float(k["d"]) / 2, float(p["at"][1]) - float(k["w"]) / 2, float(k["d"]), float(k["w"])).grow(0.01)
		for colour: String in b["tris"]:
			for c: Vector3 in b["tris"][colour].values():
				if box.has_point(Vector2(c.x, c.z)):
					inside += 1
					_check(colour == Depot6PropPhoto.OBJ, "flat %s left on the photo rack at %s" % [colour, c])
	_check(inside == photo.size(), "photo parts outside the chosen racks: %d of %d inside" % [inside, photo.size()])
	_check((b["seeds"] as Dictionary).size() > 15, "the pieces are worn alike: %d seeds" % b["seeds"].size())
	print("store: %d colliders, %d triangles in the photo look, %d kinds of wear" % [b["boxes"].size(), photo.size(), b["seeds"].size()])
	print("DEPOT6_STORE_RACK OK" if _fails == 0 else "DEPOT6_STORE_RACK FAIL: %d" % _fails)
	quit(0 if _fails == 0 else 1)

func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL: " + what)

# {boxes: colliders, tris: colour -> {triangle as text -> its centre}, seeds: kinds of wear}
func _build(d: Dictionary, room: Dictionary) -> Dictionary:
	var zone := Depot6Zone.new("rack_test", GameData.load_data("depot6/shells"), 0.0)
	Depot6Strip._room(zone, d, room, {"keep_hard": [], "keep_soft": [], "props_dropped": [], "colliders": [], "props_placed": 0})
	var tris := {}
	var seeds := {}
	for b: Dictionary in zone.merge._b.values():
		var got := {}
		var v: PackedVector3Array = b["v"]
		for i in range(0, v.size(), 3):
			got["%v %v %v" % [v[i], v[i + 1], v[i + 2]]] = (v[i] + v[i + 1] + v[i + 2]) / 3.0
		tris[String(b["colour"])] = got
		if b["colour"] == Depot6PropPhoto.OBJ:
			for uv: Vector2 in b["uv"]:
				seeds[uv.y] = true
	return {"boxes": zone.boxes, "tris": tris, "seeds": seeds}
