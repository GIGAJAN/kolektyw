# The look sample of the collective farm (#854): the scene loads, its parts and colliders are there, no part is one flat colour, one shadow lamp at most,
# and the baked pictures keep to the palette and to 512 px / 24 colours.
#   godot --headless --path godot -s res://test/pgr_sample_test.gd        prints "PGR SAMPLE OK"
extends SceneTree

const Pal := preload("res://scripts/palette.gd")
const PARTS := ["Look/Wall", "Look/Ends", "Look/Ground0", "Look/Ground1", "Look/Shed", "Look/ShedCut", "Look/Gate", "Look/RoofCut", "Look/Yard", "Look/YardCut", "Look/Weeds",
	"LampPost/Post", "LampPost/Glass", "LampPost/Light", "DarkEdge/Wood", "FarGround", "RetroPass"]
const BODIES := ["GroundBody", "WallLeft", "WallRight", "WallOverGate", "Gate", "Trough", "Churn", "Harrow", "Tyre", "Apron", "LampPost/PostBody"]
const MAX_TRIANGLES := 15000

var _bad := 0

func _initialize() -> void:
	_run()

func _check(ok: bool, what: String) -> void:
	if not ok:
		_bad += 1
		print("FAIL: ", what)

func _run() -> void:
	root.get_node("Places").set("autostart", false)
	var place := (load("res://scenes/places/pgr_sample.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(place)
	await process_frame
	for p: String in PARTS:
		_check(place.has_node(p), "missing part " + p)
	for b: String in BODIES:
		var body := place.get_node_or_null(b) as StaticBody3D
		_check(body != null and (body.get_child(0) as CollisionShape3D).shape != null, "missing collider " + b)
	var shadows := 0
	for l in place.find_children("*", "Light3D", true, false):
		if (l is SpotLight3D or l is OmniLight3D) and (l as Light3D).shadow_enabled and not place.get_node("Player").is_ancestor_of(l):
			shadows += 1
	_check(shadows <= 1, "%d shadow lamps, at most 1" % shadows)
	var tris := 0
	for n in place.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if place.get_node("Player").is_ancestor_of(mi):
			continue
		tris += mi.mesh.get_faces().size() / 3
		var mat := mi.material_override
		if mi.name == &"Glass":  # the glowing glass of the lamp
			continue
		_check(mat is ShaderMaterial or (mat is StandardMaterial3D and (mat as StandardMaterial3D).albedo_texture != null), "one flat colour on " + str(mi.get_path()))
	_check(tris > 3000 and tris < MAX_TRIANGLES, "%d triangles" % tris)
	_pictures()
	await _walk_space(place)
	print("pgr sample: %d triangles, %d shadow lamp" % [tris, shadows])
	print("PGR SAMPLE OK" if _bad == 0 else "PGR SAMPLE FAILED: %d" % _bad)
	quit(0 if _bad == 0 else 1)

func _pictures() -> void:
	var allowed := {}
	var consts := (Pal.new().get_script() as GDScript).get_script_constant_map()
	for k: String in consts:
		if consts[k] is Color:
			allowed[(consts[k] as Color).to_rgba32() >> 8] = true
	for f: String in ["wall", "ends", "ground_0", "ground_1", "shed", "gate", "roof", "yard", "lamp_post"]:
		var im := (load("res://materials/pgr/%s.png" % f) as Texture2D).get_image()
		_check(im.get_width() <= 512 and im.get_height() <= 512, f + " is bigger than 512 px")
		_check(im.has_mipmaps(), f + " has no mipmaps: it would shimmer")
		var seen := {}
		var outside := 0
		for y in range(0, im.get_height(), 2):
			for x in range(0, im.get_width(), 2):
				var c := im.get_pixel(x, y)
				if c.a > 0.5:
					var key := c.to_rgba32() >> 8
					seen[key] = true
					outside += 0 if allowed.has(key) else 1
		_check(outside == 0, "%s: %d pixels outside the palette" % [f, outside])
		_check(seen.size() >= 8 and seen.size() <= 24, "%s: %d colours" % [f, seen.size()])

# The player starts on open ground and the half-open gate lets him through.
func _walk_space(place: Node3D) -> void:
	var cfg := (load("res://scripts/game_data.gd") as GDScript).call("load_data", "pgr/sample") as Dictionary
	var g: Dictionary = cfg["wall"]["gate"]
	var free := float(g["leafX"]) - float(g["leafW"]) * 0.5 - float(g["x0"])
	_check(free > 1.0, "the gate leaves only %.2f m open" % free)
	var at := (place.get_node("Spawn") as Node3D).position
	_check(at.z > 8.0 and at.y >= 0.05, "spawn %s" % at)
	var player := place.get_node("Player") as CharacterBody3D
	for i in 40:
		await physics_frame
	_check(absf(player.global_position.y - 0.05) < 0.03, "the player stands at y %.3f, the ground is at 0.05" % player.global_position.y)
	var pad := float(cfg["apron"]["h"]) + 0.02
	var from := func(x: float) -> Transform3D: return Transform3D(Basis.IDENTITY, Vector3(x, pad, 1.2))
	_check(not player.test_move(from.call(float(g["x0"]) + free * 0.5), Vector3(0, 0, -3.0)), "cannot walk in through the open half of the gate")
	_check(player.test_move(from.call(float(g["leafX"])), Vector3(0, 0, -3.0)), "walked through the gate leaf")
	_check(player.test_move(from.call(-1.0), Vector3(0, 0, -3.0)), "walked through the wall")
