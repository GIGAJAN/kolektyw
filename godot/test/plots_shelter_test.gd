# The lean-to on the allotments (#830): you walk in from the gate and reach the bed and the wardrobe; the walls stop you and your head
# is free; a sleep there does exactly what the same sleep in the cellar does; the wardrobe is the cellar's stash, both ways and over a
# saved game; the lamp stays small; the pictures keep the rules (512 px, 24 colours).
#   godot --headless --path godot -s res://test/plots_shelter_test.gd        prints "PLOTS_SHELTER OK"
extends SceneTree

const Shelter := preload("res://scripts/plots/plots_shelter.gd")
const BONES := {"legs": 20.0, "arms": 10.0}
const MAX_TRIANGLES := 9000

var _bad := 0
var _gs: Node
var _cfg: Dictionary
var _place: Node3D
var _in: Transform3D   # from the shelter's own frame to the site's

func _initialize() -> void:
	_run()

func _check(ok: bool, what: String) -> void:
	if not ok:
		_bad += 1
		print("PLOTS_SHELTER FAIL: " + what)

func _go(id: String) -> void:
	if _place != null:
		_place.free()
	root.get_node("Places").set("current", id)
	_place = (load("res://scenes/places/%s.tscn" % id) as PackedScene).instantiate() as Node3D
	root.add_child(_place)
	current_scene = _place
	for i in 20:
		await physics_frame

func _run() -> void:
	DirAccess.remove_absolute("user://save.json")
	root.size = Vector2i(1280, 720)  # --headless has a tiny window
	root.get_node("Places").set("autostart", false)
	_gs = root.get_node("GameState")
	_gs.reset_state()
	_cfg = JSON.parse_string(FileAccess.get_file_as_string("res://data/plots/shelter.json"))
	_in = Shelter.place(_cfg)
	await process_frame

	await _go("cellar")
	var there := _sleeps()
	_gs.state["inventory"] = []
	_gs.state["bag"] = ["old_radio"]
	_place.get_node("Stash").call("unload")  # put away in the cellar
	_gs.state = {}
	_gs.load_game()

	await _go("plots")
	_look()
	_walls()
	await _walk()
	_check(_gs.count_item("old_radio") == 1, "what the cellar's cupboard holds is not in the save")
	_wardrobe()
	var here := _sleeps()
	print("PLOTS_SHELTER: a sleep here %s" % [here])
	_check(str(here) == str(there), "a sleep differs: cellar %s, plots %s" % [there, here])

	await _go("cellar")
	_gs.state = {}
	_gs.load_game()
	_place.get_node("Stash").call("open")
	var heaps: Dictionary = _place.get_node("Stash").get("cupboard").heaps
	_check(heaps.has("medal") and not heaps.has("old_radio"), "the cellar's cupboard shows %s after the plots" % [heaps.keys()])
	_place.get_node("Stash").call("close")
	DirAccess.remove_absolute("user://save.json")
	print("PLOTS_SHELTER %s" % ("OK" if _bad == 0 else "FAIL"))
	quit(0 if _bad == 0 else 1)

# Three sleeps from the same start: day, minutes, heat, legs, arms and the note after each.
func _sleeps() -> Array:
	var out := []
	for s: Array in [[23.0, "morning"], [1.0, "morning"], [10.0, "short"]]:
		_gs.state["day"] = 1
		_gs.state["minutes"] = s[0] * 60.0
		_gs.state["heat"] = 40.0
		_gs.state["health"] = BONES.duplicate()
		var note: String = _place.get_node("Bed").call("apply", s[1])
		var h := _place.get_node("Player/Health")
		out.append([int(_gs.state["day"]), roundi(_gs.state["minutes"]), _gs.state["heat"], h.hp("legs"), h.hp("arms"), note])
	_check(out[0][0] == 2 and out[0][1] == 420 and out[0][3] > BONES["legs"] and out[2][3] == BONES["legs"], "sleep does not do its work: %s" % [out])
	return out

func _wardrobe() -> void:
	var stash := _place.get_node("Stash")
	stash.call("open")
	_check(stash.get("cupboard").heaps.has("old_radio"), "the radio put away in the cellar is not in the wardrobe here")
	stash.get("view").walk._finish(1.0)
	_check(stash.call("use", "old_radio"), "it cannot be taken out here")
	_check(_gs.state["bag"] == ["old_radio"] and _gs.count_item("old_radio") == 0, "taken out, but the bag holds %s" % [_gs.state["bag"]])
	_gs.state["bag"] = ["medal"]
	stash.call("use", "bag")
	_check(_gs.count_item("medal") == 1 and (_gs.state["bag"] as Array).is_empty(), "the bag was not unpacked")
	stash.call("close")
	stash.get("view").walk._finish(0.0)
	_check(not paused, "the game stands still after closing the wardrobe")

func _look() -> void:
	var tris := 0
	var look := _place.get_node("Shelter/ShelterLook")
	for mi: MeshInstance3D in look.get_children():
		tris += mi.mesh.get_faces().size() / 3
	print("PLOTS_SHELTER: %d meshes, %d triangles" % [look.get_child_count(), tris])
	_check(tris > 0 and tris < MAX_TRIANGLES, "%d triangles" % tris)
	for part: String in ["walls", "roof", "in", "yard"]:
		var img := (load("res://materials/plots/site_shelter_%s.png" % part) as Texture2D).get_image()
		var colours := {}
		for y in img.get_height():
			for x in img.get_width():
				var c := img.get_pixel(x, y)
				if c.a > 0.5:
					colours[c.to_rgba32()] = true
		_check(maxi(img.get_width(), img.get_height()) <= 512 and img.has_mipmaps() and colours.size() <= 24, "%s: %s, %d colours" % [part, img.get_size(), colours.size()])
	var lamps := _place.get_node("Shelter").find_children("*", "Light3D", true, false)
	_check(lamps.size() == 1, "%d lamps in the shelter" % lamps.size())
	var lamp := lamps[0] as OmniLight3D
	_check(lamp.omni_range <= 4.0 and lamp.light_energy < 1.5 and lamp.shadow_enabled, "the lamp lights more than the shelter")
	_check(not (_place.get_node("Bed/BedModel") as Node3D).visible, "the cellar's pallet bed lies inside the iron one")

func _body_fits(at: Vector3) -> bool:
	var p := _place.get_node("Player") as CharacterBody3D
	var shape := p.get_node("CollisionShape3D") as CollisionShape3D
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape.shape
	q.transform = Transform3D(Basis.IDENTITY, _in * at + shape.position)
	q.exclude = [p.get_rid()]
	q.collision_mask = p.collision_mask
	return p.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

# Free floor to turn round on with the head clear, and every wall holds from both sides, also in a jump.
func _walls() -> void:
	for at: Vector3 in [Vector3(-1.0, 0.03, 0.9), Vector3(-0.4, 0.03, 0.3), Vector3(0.9, 0.03, 0.6), Vector3(0.9, 0.03, -0.4), Vector3(-1.05, 0.03, 0.1), Vector3(-1.0, 0.1, 1.5)]:
		_check(_body_fits(at), "no room to stand at %s" % at)
	var player := _place.get_node("Player") as CharacterBody3D
	for y: float in [0.05, 0.7]:
		for w: Array in [[Vector3(-1.0, y, 0.9), Vector3(-3.0, 0, 0)], [Vector3(0.9, y, -0.2), Vector3(3.0, 0, 0)], [Vector3(0.55, y, 0.3), Vector3(0, 0, -3.5)], [Vector3(0.9, y, 0.6), Vector3(0, 0, 3.0)],
				[Vector3(-3.6, y, 0.3), Vector3(3.0, 0, 0)], [Vector3(3.6, y, 0.0), Vector3(-3.0, 0, 0)], [Vector3(0.0, y, -3.0), Vector3(0, 0, 3.0)], [Vector3(2.0, y, 3.4), Vector3(0, 0, -3.0)]]:
			_check(player.test_move(_in * Transform3D(Basis.IDENTITY, w[0]), _in.basis * (w[1] as Vector3)), "a way through the wall from %s" % w[0])

func _turn_to(target: Vector3) -> void:
	var p := _place.get_node("Player") as CharacterBody3D
	var head := p.get_node("Head") as Node3D
	var to := target - head.global_position
	p.rotation.y = atan2(-to.x, -to.z)
	head.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())

# On foot from the gate: up the path, in through the open front, to the bed and to the wardrobe; E works at both.
func _walk() -> void:
	var p := _place.get_node("Player") as CharacterBody3D
	var bed: Array = _cfg["bed"]["at"]
	var box: Array = _cfg["stash"]["at"]
	for stop: Array in [[[Vector3(2.4, 0, 16.0), Vector3(6.6, 0, 15.6), _in * Vector3(-0.9, 0, 0.35)], _in * Vector3(bed[0], 0.45, bed[2] + 0.2), "Bed"],
			[[_in * Vector3(0.75, 0, 0.6)], _in * Vector3(box[0], 1.2, box[2]), "Stash"]]:
		Input.action_press("move_forward")
		for goal: Vector3 in stop[0]:
			var left := 900
			while left > 0 and Vector2(p.global_position.x - goal.x, p.global_position.z - goal.z).length() > 0.25:
				_turn_to(Vector3(goal.x, p.global_position.y + 1.6, goal.z))
				await physics_frame
				left -= 1
			_check(left > 0, "stuck at %s on the way to the %s" % [_in.affine_inverse() * p.global_position, stop[2]])
		Input.action_release("move_forward")
		for i in 30:
			_turn_to(stop[1])
			await physics_frame
		var station := _place.get_node(String(stop[2]))
		for on: bool in [true, false]:
			var e := InputEventKey.new()
			e.physical_keycode = KEY_E
			e.keycode = KEY_E
			e.pressed = on
			Input.parse_input_event(e)
			await physics_frame
			await physics_frame
		_check(station.get("is_open"), "E does not open the %s from %s" % [stop[2], _in.affine_inverse() * p.global_position])
		if station.get("is_open"):
			station.call("close")
		for i in 120:
			await process_frame
		_check(not paused, "the game stands still after the " + String(stop[2]))
