# Depot 6: a trip starts at a random one of the spots in data/depot6/entries.json (#1157). The draw is made only when
# somebody travels there (travel.gd offline, net_raid.gd in a joint raid, where the host draws for the room). A scene
# that is just instantiated (tests, tools/shot.gd, F6) has no entry and keeps the old east gate.
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")

static var next := ""  # entry id for the coming build, "" = the old east gate; depot6_builder.gd takes it and clears it

static func list() -> Array:
	return GameData.load_data("depot6/entries")["entries"]

## {} for "" or an id that is not in the table.
static func find(id: String) -> Dictionary:
	for e: Dictionary in list():
		if String(e["id"]) == id:
			return e
	return {}

static func pick() -> String:
	var rng := RandomNumberGenerator.new()
	rng.randomize()
	var all := list()
	return String(all[rng.randi_range(0, all.size() - 1)]["id"])

## The player, the Spawn marker, the bike (RaidRun) and its "[E]" door. To be called before the children's _ready:
## RaidRun builds the bike in its own, and the guards' mesh is baked round it.
static func apply(scene: Node, id: String) -> void:
	var e := find(id)
	if e.is_empty():
		return
	var player := scene.get_node_or_null("Player") as Node3D
	if player != null:
		_put(player, e["player"], 0.02)
	var marker := scene.get_node_or_null("Spawn") as Node3D
	if marker != null:
		_put(marker, e["player"], 0.0)
	var bike: Dictionary = e["bike"]
	var run := scene.get_node_or_null("RaidRun")
	if run != null:
		run.set("vehicle_position", Vector3(float(bike["x"]), 0.0, float(bike["z"])))
		run.set("vehicle_yaw_deg", float(bike["yawDeg"]))
	var door := scene.get_node_or_null("BikeDoor") as Node3D
	if door != null:
		door.position = Vector3(float(bike["x"]), 1.0, float(bike["z"]))

## The handcart's start in data/cart.json form ({"pos", "yawDeg"}), {} = keep the file's.
static func cart_spot(id: String) -> Dictionary:
	var e := find(id)
	if e.is_empty():
		return {}
	var c: Dictionary = e["cart"]
	return {"pos": [c["x"], 0.0, c["z"]], "yawDeg": c["yawDeg"]}

static func _put(node: Node3D, at: Dictionary, y: float) -> void:
	node.position = Vector3(float(at["x"]), y, float(at["z"]))
	node.rotation.y = deg_to_rad(float(at["yawDeg"]))
