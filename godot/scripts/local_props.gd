# Props from LICENSED packs ("PSX Post-Soviet Props"): no redistribution, so they are NOT in the repo.
# The glbs live in godot/licensed/ (git-excluded). RULE: this script must never break when they are missing (CI, a fresh
# clone): a prop whose file is absent is skipped silently, together with its collider (no invisible walls).
# Added by bake_place.gd when data/place_setup.json has "localProps" for the place. Each entry:
#   {"prop": "postsoviet/SM_Barrel_200L", "position": [x,y,z], "yawDeg", "pitchDeg"?, "size": [w,h,d] (the box collider, metres),
#    "collide"?: false, "tint"?: brightness multiplier}
# Origin of these models = ground centre, front +Z (their README), so y is the floor (or the shelf under it).
extends Node3D

const SETUP := "res://data/place_setup.json"
const ROOT := "res://licensed/%s.glb"

@export var place_id := ""

func _ready() -> void:
	var all := JSON.parse_string(FileAccess.get_file_as_string(SETUP)) as Dictionary
	var list := (all.get(place_id, {}) as Dictionary).get("localProps", []) as Array
	for p in list:
		_add_prop(p as Dictionary)

func _add_prop(p: Dictionary) -> void:
	var path := ROOT % p["prop"]
	if not ResourceLoader.exists(path):
		return  # licensed file not on this machine: no prop, no collider
	var packed := load(path) as PackedScene
	if packed == null:
		return
	var node := packed.instantiate() as Node3D
	var pos := p["position"] as Array
	node.position = Vector3(pos[0], pos[1], pos[2])
	node.rotation = Vector3(deg_to_rad(float(p.get("pitchDeg", 0.0))), deg_to_rad(float(p.get("yawDeg", 0.0))), 0.0)
	add_child(node)
	_restyle(node, float(p.get("tint", 1.0)))
	if bool(p.get("collide", true)) and p.has("size"):
		var sz := p["size"] as Array
		var body := StaticBody3D.new()
		body.name = "Collider_" + String(p["prop"]).get_file()
		body.position = node.position + Vector3(0.0, sz[1] * 0.5, 0.0)
		body.rotation.y = node.rotation.y
		var shape := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(sz[0], sz[1], sz[2])
		shape.shape = box
		body.add_child(shape)
		add_child(body)

# Hard pixels like the rest of the game (the pack asks for nearest filtering), and an optional brightness nudge.
func _restyle(n: Node, tint: float) -> void:
	if n is MeshInstance3D:
		var mi := n as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var m := mi.get_active_material(s)
			if m is BaseMaterial3D:
				var mm := (m as BaseMaterial3D).duplicate() as BaseMaterial3D
				mm.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
				mm.albedo_color = Color(mm.albedo_color.r * tint, mm.albedo_color.g * tint, mm.albedo_color.b * tint, mm.albedo_color.a)
				mi.set_surface_override_material(s, mm)
	for c in n.get_children():
		_restyle(c, tint)
