# Puts the floor items of one place (data/pickups.json under <place id>) into the scene, minus those already picked up
# (GameState "picked"). Added by bake_place.gd when pickups.json lists the place.
extends Node3D

const GameData := preload("res://scripts/game_data.gd")
const PickupScript := preload("res://scripts/pickup_item.gd")
const CableScript := preload("res://scripts/cable_run.gd")

@export var place_id := ""
@export var data_name := "pickups"  # which data file lists the spots ("depot6/loot" for depot 6)
var wall_boxes: Array = []  # set before add_child: boxes the cables snap to (see cable_run.gd)

func _ready() -> void:
	var gs := get_node("/root/GameState")
	for p in GameData.load_data(data_name).get(place_id, []):
		if gs.is_picked(place_id, String(p["id"])):
			continue
		var n: Node3D
		if p.has("spot"):  # a cable on a wall (cable_run.gd)
			n = CableScript.new()
			n.kind = String(p["spot"])
			n.snap = bool(p.get("snap", false))
			n.height = float(p.get("h", -1.0))
			n.wall_boxes = wall_boxes
		else:
			n = PickupScript.new()
		n.item_id = String(p["item"])
		n.spot_id = String(p["id"])
		n.place_id = place_id
		var pos := p["pos"] as Array
		n.position = Vector3(pos[0], pos[1], pos[2])
		add_child(n)
	for e in gs.dropped_in(place_id):
		spawn_dropped(e)

# A piece thrown out of the bag (GameState "dropped" entry): the same pickup, but taking it back clears it from "dropped".
func spawn_dropped(entry: Dictionary) -> Node3D:
	var n := PickupScript.new()
	n.item_id = String(entry["item"])
	n.spot_id = String(entry["uid"])
	n.place_id = place_id
	n.dropped = true
	var pos := entry["pos"] as Array
	n.position = Vector3(pos[0], pos[1], pos[2])
	add_child(n)
	return n
