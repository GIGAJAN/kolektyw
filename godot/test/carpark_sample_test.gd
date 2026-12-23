# The look sample of the night car park (#860): the scene loads, its parts and colliders are there, no part is one flat colour, one shadow lamp at most,
# and the baked pictures keep to the palette and to 512 px / 24 colours.
#   godot --headless --path godot -s res://test/carpark_sample_test.gd        prints "CARPARK SAMPLE OK"
extends SceneTree

const Pal := preload("res://scripts/palette.gd")
const PARTS := ["Look/Ground00", "Look/Ground12", "Look/Puddles", "Look/Garages", "Look/Booth", "Look/Fence", "Look/FenceCut", "Look/Yard", "Look/Saloon1", "Look/Saloon2", "Look/Estate3",
	"Look/Weeds", "LampCars/Post", "LampCars/Light", "LampGarages/Light", "BoothBulb", "DarkEdge/Wood", "DarkEdge/Blocks", "FarGround", "RetroPass"]
const BODIES := ["GroundBody", "Saloon1", "Saloon2", "Estate3", "Garage0", "Garage1", "Garage2Back", "Garage2BentLeaf", "Garage3", "Garage4", "Booth", "FenceNorth", "FenceEast", "FenceWest", "FenceSouthLeft",
	"FenceSouthRight", "Tyres", "LampCars/PostBody", "LampGarages/PostBody"]
const SHEETS := ["ground_00", "ground_01", "ground_02", "ground_10", "ground_11", "ground_12", "puddles", "garages", "booth", "fence", "yard", "saloon_1", "saloon_2", "estate_3", "blocks"]
const MAX_TRIANGLES := 30000

var _bad := 0

func _initialize() -> void:
	_run()

func _check(ok: bool, what: String) -> void:
	if not ok:
		_bad += 1
		print("FAIL: ", what)

func _run() -> void:
	root.get_node("Places").set("autostart", false)
	var place := (load("res://scenes/places/carpark_sample.tscn") as PackedScene).instantiate() as Node3D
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
	_check(tris > 8000 and tris < MAX_TRIANGLES, "%d triangles" % tris)
	_pictures()
	await _walk_space(place)
	print("carpark sample: %d triangles, %d shadow lamp" % [tris, shadows])
	print("CARPARK SAMPLE OK" if _bad == 0 else "CARPARK SAMPLE FAILED: %d" % _bad)
	quit(0 if _bad == 0 else 1)

func _pictures() -> void:
	var allowed := {}
	var consts := (Pal.new().get_script() as GDScript).get_script_constant_map()
	for k: String in consts:
		if consts[k] is Color:
			allowed[(consts[k] as Color).to_rgba32() >> 8] = true
	for f: String in SHEETS:
		var im := (load("res://materials/carpark/%s.png" % f) as Texture2D).get_image()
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

# The player starts outside, walks in through the gate, and nothing that looks solid lets him through.
func _walk_space(place: Node3D) -> void:
	var cfg := (load("res://scripts/game_data.gd") as GDScript).call("load_data", "carpark/sample") as Dictionary
	var at := (place.get_node("Spawn") as Node3D).position
	_check(at.z > float(cfg["fence"]["z1"]) + 1.0, "spawn %s is not outside the gate" % at)
	var player := place.get_node("Player") as CharacterBody3D
	for i in 40:
		await physics_frame
	_check(absf(player.global_position.y) < 0.05, "the player stands at y %.3f, the ground is at 0" % player.global_position.y)
	var from := func(x: float, z: float) -> Transform3D: return Transform3D(Basis.IDENTITY, Vector3(x, 0.03, z))
	_check(not player.test_move(from.call(at.x, at.z), Vector3(0, 0, -8.0)), "cannot walk in through the gate")
	for t: Array in [[-6.0, 12.0, 0, -4], [12.0, 5.5, 6, 0], [-7.5, 4.0, -4, 0], [-7.5, -7.0, -4, 0], [3.0, -4.9, -3, 0], [3.9, -5.5, 3, 0], [8.8, -5.0, 3, 0], [7.6, 7.3, 3, 0], [0.0, -8.6, 0, -3]]:
		_check(player.test_move(from.call(t[0], t[1]), Vector3(t[2], 0, t[3])), "walked through something at %s" % [t])
	_check(not player.test_move(from.call(-8.0, -1.82), Vector3(-3.2, 0, 0)), "the forced garage door does not let him in")
	var sill := 0.42  # the estate: enough room to look under it at the exhaust
	var box := (place.get_node("Estate3").get_child(0) as CollisionShape3D).shape as BoxShape3D
	_check((place.get_node("Estate3") as Node3D).position.y - box.size.y * 0.5 >= sill - 0.001, "the estate's box reaches down to %.2f" % ((place.get_node("Estate3") as Node3D).position.y - box.size.y * 0.5))
