# The allotment sample (#827): the scene loads, the player stands in it, the named parts and colliders are there, sizes suit a 1.7 m eye,
# and no surface is one flat colour (every picture: at least 8 colours, at most 24, at most 512 px, with mipmaps).
#   godot --headless --path godot -s res://test/plots_sample_test.gd        prints "PLOTS_SAMPLE OK"
extends SceneTree

const PARTS := ["Shed", "ShedCut", "Roof", "RoofCut", "Fence", "FenceCut", "Bathtub", "Tree", "Beds", "BedsCut", "Ground", "Skirt", "Puddle", "FarGround"]
const BODIES := ["ShedBody", "BarrelBody", "FenceBody0", "FenceBody1", "TreeBody", "BathtubBody", "GroundBody"]
const MAX_TRIANGLES := 12000

var _bad := 0

func _initialize() -> void:
	_run()

func _check(ok: bool, what: String) -> void:
	if not ok:
		_bad += 1
		print("PLOTS_SAMPLE FAIL: " + what)

func _run() -> void:
	root.get_node("Places").set("autostart", false)
	var scene := (load("res://scenes/places/plots_sample.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(scene)
	for i in 90:
		await physics_frame
	var player := scene.get_node("Player") as CharacterBody3D
	_check(absf(player.position.y) < 0.1, "the player does not stand on the ground: y = %.2f" % player.position.y)
	var tris := 0
	var looks := {}
	for n in PARTS:
		var mi := scene.get_node_or_null("Look/" + n) as MeshInstance3D
		_check(mi != null and mi.mesh != null, "no part " + n)
		if mi == null:
			continue
		tris += mi.mesh.get_faces().size() / 3
		looks[mi.material_override] = n
	_check(scene.get_node("Look").get_child_count() == PARTS.size(), "a part this test does not know")
	_check(tris > 0 and tris < MAX_TRIANGLES, "%d triangles" % tris)
	for m: Material in looks:
		_picture(m, looks[m])
	for n in BODIES:
		var b := scene.get_node_or_null(n)
		_check(b is StaticBody3D and b.get_child_count() == 1 and (b.get_child(0) as CollisionShape3D).shape != null, "no collider " + n)
	_check((scene.get_node("DoorLamp") as OmniLight3D).shadow_enabled, "the door lamp throws no shadow")
	_sizes()
	print("PLOTS_SAMPLE %s (%d triangles, %d materials)" % ["OK" if _bad == 0 else "FAIL", tris, looks.size()])
	quit(0 if _bad == 0 else 1)

func _picture(m: Material, part: String) -> void:
	var tex: Texture2D = null
	if m is ShaderMaterial:
		tex = (m as ShaderMaterial).get_shader_parameter("tex")
	elif m is StandardMaterial3D:
		tex = (m as StandardMaterial3D).albedo_texture
	_check(tex != null, part + " has no picture: a flat colour")
	if tex == null:
		return
	_check(maxi(tex.get_width(), tex.get_height()) <= 512, "%s: %d x %d px" % [part, tex.get_width(), tex.get_height()])
	var img := tex.get_image()
	_check(img.has_mipmaps(), part + ": no mipmaps, it would shimmer")
	var colours := {}
	for y in img.get_height():
		for x in img.get_width():
			var c := img.get_pixel(x, y)
			if c.a > 0.5:
				colours[c.to_rgba32()] = true
	_check(colours.size() >= 8 and colours.size() <= 24, "%s: %d colours" % [part, colours.size()])

# Human sizes (issue #827): door 0.8 x 1.9, eaves 2.1 to 2.3, fence 1.5 to 1.7 high and about 5 m long.
func _sizes() -> void:
	var cfg := JSON.parse_string(FileAccess.get_file_as_string("res://data/plots/sample.json")) as Dictionary
	var s := cfg["shed"] as Dictionary
	_check(is_equal_approx(s["door"]["w"], 0.8) and is_equal_approx(s["door"]["h"], 1.9), "door size")
	_check(float(s["eaves"]) >= 2.1 and float(s["eaves"]) <= 2.3, "eaves")
	var long := 0.0
	var posts := cfg["fence"]["posts"] as Array
	for i in posts.size():
		_check(float(posts[i]["h"]) >= 1.5 and float(posts[i]["h"]) <= 1.7, "post %d is %.2f m" % [i, posts[i]["h"]])
		if i > 0:
			long += Vector2(posts[i]["at"][0], posts[i]["at"][1]).distance_to(Vector2(posts[i - 1]["at"][0], posts[i - 1]["at"][1]))
	_check(absf(long - 5.0) < 0.2, "fence %.2f m long" % long)
