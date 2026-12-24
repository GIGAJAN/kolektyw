# The wrecks of the wagon graveyard of depot 6: every dead wagon of depot2.json GRAVEYARD drawn from real parts, each with its own damage
# (data/depot6/wrecks.json, one entry per wagon in the same order), the remains of the steam locomotive and the stacks. It is the short two-axle stock of before the war, because the colliders
# (places/depot6_old/graveyard.place.json) are 10.2 m long, open ones 8.8. One mesh with one material per wreck. The colliders are not
# touched here: the player hides, squeezes and crawls as before.
class_name Depot6Wrecks
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const Pen := preload("res://scripts/depot6/depot6_wagon_pen.gd")
const Kit := preload("res://scripts/depot6/depot6_loco_kit.gd")
const Box := preload("res://scripts/depot6/depot6_wreck_box.gd")
const Open := preload("res://scripts/depot6/depot6_wreck_open.gd")
const Stacks := preload("res://scripts/depot6/depot6_wreck_stacks.gd")
const Loco := preload("res://scripts/depot6/depot6_wreck_loco.gd")
const Tank := preload("res://scripts/depot6/depot6_wreck_tank.gd")

static var _cache := {}

static func cfg() -> Dictionary:
	return GameData.load_data("depot6/wrecks")

# {mesh, tris, radius} of the wreck of wagon i.
static func model(i: int) -> Dictionary:
	if _cache.has(i):
		return _cache[i]
	var o: Dictionary = cfg()["wagons"][i]
	var p := Pen.new()
	var rng := RandomNumberGenerator.new()
	rng.seed = int(o["seed"])
	var kind := ""
	match String(o["shape"]):
		"box":
			Box.draw(p, o, rng)
			kind = "old_box"
		"open":
			Open.draw(p, o, rng)
			kind = "old_open"
		"flat":
			Open.draw_flat(p, o, rng)
			kind = "old_open"
		"tank":
			Tank.draw(p, o, rng)
			kind = "old_tank"
	var made := Kit.mesh([[p, Kit.paint_material(kind, o.get("look", {}))]])
	_cache[i] = made
	return made

# {mesh, tris, radius} of the locomotive.
static func loco() -> Dictionary:
	if not _cache.has("loco"):
		var o: Dictionary = cfg()["loco"]
		var p := Pen.new()
		var rng := RandomNumberGenerator.new()
		rng.seed = int(o["seed"])
		Loco.draw(p, o, rng)
		_cache["loco"] = Kit.mesh([[p, Kit.paint_material("wreck", o["look"])]])
	return _cache["loco"]

# Where wagon i stands. The old models had their own zero; ours is the rail head, `sink` = how far the wreck stands below it (m).
static func stand(i: int, rail_top: float) -> Transform3D:
	var w: Dictionary = GameData.load_data("depot2")["GRAVEYARD"]["wagons"][i]
	var o: Dictionary = cfg()["wagons"][i]
	var turn := Basis(Vector3.UP, PI * 0.5 + float(w.get("ry", 0.0))) * Basis(Vector3.BACK, float(w.get("roll", 0.0)))
	return Transform3D(turn, Vector3(w["x"], rail_top - float(o.get("sink", 0.0)), w["z"]))

# {mesh, tris, radius} of all the stacks, one mesh around `mid` of the plan.
static func stacks() -> Dictionary:
	if not _cache.has("stacks"):
		var o: Dictionary = cfg()["stacks"]
		var p := Pen.new()
		Stacks.draw(p, GameData.load_data("depot2")["GRAVEYARD"], o, Vector2(o["mid"][0], o["mid"][1]))
		_cache["stacks"] = Kit.mesh([[p, Kit.paint_material("wreck", o["look"])]])
	return _cache["stacks"]

# All of them under `parent`; returns how many meshes.
static func place(parent: Node3D, rail_top: float, range_end: float, margin: float) -> int:
	var wagons: Array = cfg()["wagons"]
	for i in wagons.size():
		_show(parent, model(i), "Wreck%d" % i, stand(i, rail_top), range_end, margin)
	var at: Dictionary = GameData.load_data("depot2")["GRAVEYARD"]["loco"]
	_show(parent, loco(), "WreckLoco", Transform3D(Basis(Vector3.UP, PI * 0.5), Vector3((float(at["x0"]) + float(at["x1"])) * 0.5, rail_top, at["z"])), range_end, margin)
	var mid: Array = cfg()["stacks"]["mid"]
	_show(parent, stacks(), "Stacks", Transform3D(Basis.IDENTITY, Vector3(mid[0], 0.0, mid[1])), range_end, margin)
	return wagons.size() + 2

static func _show(parent: Node3D, made: Dictionary, name: String, at: Transform3D, range_end: float, margin: float) -> void:
	var mi := MeshInstance3D.new()
	mi.name = name
	mi.mesh = made["mesh"]
	mi.transform = at
	mi.visibility_range_end = range_end + float(made["radius"])
	mi.visibility_range_end_margin = margin
	parent.add_child(mi)
