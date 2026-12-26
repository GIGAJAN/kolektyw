# Headless test of the lamps that light up when depot 6 wakes (#1131, scripts/depot6/depot6_lamp_flicker.gd, lamps.json "wake").
#   godot --headless --path godot -s res://test/depot6_waking_lamps_test.gd
# Three wall lamps are dead at the start (steel glass, no light, nothing for the stealth bar); level 1 wakes none, 2 wakes one, 3 all;
# a woken lamp blinks weakly in pink, warms up and stays lit when the level falls; instant lights at once; a new depot starts dead.
extends SceneTree

const Pal := preload("res://scripts/palette.gd")
const GameData := preload("res://scripts/game_data.gd")

var _fails: Array[String] = []

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _depot() -> Node3D:
	var b: Node3D = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(b)
	await physics_frame
	return b

func _lamps() -> Array:
	return get_nodes_in_group("waking_lamps")

func _wake(level: int, instant := false) -> void:
	for l in _lamps():
		l.wake(level, instant)

func _awake() -> int:
	return _lamps().filter(func(l): return not l.is_asleep()).size()

func _is_dark(l: Depot6LampFlicker) -> bool:
	return not l.light().visible and l.light().light_energy == 0.0 and l.material_override == Depot6Merge.material("STEEL_DARK")

func _is_lit(l: Depot6LampFlicker) -> bool:
	return l.light().is_visible_in_tree() and l.light().light_color.is_equal_approx(Pal.SODIUM_LAMP) and is_equal_approx(l.light().light_energy, float(GameData.load_data("depot6/lamps")["light"]["energy"]))

# How brightly the player standing at the foot of a lamp is lit, and by how many lamps (player_stealth.gd).
func _seen_at(b: Node3D, l: Depot6LampFlicker) -> Vector2:
	var player := b.get_node("Player") as CharacterBody3D
	player.set_physics_process(false)
	player.global_position = Vector3(l.global_position.x, 0.1, l.global_position.z)
	await physics_frame
	var st: Node = player.get("stealth")
	st.call("_measure", player.call("stealth_state"))
	st.call("_update", player.call("stealth_state"))
	return Vector2(st.get("ambient"), st.get("lamps_near"))

func _run() -> void:
	root.get_node("Places").set("autostart", false)
	var b := await _depot()
	var warm_for := float(GameData.load_data("depot6/lamps")["waking"]["warmupFor"])
	_check(_lamps().size() == 3, "%d waking lamps (want 3)" % _lamps().size())
	_check(_lamps().all(_is_dark), "a waking lamp is not dark at the start")
	var recs: Array = b.info["cobra"].filter(func(r): return r["wake"] > 0)
	_check(recs.size() == 3 and recs.all(func(r): return r["dead"]), "waking lamps are not listed as dead")
	_wake(1)
	_check(_awake() == 0, "level 1 woke %d lamps" % _awake())

	var first: Depot6LampFlicker = null
	for l: Depot6LampFlicker in _lamps():
		if l.get("_wakes_at") == 2:
			first = l
	if first == null:
		_done("no lamp for level 2")
		return
	var dark: Vector2 = await _seen_at(b, first)
	_wake(2)
	_check(_awake() == 1 and not first.is_asleep(), "level 2 woke %d lamps (want 1)" % _awake())
	# The show, in small steps: weak blinks, then a warm-up that only ever grows.
	var full := float(GameData.load_data("depot6/lamps")["light"]["energy"])
	first.set_process(false)
	var blinks := 0
	var was := false
	var t := 0.0
	var peak := 0.0
	while first.get("_state") == "strike" and t < 10.0:
		first._process(0.02)
		t += 0.02
		var on := first.light().visible
		blinks += 1 if on and not was else 0
		was = on
		peak = maxf(peak, first.light().light_energy)
		if on:
			_check(first.color().is_equal_approx((Pal.BRICK as Color).darkened(0.35)), "a blink is not dull pink: %s" % first.color())
	_check(blinks >= 2 and t < 3.0, "strike: %d blinks in %.1f s" % [blinks, t])
	_check(peak < 0.2 * full, "a blink is as bright as %.2f" % peak)
	first._process(warm_for / 2.0)
	var mid := first.light().light_energy
	_check(first.get("_state") == "warm" and mid > peak and mid < full * 0.6, "half-way through the warm-up: energy %.2f" % mid)
	first._process(warm_for / 2.0 + 0.1)
	_check(_is_lit(first), "not fully lit after the warm-up")
	var lit: Vector2 = await _seen_at(b, first)
	_check(lit.y == dark.y + 1.0 and lit.x > dark.x + 0.1, "stealth: light %.2f from %d lamps asleep, %.2f from %d lit" % [dark.x, int(dark.y), lit.x, int(lit.y)])

	_wake(3)
	_check(_awake() == 3, "level 3: %d awake (want 3)" % _awake())
	_wake(3)
	_wake(2)
	_wake(1, true)
	_check(_awake() == 3 and _is_lit(first), "a falling level or a second call changed a lit lamp")
	for l: Depot6LampFlicker in _lamps():
		l.set_process(false)
		for i in 1200:
			if l.get("_state") == "steady":
				break
			l._process(0.01)
		_check(_is_lit(l), "lamp at %s did not end up lit" % l.global_position)
	print("waking lamps: %d blinks in %.2f s, energy %.2f -> %.2f -> %.2f; light on the player %.2f asleep, %.2f lit" % [blinks, t, peak, mid, full, dark.x, lit.x])
	b.free()

	b = await _depot()  # the next raid
	_check(_lamps().size() == 3 and _lamps().all(_is_dark), "a new raid does not start with the lamps dead")
	_wake(3, true)
	_check(_lamps().all(_is_lit), "instant did not light all three at once")
	_done("")

func _done(why: String) -> void:
	if why != "":
		_fails.append(why)
	for f in _fails:
		push_error("WAKING LAMPS: " + f)
	print("DEPOT6_WAKING_LAMPS OK" if _fails.is_empty() else "DEPOT6_WAKING_LAMPS FAILED (%d)" % _fails.size())
	quit(0 if _fails.is_empty() else 1)
