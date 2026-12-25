# The second look sample of the seedy station bar (#1123), the house from outside: its parts, colliders and lamps are there, the pictures keep to the palette, the size limits hold,
# the sign and the sizes agree with the room's, and the real player walks from the road round the house, opens the front door, goes in to the counter and out again.
#   godot --headless --path godot -s res://test/bar_outside_sample_test.gd        prints "BAR OUTSIDE SAMPLE OK"
extends SceneTree

const Pal := preload("res://scripts/palette.gd")
const PARTS := ["OutFrontWest", "OutFrontEast", "OutBack", "OutEast", "OutWest", "OutTrim", "OutTrimCut", "OutRoof", "OutRoofCut", "OutCanopy", "OutCanopyCut", "OutCanopyLit", "OutBoard", "OutBench", "OutDoor",
	"OutBarrel", "OutCrates", "OutBin", "OutLitter", "OutGroundA", "OutGroundB", "OutGroundC", "OutGroundD", "OutEdgeCut"]
const BODIES := ["Ground", "WallNorth", "WallWest", "WallWestTop", "WallEast", "WallEastTop", "WallFrontLeft", "WallFrontRight", "DoorLintel", "CeilingBody", "Roof", "Bench", "Barrel", "Bin", "Crates",
	"EdgeNorth", "EdgeSouth", "EdgeWest", "EdgeEast", "Counter", "Radiator", "Fridge", "Partition", "Stool", "Table5", "Chair8"]
const SHEETS := ["out_front_west", "out_front_east", "out_back", "out_east", "out_west", "out_trim", "out_roof", "out_canopy", "out_bench", "out_door", "out_yard", "out_ground_a", "out_ground_b", "out_ground_c", "out_ground_d", "out_edge"]
const MAX_TRIANGLES := 16000  # the outside alone; the room has its own limit (bar_sample_test.gd)
const STEP := 3.0  # metres a second

var _bad := 0
var _place: Node3D
var _player: CharacterBody3D

func _initialize() -> void:
	_run()

func _check(ok: bool, what: String) -> void:
	if not ok:
		_bad += 1
		print("FAIL: ", what)

func _run() -> void:
	root.get_node("Places").set("autostart", false)
	_place = (load("res://scenes/places/bar_outside_sample.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(_place)
	_player = _place.get_node("Player") as CharacterBody3D
	await process_frame
	for p: String in PARTS:
		_check(_place.has_node("Outside/" + p), "missing part " + p)
	for b: String in BODIES:
		var body := _place.get_node_or_null(b) as StaticBody3D
		_check(body != null and (body.get_child(0) as CollisionShape3D).shape != null, "missing collider " + b)
	_check(not _place.has_node("Look/Night") and not _place.has_node("Look/Door"), "the room's painted night or shut door is still there")
	var tris := _triangles()
	_lights()
	_pictures()
	_slope()
	await _round()
	await _in_and_out()
	print("bar outside: %d triangles" % tris)
	print("BAR OUTSIDE SAMPLE OK" if _bad == 0 else "BAR OUTSIDE SAMPLE FAILED: %d" % _bad)
	quit(0 if _bad == 0 else 1)

func _triangles() -> int:
	var tris := 0
	var all := (_place.get_node("Outside") as Node).find_children("*", "MeshInstance3D", true, false)
	all.append(_place.get_node("FrontDoor/Pivot/Leaf"))
	for n in all:
		var mi := n as MeshInstance3D
		tris += mi.mesh.get_faces().size() / 3
		_check(mi.material_override is StandardMaterial3D and (mi.material_override as StandardMaterial3D).albedo_texture != null, "one flat colour on " + str(mi.get_path()))
		_check(mi.layers == (3 if mi.name in [&"OutDoor", &"Leaf"] else 2), "%s would be lit through the walls" % mi.name)
	_check(tris > 5000 and tris <= MAX_TRIANGLES, "%d triangles" % tris)
	return tris

func _lights() -> void:
	var shadows := []
	for l in _place.find_children("*", "Light3D", true, false):
		if not _player.is_ancestor_of(l) and (l as Light3D).shadow_enabled:
			shadows.append(String(l.name))
	shadows.sort()
	_check(shadows == ["Bulb", "CanopyLamp"], "shadow lamps: %s" % [shadows])
	var lamp := _place.get_node("CanopyLamp") as SpotLight3D
	_check(lamp.position.is_equal_approx(Vector3(-2.55, 2.32, 7.15)) and lamp.global_basis.z.dot(Vector3.UP) > 0.99, "the canopy lamp at %s does not shine down" % lamp.position)

func _pictures() -> void:
	var allowed := {}
	var consts := (Pal.new().get_script() as GDScript).get_script_constant_map()
	for k: String in consts:
		if consts[k] is Color:
			allowed[(consts[k] as Color).to_rgba32() >> 8] = true
	for f: String in SHEETS:
		var im := (load("res://materials/bar/%s.png" % f) as Texture2D).get_image()
		_check(im.get_width() <= 512 and im.get_height() <= 512, f + " is bigger than 512 px")
		_check(im.has_mipmaps(), f + " has no mipmaps: it would shimmer")
		var seen := {}
		var wrong := 0
		for y in range(0, im.get_height(), 2):
			for x in range(0, im.get_width(), 2):
				var c := im.get_pixel(x, y)
				if c.a > 0.05:
					var key := c.to_rgba32() >> 8
					seen[key] = true
					wrong += 0 if allowed.has(key) else 1
		_check(wrong == 0, "%s: %d pixels outside the palette" % [f, wrong])
		_check(seen.size() >= 6 and seen.size() <= 24, "%s: %d colours" % [f, seen.size()])

# One slope, low at the back; the roof box lies on the walls and under the drawn sheets; nothing sticks up through it.
func _slope() -> void:
	var space := _place.get_world_3d().direct_space_state
	var tops := []
	for z: float in [-0.5, 1.6, 5.0, 7.0]:
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(Vector3(-0.4, 9.0, z), Vector3(-0.4, 0.0, z)))
		tops.append(snappedf((hit["position"] as Vector3).y, 0.01) if not hit.is_empty() else 0.0)
		_check(not hit.is_empty() and (hit["collider"] as Node).name == &"Roof", "no roof over z %.1f" % z)
	_check(tops[0] < tops[1] and tops[1] < tops[2] and tops[2] < tops[3], "the roof does not climb to the street: %s" % [tops])
	var box := (_place.get_node("Outside/OutRoofCut") as MeshInstance3D).get_aabb()
	_check(absf(box.position.z + 0.65) < 0.15 and absf(box.end.z - 7.1) < 0.08 and absf(box.position.x + 5.5) < 0.05 and absf(box.end.x - 4.5) < 0.05, "the roof covers %s" % box)
	print("roof height from back to street: %s" % [tops])

# --- walking ----------------------------------------------------------------------------------------------------------

# With the real player body, straight from point to point; false = something stopped him.
func _go(way: Array) -> bool:
	_player.set_physics_process(false)
	for to: Vector2 in way:
		var left := 12.0
		while left > 0.0:
			var off := to - Vector2(_player.global_position.x, _player.global_position.z)
			if off.length() < 0.08:
				break
			var v := off.normalized() * minf(STEP, off.length() * 60.0)
			_player.velocity = Vector3(v.x, -1.0, v.y)
			_player.move_and_slide()
			left -= 1.0 / 60.0
			await physics_frame
		if left <= 0.0:
			print("stopped at %s on the way to %s" % [_player.global_position, to])
			return false
		if absf(_player.global_position.y) > 0.06:
			print("at height %.2f near %s" % [_player.global_position.y, to])
			return false
	return true

func _round() -> void:
	var at := (_place.get_node("Spawn") as Node3D).position
	_check(at.is_equal_approx(Vector3(4.0, 0.0, 13.0)), "spawn at %s" % at)
	for i in 30:
		await physics_frame
	_check(absf(_player.global_position.y) < 0.05, "the player stands at y %.3f" % _player.global_position.y)
	_check(await _go([Vector2(5.4, 8.0), Vector2(5.4, -1.6), Vector2(-6.0, -1.6), Vector2(-6.0, 8.2), Vector2(-2.55, 8.2)]), "no way round the house")
	for t: Array in [["the front wall", -4.2, 7.5, 0, -1], ["the shop window", 3.0, 7.6, 0, -1], ["the bench", 1.1, 8.0, 0, -1], ["the east wall", 5.2, 3.0, -1, 0], ["the west wall", -6.2, 3.0, 1, 0], ["the back wall", 1.0, -1.2, 0, 1],
			["the back door", -2.3, -1.2, 0, 1], ["the barrel", 3.9, -1.9, 0, 1], ["the crates", -0.4, -1.9, 0, 1], ["the bin", -3.8, -1.9, 0, 1], ["the shut front door", -2.55, 7.4, 0, -1],
			["the growth in the north", 0.0, -7.6, 0, -1], ["the growth in the south", 0.0, 16.6, 0, 1], ["the growth in the west", -12.6, 4.0, -1, 0], ["the growth in the east", 11.6, 4.0, 1, 0]]:
		_check(_player.test_move(Transform3D(Basis.IDENTITY, Vector3(t[1], 0.03, t[2])), Vector3(t[3], 0, t[4]) * 1.2), "walked through " + str(t[0]))

func _in_and_out() -> void:
	var door := _place.get("door") as SwingDoor
	_check(await _go([Vector2(-2.55, 7.6)]), "no way to the door")
	door.asked.emit(door)  # what E does
	for i in 90:
		await physics_frame
	_check(door.want == 1 and door.is_still(), "the door did not open inwards: %d" % door.want)
	_check((door.get_node("Pivot") as Node3D).global_basis.x.dot(Vector3.FORWARD) > 0.95, "the leaf swings into the street")
	_check(await _go([Vector2(-2.5, 5.9), Vector2(-2.4, 3.1), Vector2(0.45, 3.1), Vector2(2.0, 2.9), Vector2(2.0, 1.95)]), "no way in to the counter")
	_check(await _go([Vector2(2.0, 2.9), Vector2(0.45, 3.1), Vector2(-2.4, 3.1), Vector2(-2.5, 5.9), Vector2(-2.55, 8.0)]), "no way out again")
	door.asked.emit(door)
	for i in 90:
		await physics_frame
	_check(door.want == 0 and _player.test_move(Transform3D(Basis.IDENTITY, Vector3(-2.55, 0.03, 7.4)), Vector3(0, 0, -1.2)), "the door does not shut")
