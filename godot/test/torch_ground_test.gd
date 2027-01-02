# The pool the torch throws on the ground ahead (#1216, scripts/torch_ground.gd, data/night.json "ground"): there with the gaze level, on
# the ground 2.5 to 6 m ahead; gone at -30 degrees, looking up and with the torch off; the beam itself untouched; turned with the
# player; its light hangs beyond near walls and never reaches a floor below; none behind what you stand in front of (a door jamb), but
# there through the open door; it neither blinks nor jumps when you walk past things; plants in it are lit on both sides; none in the
# cellar; and what gives you away is the same number with it and without it.
#   godot --headless --path godot --fixed-fps 60 -s res://test/torch_ground_test.gd        prints "TORCH GROUND OK"
# What it looks like needs a window: tools/torch_ground_shots.gd
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const EYE := 1.7
const SPOTS := {"yard": Vector3(10.0, 0.0, 52.0), "lamp at the hall gate": Vector3(-35.2, 0.1, 49.0), "moon patch": Vector3(-75.5, 0.1, 38.6)}

var _bad := 0
var _player: CharacterBody3D
var _beam: SpotLight3D
var _pool: SpotLight3D

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	root.get_node("WorldClock").set_process(false)
	root.get_node("GameState").state["minutes"] = 1260.0
	_run()

func _check(ok: bool, what: String) -> void:
	if not ok:
		_bad += 1
		print("FAIL: ", what)

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _look(yaw: float, pitch: float) -> void:
	_player.rotation.y = deg_to_rad(yaw)
	(_player.get_node("Head") as Node3D).rotation.x = deg_to_rad(pitch)
	_player.reset_physics_interpolation()
	await _frames(3)

func _run() -> void:
	var place := (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(place)
	current_scene = place
	await _frames(20)
	for n: String in ["Guards", "RaidRun"]:   # nobody may walk by with a torch of his own
		if place.has_node(n):
			place.get_node(n).free()
	for n in place.find_children("*", "Node", true, false):
		if n.has_method("_set_lit"):   # failing lamps: lit for good
			n.set_process(false)
			n.call("_set_lit", true)
	_player = place.get_node("Player")
	_player.set_physics_process(false)
	_beam = _player.get("_flashlight")
	_pool = _beam.get_node_or_null("TorchGround")
	_check(_pool != null, "no pool under the torch")
	if _pool != null:
		_player.global_position = SPOTS["yard"]
		await _light()
		await _doorway()
		await _walks()
		await _stealth()
	place.free()
	await _cellar()
	print("TORCH GROUND OK" if _bad == 0 else "TORCH GROUND FAILED: %d" % _bad)
	quit(0 if _bad == 0 else 1)

func _light() -> void:
	var lamp: Dictionary = GameData.load_data("flashlight")["LAMPS"]["hand"]
	_beam.visible = true
	var last := 0.0
	for pitch: float in [-60.0, -30.0, -22.0, -16.0, -12.0, -8.0, -4.0, 0.0]:
		await _look(0.0, pitch)
		print("TORCH GROUND pitch %5.1f: the pool %.3f, the beam %.3f" % [pitch, _pool.light_energy, _beam.light_energy])
		_check(_pool.light_energy >= last, "it does not grow towards the level gaze at %.0f" % pitch)
		_check(pitch > -22.0 or _pool.light_energy < 0.0001, "searching at your feet changed at %.0f" % pitch)
		_check(is_equal_approx(_beam.light_energy, float(lamp["intensity"]) * 2.5) and is_equal_approx(_beam.spot_angle, float(lamp["angleDeg"])), "the beam changed")
		if pitch == -8.0 or pitch == -12.0:   # the beam is not down there yet: without the pool the ground went dark on the way down
			_check(_pool.light_energy > 0.2 * float(_pool.get("cfg")["energy"]), "the pool is gone too early: %.3f at %.0f" % [_pool.light_energy, pitch])
		last = _pool.light_energy
	_check(last > 0.1 and last < _beam.light_energy * 0.5, "level: the pool is %.2f against the beam's %.2f" % [last, _beam.light_energy])
	_check(not _pool.shadow_enabled and _pool.light_cull_mask & (1 << 19) == 0 and _pool.light_color == Palette.TORCH_BULB, "a shadow, a lit hand or another colour")
	for yaw: float in [0.0, 90.0, 205.0]:
		await _look(yaw, 0.0)
		var from := _pool.global_position
		var d := -_pool.global_basis.z
		var ahead := -_player.global_basis.z
		var out := from - _beam.global_position
		var at := out + d * ((EYE + out.y) / -d.y)
		_check(absf(out.dot(ahead) - 4.0) < 0.1 and absf(out.dot(_player.global_basis.x)) < 0.1, "yaw %.0f: the light hangs at %s from the torch" % [yaw, out])
		_check(at.dot(ahead) > 2.5 and at.dot(ahead) < 6.0 and absf(at.dot(_player.global_basis.x)) < 1.0, "yaw %.0f: the pool lies at %s" % [yaw, at])
		_check(rad_to_deg(d.angle_to(Vector3.DOWN)) < 20.0 and _pool.spot_angle < 60.0, "the pool shines at walls, not down")
		_check(_pool.spot_attenuation < 0.0, "a wall right beside the light would get a bright spot")
		_check(_pool.global_position.y - _player.global_position.y - _pool.spot_range > -3.2, "it reaches a floor a storey below")
	await _look(0.0, 40.0)
	_check(_pool.light_energy < 0.0001, "looking up it burns")
	await _look(0.0, 0.0)
	_beam.visible = false
	_check(not _pool.is_visible_in_tree(), "it burns with the torch off")
	_beam.visible = true
	_check(_pool.is_visible_in_tree(), "it did not come back with the torch")

# A doorway 1.2 m wide, 1 m ahead: turned to a jamb there is no pool after a moment, and it goes slowly; straight through it stays.
func _doorway() -> void:
	var wall := StaticBody3D.new()
	for side: float in [-1.0, 1.0]:
		var c := CollisionShape3D.new()
		var box := BoxShape3D.new()
		box.size = Vector3(3.0, 3.0, 0.2)
		c.shape = box
		c.position = Vector3(side * 2.1, 1.5, 0.0)
		wall.add_child(c)
	current_scene.add_child(wall)
	wall.global_position = SPOTS["yard"] + Vector3(0.0, 0.0, -1.0)
	var full := float(_pool.get("cfg")["energy"])
	for yaw: float in [0.0, 50.0, 0.0, -50.0, 0.0]:
		await _look(yaw, 0.0)
		var before := _pool.light_energy
		var step := 0.0
		for i in 240:
			await process_frame
			step = maxf(step, absf(_pool.light_energy - before))
			before = _pool.light_energy
		print("TORCH GROUND doorway, turned %3.0f: the pool %.0f %%, in one frame at most %.1f %%" % [yaw, 100.0 * before / full, 100.0 * step / full])
		_check(before > full * 0.95 if yaw == 0.0 else before == 0.0, "doorway, turned %.0f: the pool is %.3f" % [yaw, before])
		_check(step < full * 0.05, "doorway, turned %.0f: the pool jumps" % yaw)
	_player.global_position = SPOTS["yard"] + Vector3(0.0, 0.0, 4.0)
	await _look(0.0, 0.0)
	_player.set_physics_process(true)
	Input.action_press("move_forward")
	var least := INF
	for i in 180:
		await process_frame
		least = minf(least, _pool.light_energy / full)
	Input.action_release("move_forward")
	_player.set_physics_process(false)
	print("TORCH GROUND through the door to %.1f m behind it: never under %.0f %%" % [wall.global_position.z - _player.global_position.z, least * 100.0])
	_check(_player.global_position.z < wall.global_position.z - 1.0 and least > 0.9, "the pool goes out in an open door")
	wall.free()
	_player.global_position = SPOTS["yard"]
	await _look(0.0, 0.0)
	await _frames(200)
	for m: ShaderMaterial in [Depot6Trees.material(), Depot6PondGrowth.material()]:
		_check(m.get_shader_parameter("pool").z > 0.95, "the plants or the pond's reeds do not know of the pool")
	_beam.visible = false
	await _frames(2)
	for m: ShaderMaterial in [Depot6Trees.material(), Depot6PondGrowth.material()]:
		_check(m.get_shader_parameter("pool").z == 0.0, "the plants or the pond's reeds stay lit with the torch off")
	_beam.visible = true
	await _frames(3)

func _cellar() -> void:
	var place := (load("res://scenes/places/cellar.tscn") as PackedScene).instantiate()
	root.add_child(place)
	current_scene = place
	_player = place.get_node("Player")
	_beam = _player.get("_flashlight")
	_beam.visible = true
	await _look(90.0, 0.0)
	await _frames(20)
	_check((_beam.get_node("TorchGround") as Light3D).light_energy == 0.0, "a pool in the cellar")

# Real steps past things that stand close: the two places where sample 2 blinked (audit), and a trunk put in the open (you bump into it and slide past).
func _walks() -> void:
	var trunk := StaticBody3D.new()
	var c := CollisionShape3D.new()
	c.shape = CylinderShape3D.new()
	(c.shape as CylinderShape3D).radius = 0.2
	(c.shape as CylinderShape3D).height = 4.0
	trunk.add_child(c)
	current_scene.add_child(trunk)
	trunk.global_position = SPOTS["yard"] + Vector3(0.2, 2.0, -6.0)
	_player.set_physics_process(true)
	var jump := 0.0
	for walk: Array in [["trunk", SPOTS["yard"], 0.0], ["spot 1", Vector3(-14.0, 0.05, 118.0), 45.0], ["spot 2", Vector3(6.35, 0.05, 133.65), -135.0]]:
		_player.global_position = walk[1]
		_player.velocity = Vector3.ZERO
		await _look(walk[2], 0.0)
		await _frames(60)
		Input.action_press("move_forward")
		var from := _player.global_position
		var full := float(_pool.get("cfg")["energy"])
		var above := _pool.light_energy > full * 0.5
		var turned := -1000
		var blinks := 0
		var least := INF
		var hung := _pool.global_position - _player.global_position
		for i in 240:
			await process_frame
			least = minf(least, _pool.light_energy / full)
			var hangs := _pool.global_position - _player.global_position
			jump = maxf(jump, hangs.distance_to(hung)) if _pool.light_energy > 0.0 else jump
			hung = hangs
			if (_pool.light_energy > full * 0.5) != above:
				above = not above
				blinks += int(i - turned < 90)   # across half strength and back within 1.5 s
				turned = i
		Input.action_release("move_forward")
		print("TORCH GROUND walk %s: %.1f m, %d blinks, never under %.0f %%, largest jump %.3f m" % [walk[0], from.distance_to(_player.global_position), blinks, least * 100.0, jump])
		_check(from.distance_to(_player.global_position) > 5.0, "%s: did not walk" % walk[0])
		_check(blinks == 0, "%s: the pool blinks %d times" % [walk[0], blinks])
		await _frames(30)
	_check(jump < 0.1, "the pool jumps %.2f m in one frame" % jump)
	trunk.free()
	_player.set_physics_process(false)

func _stealth() -> void:
	var st: Node = _player.get("stealth")
	_check(not (st.get("_lights") as Array).has(_pool), "stealth counts the pool as a lamp")
	var numbers: Dictionary = _pool.get("cfg")
	var energy: float = numbers["energy"]
	for spot: String in SPOTS:
		_player.global_position = SPOTS[spot]
		for torch: bool in [false, true]:
			_beam.visible = torch
			var seen: Array[String] = []
			for e: float in [0.0, energy]:
				numbers["energy"] = e
				await _look(0.0, 0.0)
				await _frames(60)
				_check(not torch or is_equal_approx(_pool.light_energy, e), "the pool is %.2f, not %.2f" % [_pool.light_energy, e])
				seen.append("visibility %.4f light %.4f ambient %.4f lamps %d" % [st.visibility, st.light, st.ambient, st.lamps_near])
			print("TORCH GROUND %s, torch %s: without %s | with %s" % [spot, "on" if torch else "off", seen[0], seen[1]])
			_check(seen[0] == seen[1], "%s: stealth sees the pool" % spot)
