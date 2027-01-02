# The dining hall of the works canteen (#1280), static: reads data/depot6/canteen_rooms.json, paints the walls, floor and ceiling with the
# photo surfaces of strip.json "skin", stands the baked pieces (tools/bake_depot_props.py, set "canteen_hall") in the building's zone and
# gives them their boxes. One more table or palm = one more entry there, no code. Same way as the control room of the power station (#1276).
class_name Depot6CanteenRooms
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const SET := "canteen_hall"
const GREEN := "res://materials/doors/door_wood_green.tres"  # tools/bake_green_door.py

static func data() -> Dictionary:
	return GameData.load_data("depot6/canteen_rooms")

# zone_of: Callable(building id) -> Depot6Zone. Returns {pieces: [{piece, pos, yaw}], solids: [AABB], quads: int}.
static func build(zone_of: Callable) -> Dictionary:
	var info := {"pieces": [], "solids": [], "lamperia_quads": 0}
	var strip: Dictionary = GameData.load_data("depot6/strip")
	Depot6OfficeSkin.walls(strip)  # makes the materials, does nothing the second time
	for room: Dictionary in data()["ROOMS"]:
		var zone: Depot6Zone = zone_of.call(String(room["building"]))
		for w: Dictionary in room["walls"]:
			Depot6Office._face(zone, strip["styles"][String(w["style"])], {"axis": w["axis"], "c": float(w["c"]), "side": float(w["side"]),
				"a0": float(w["a"][0]), "a1": float(w["a"][1]), "y": 0.1, "top": float(room["ceilings"]["y"]), "open": _holes(String(room["building"]), w)}, info)
		for r: Array in room["floors"]["rects"]:
			Depot6OfficeSkin._flat(zone, r + [room["floor"]], Vector3.UP, "layer:" + String(room["floors"]["look"]))
		for r: Array in room["ceilings"]["rects"]:
			Depot6OfficeSkin._flat(zone, r + [room["ceilings"]["y"]], Vector3.DOWN, "layer:" + String(room["ceilings"]["look"]))
		for p: Dictionary in placed(room):
			var vv: Vector2 = p["vv"]
			Depot6Shapes.place(zone, p["set"], p["piece"], {"o": p["o"], "vv": vv, "fy": p["y"]})
			info["pieces"].append(p)
		for b: AABB in solids(room):
			zone.collider(b.position.x, b.end.x, b.position.y, b.end.y, b.position.z, b.end.z)
			info["solids"].append(b)
	return info

# The baths' door to the yard was painted green once (the sketch of the works). Every door of the works shares one picture and one mesh,
# so only this door's own nodes get the other material. Returns how many doors were painted.
static func paint_door(doors: Array) -> int:
	var at: Array = data()["GREEN_DOOR"]
	var n := 0
	for d: SwingDoor in doors:
		if Vector2(d.middle().x, d.middle().z).distance_to(Vector2(at[0], at[1])) > 0.5:
			continue
		for path: String in ["Pivot/Leaf", "Frame"]:
			(d.get_node(path) as MeshInstance3D).set_surface_override_material(0, load(GREEN))
		n += 1
	return n

# Every piece of a room, groups taken apart: [{piece, o: Vector2, vv: Vector2, y}].
static func placed(room: Dictionary) -> Array:
	var out := []
	for it: Dictionary in room["items"]:
		var vv := _looks(it)
		var o := Vector2(it["at"][0], it["at"][1])
		var y := float(room["floor"]) + float(it.get("up", 0.0))
		if not it.has("group"):
			out.append({"piece": String(it["piece"]), "set": String(it.get("set", SET)), "o": o, "vv": vv, "y": y})
			continue
		for q: Dictionary in data()["GROUPS"][it["group"]]["pieces"]:
			var turn := Vector2.DOWN.angle_to(vv)  # Vector2.DOWN is +z: a group is drawn looking north
			out.append({"piece": String(q["piece"]), "set": String(q.get("set", SET)), "o": o + Vector2(q["at"][0], q["at"][1]).rotated(turn), "vv": _looks(q).rotated(turn), "y": y + float(q.get("up", 0.0))})
	return out

static func solids(room: Dictionary) -> Array[AABB]:
	var out: Array[AABB] = []
	for it: Dictionary in room["items"]:
		for q: Array in it.get("solids", []):
			out.append(AABB(Vector3(q[0], q[2], q[4]), Vector3(float(q[1]) - float(q[0]), float(q[3]) - float(q[2]), float(q[5]) - float(q[4]))))
		if it.has("group"):
			var turn := Vector2.DOWN.angle_to(Depot6AnnexProps.FACES[it["face"]])
			for q: Array in data()["GROUPS"][it["group"]]["solids"]:
				var a := Vector2(q[0], q[4]).rotated(turn) + Vector2(it["at"][0], it["at"][1])
				var b := Vector2(q[1], q[5]).rotated(turn) + Vector2(it["at"][0], it["at"][1])
				out.append(AABB(Vector3(a.x, q[2], a.y), Vector3(b.x - a.x, float(q[3]) - float(q[2]), b.y - a.y)).abs())
	return out

static func _looks(it: Dictionary) -> Vector2:
	return (Depot6AnnexProps.FACES[it.get("face", "N")] as Vector2).rotated(deg_to_rad(float(it.get("angle", 0.0))))

# Windows and doorways in the plane of a wall face, as Depot6Office._face wants them: [from, to, top, bottom] over the face's foot (0.1).
static func _holes(id: String, w: Dictionary) -> Array:
	var b: Dictionary = (Depot6Works.data()["BUILDINGS"] as Array).filter(func(q: Dictionary) -> bool: return q["id"] == id)[0]
	var out := []
	for o: Dictionary in b["walls"]:
		var c := Depot6Works.faces(o)
		if Depot6Works.axis_of(o) != w["axis"] or minf(absf(c.x - float(w["c"])), absf(c.y - float(w["c"]))) > 0.01:
			continue
		for win: Dictionary in o.get("windows", []):
			out.append(Depot6WorksGlass.hole(id, o, win))
		out.append_array((o.get("openings", []) as Array).map(Depot6Works.hole_of))
	for p: Dictionary in b["parts"]:
		if p["axis"] == w["axis"] and absf(float(p["c"]) - float(w["c"])) < 0.1:
			out.append_array((p.get("openings", []) as Array).map(Depot6Works.hole_of))
	return out.map(func(h: Array) -> Array: return [h[0], h[1], float(h[3]) - 0.1, maxf(float(h[2]) - 0.1, 0.0)])
