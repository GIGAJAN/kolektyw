# The pool the torch throws on the ground ahead (#1216, scripts/torch_ground.gd, data/night.json "ground"): there with the gaze level, on
# the ground 2.5 to 6 m ahead; gone at -30 degrees, looking up and with the torch off; the beam itself untouched; turned with the
# player; dimmed by a wall close ahead, smoothly, but not by open ground or a thin post; and what gives you away is the same number with it and without it.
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
		await _near()
		await _stealth()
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
	_check(last > 0.5 and last < _beam.light_energy * 1.2, "level: the pool is %.2f against the beam's %.2f" % [last, _beam.light_energy])
	_check(not _pool.shadow_enabled and _pool.light_cull_mask & (1 << 19) == 0 and _pool.light_color == Palette.TORCH_BULB, "a shadow, a lit hand or another colour")
	for yaw: float in [0.0, 90.0, 205.0]:
		await _look(yaw, 0.0)
		var from := _pool.global_position
		var d := -_pool.global_basis.z
		var ahead := -_player.global_basis.z
		var at := d * (EYE / -d.y)
		_check(from.distance_to(_beam.global_position) < 0.05, "the pool does not start at the torch")
		_check(at.dot(ahead) > 2.5 and at.dot(ahead) < 6.0 and absf(at.dot(_player.global_basis.x)) < 1.0, "yaw %.0f: the pool lies at %s" % [yaw, at])
		_check(rad_to_deg(d.angle_to(ahead)) > _pool.spot_angle, "the pool reaches up to the horizon")
	await _look(0.0, 40.0)
	_check(_pool.light_energy < 0.0001, "looking up it burns")
	await _look(0.0, 0.0)
	_beam.visible = false
	_check(not _pool.is_visible_in_tree(), "it burns with the torch off")
	_beam.visible = true
	_check(_pool.is_visible_in_tree(), "it did not come back with the torch")

func _put(size: Vector3, ahead: float) -> StaticBody3D:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	c.shape = BoxShape3D.new()
	(c.shape as BoxShape3D).size = size
	b.add_child(c)
	current_scene.add_child(b)
	b.global_position = _player.global_position + Vector3(0.0, size.y * 0.5, -ahead - size.z * 0.5)
	return b

func _near() -> void:
	await _look(0.0, 0.0)
	await _frames(60)
	_check(_pool.get("room") > 0.99, "open ground dims the pool: %.2f" % _pool.get("room"))
	# what is put there, how far, how much of the pool may be left
	for what: Array in [["wall", Vector3(4.0, 3.0, 0.2), 1.0, 0.0, 0.05], ["wall", Vector3(4.0, 3.0, 0.2), 2.0, 0.0, 0.1], ["low wall", Vector3(4.0, 1.1, 0.2), 1.5, 0.0, 0.1],
			["wall", Vector3(4.0, 3.0, 0.2), 6.0, 0.99, 1.0], ["thin post", Vector3(0.12, 3.0, 0.12), 1.5, 0.99, 1.0]]:
		var body := _put(what[1], what[2])
		var last: float = _pool.get("room")
		var jump := 0.0
		for i in 90:
			await physics_frame
			jump = maxf(jump, absf(float(_pool.get("room")) - last))
			last = _pool.get("room")
		print("TORCH GROUND %s %.1f m ahead leaves %.3f of the pool, at most %.3f in one tick" % [what[0], what[2], last, jump])
		_check(last >= what[3] and last <= what[4], "%s at %.1f m leaves %.3f" % [what[0], what[2], last])
		_check(jump < 0.15, "the pool pops: %.2f in one tick" % jump)
		body.free()
		await _frames(90)

func _stealth() -> void:
	_pool.set_physics_process(false)   # the most light it can give, whatever stands at the spot
	_pool.set("room", 1.0)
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
