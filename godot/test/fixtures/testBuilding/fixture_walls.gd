# Cables snap to walls read from res://places/<id>/, where the fixture is not: hand the spawner its boxes (#822).
extends Node

func _ready() -> void:  # runs before the Pickups sibling below it
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://test/fixtures/testBuilding/testBuilding.place.json"))
	get_node("../Pickups").wall_boxes = (data["colliders"] as Array).map(func(c: Dictionary) -> Array:
		return [Vector3(c["center"][0], c["center"][1], c["center"][2]), Vector3(c["size"][0], c["size"][1], c["size"][2])])
