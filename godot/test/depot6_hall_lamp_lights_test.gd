# Headless test of the real lights in the depot 6 wagon hall (#637, scripts/depot6/depot6_hall_lamps.gd).
#   godot --headless --path godot -s res://test/depot6_hall_lamp_lights_test.gd
# Every working lamp of a hall named in interiors.json mercury.lit has exactly one SpotLight3D right under it, a dead lamp has none, the
# other halls have none at all; at most 4 cast shadows, each with a hard edge, and a shadow never fades before its light; the lights go
# out with the hall; the stuttering lamp takes its light along; it is lighter for the stealth bar in a pool than between two.
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const Pal := preload("res://scripts/palette.gd")
const MAX_SHADOWS := 4
const POOL := Vector3(-36.6, 0.0, 47.2)  # on the floor by the east lamp
const DARK := Vector3(-52.0, 0.0, 49.0)  # track 4, between the east and the middle lamp

var _fails: Array[String] = []

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _run() -> void:
	root.get_node("Places").set("autostart", false)
	var b: Node3D = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(b)
	await physics_frame
	var lit: Dictionary = GameData.load_data("depot6/interiors")["mercury"]["lit"]
	var lights: Array = b.find_children("*", "SpotLight3D", true, false).filter(func(l): return l.has_meta("hall_lamp"))
	var working := 0
	var dead := 0
	for id in b.halls["lamps"]:
		var hall_on := 0
		for rec in b.halls["lamps"][id]:
			var near := lights.filter(func(l): return Vector2(l.global_position.x - rec["x"], l.global_position.z - rec["z"]).length() < 0.4)
			hall_on += 0 if rec["dead"] else 1
			dead += 1 if rec["dead"] else 0
			_check(near.size() == (0 if rec["dead"] else 1), "%s: %s lamp at (%.1f, %.1f) has %d lights" % [id, "dead" if rec["dead"] else "working", rec["x"], rec["z"], near.size()])
		working += hall_on
		var want: int = (lit[id]["pendants"] as Array).size() + (lit[id]["wall"] as Array).size() + (lit[id]["wallBig"] as Array).size() if lit.has(id) else 0
		_check(hall_on == want, "%s: %d lamps work, the data names %d" % [id, hall_on, want])
	_check(lights.size() == working and working >= 3, "%d lights for %d working lamps" % [lights.size(), working])
	var shadowed := 0
	for l: SpotLight3D in lights:
		shadowed += 1 if l.shadow_enabled else 0
		_check(l.light_color.is_equal_approx(Pal.MERCURY_LAMP), "a hall lamp is not mercury coloured")
		_check(l.distance_fade_enabled and l.distance_fade_shadow >= l.distance_fade_begin, "the shadow of a hall lamp fades before its light")
		_check(l.shadow_blur == 0.0, "a hall lamp has a soft shadow")
	_check(shadowed >= 1 and shadowed <= MAX_SHADOWS, "%d hall lamps cast shadows (want 1 to %d)" % [shadowed, MAX_SHADOWS])
	print("%d lamps work (%d with shadows), %d dead" % [working, shadowed, dead])
	# the stuttering lamp
	var flick: Array = b.find_children("*", "MeshInstance3D", true, false).filter(func(n): return n is Depot6LampFlicker and n.light() != null and n.light().has_meta("hall_lamp"))
	_check(flick.size() == 1, "%d stuttering hall lamps with a light (want 1)" % flick.size())
	for f: Depot6LampFlicker in flick:
		f.force_out(60.0)
		_check(not f.light().visible, "the stuttering lamp is out, its light is not")
	# the lights go out with the hall
	b.cells.update(200.0, 200.0)
	_check(lights.all(func(l): return not l.is_visible_in_tree()), "hall lamps are on while the hall is not drawn")
	# what the stealth bar reads
	var player := b.get_node("Player") as CharacterBody3D
	player.set_physics_process(false)
	var sense: Node = player.find_children("*", "", true, false).filter(func(n): return n.get("lamps_near") != null and n.get("ambient") != null)[0]
	var read := {}
	for at: Vector3 in [POOL, DARK]:
		player.global_position = at
		b.cells.update(at.x, at.z)
		for i in 40:
			await physics_frame
		read[at] = sense.get("ambient")
	print("light on the player: %.2f in the pool, %.2f between two lamps" % [read[POOL], read[DARK]])
	_check(read[POOL] > read[DARK] + 0.2, "no difference for the stealth bar: %.2f in the pool, %.2f in the dark" % [read[POOL], read[DARK]])
	print("DEPOT6_HALL_LAMP_LIGHTS OK" if _fails.is_empty() else "DEPOT6_HALL_LAMP_LIGHTS FAIL: " + "; ".join(_fails.slice(0, 8)))
	quit(0 if _fails.is_empty() else 1)
