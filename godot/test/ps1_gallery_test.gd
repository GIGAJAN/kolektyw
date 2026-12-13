# Headless test of the PS1 texture gallery (#472): scenes/places/ps1_gallery.tscn built from data/ps1_pack.json.
#   godot --headless --path godot -s res://test/ps1_gallery_test.gd
# Prints "PS1_GALLERY OK" (exit 0) or "PS1_GALLERY FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const LEVELS := ["light", "base", "heavy"]

func _initialize() -> void:
	var texs := (GameData.load_data("ps1_pack")["PS1"] as Dictionary)["textures"] as Dictionary
	var scene := (load("res://scenes/places/ps1_gallery.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	await process_frame  # _ready of the gallery builds the rows
	if not scene.has_node("Spawn") or not scene.has_node("Player"):
		return _fail("no Spawn or Player")
	var walls := 0
	var floors := 0
	for name in texs:
		var e := texs[name] as Dictionary
		var is_floor := String(e.get("surface", "")) == "floor"
		for i in 3:
			var mat_name: String = name if i == 1 else "%s_%s" % [name, LEVELS[i]]
			var path := "res://materials/ps1/%s.tres" % mat_name
			var wall := scene.get_node_or_null("Wall_%s" % mat_name)
			if wall == null:
				return _fail("no wall sample for %s" % mat_name)
			walls += 1
			if (wall.get_node("Mesh") as MeshInstance3D).material_override.resource_path != path:
				return _fail("%s: wrong material" % mat_name)
			var patch := scene.get_node_or_null("Floor_%s" % mat_name)
			if is_floor:
				if patch == null or (patch.get_node("Mesh") as MeshInstance3D).material_override.resource_path != path:
					return _fail("%s: floor patch missing or wrong material" % mat_name)
				floors += 1
			elif patch != null:
				return _fail("%s: has a floor patch but is not a floor kind" % mat_name)
	if walls != texs.size() * 3 or floors == 0:
		return _fail("counts: %d walls, %d floor patches" % [walls, floors])
	print("PS1_GALLERY OK: %d wall samples, %d floor patches" % [walls, floors])
	quit(0)

func _fail(why: String) -> void:
	print("PS1_GALLERY FAIL: %s" % why)
	quit(1)
