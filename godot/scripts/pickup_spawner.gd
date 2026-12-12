# Puts the floor items of one place (data/pickups.json under <place id>) into the scene, minus those already picked up
# (GameState "picked"). Added by bake_place.gd when pickups.json lists the place.
extends Node3D

const GameData := preload("res://scripts/game_data.gd")
const PickupScript := preload("res://scripts/pickup_item.gd")

@export var place_id := ""

func _ready() -> void:
	var gs := get_node("/root/GameState")
	for p in GameData.load_data("pickups").get(place_id, []):
		if gs.is_picked(place_id, String(p["id"])):
			continue
		var pos := p["pos"] as Array
		spawn(String(p["item"]), String(p["id"]), Vector3(pos[0], pos[1], pos[2]), false)
	# Things the player threw out of the bag here earlier.
	for d in gs.dropped_in(place_id):
		var dp := d["pos"] as Array
		spawn(String(d["item"]), String(d["id"]), Vector3(dp[0], dp[1], dp[2]), true)

func spawn(item_id: String, spot_id: String, pos: Vector3, dropped: bool) -> Node3D:
	var n := PickupScript.new()
	n.item_id = item_id
	n.spot_id = spot_id
	n.place_id = place_id
	n.dropped = dropped
	n.position = pos
	add_child(n)
	return n
