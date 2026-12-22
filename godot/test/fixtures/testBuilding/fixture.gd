# The old test building as a raid place that only tests know (#822). register() puts its data into GameData's cache and
# answers for the scene path travel.gd and the tests load, so no game code knows about it.
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const DIR := "res://test/fixtures/testBuilding/"
const SCENE_PATH := "res://scenes/places/testBuilding.tscn"  # not a file: the resource cache answers for it

static var _scene: PackedScene  # holding it keeps the cache entry alive

static func register() -> void:
	if _scene != null:
		return
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(DIR + "fixture.json"))
	(GameData.load_data("travel_places")["places"] as Array).insert(1, data["travel"])
	GameData.load_data("place_setup")["testBuilding"] = data["setup"]
	GameData.load_data("pickups")["testBuilding"] = data["pickups"]
	_scene = load(DIR + "testBuilding.tscn")
	_scene.take_over_path(SCENE_PATH)
