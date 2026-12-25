# Headless test of the cart's rattle (#851): the noise it makes (standing, empty / half / full, smooth floor and road slabs,
# slow), the clank of a wall and of a rail, the noise bar, at what distance a real guard brain stops to listen, the guard who
# sees an abandoned loaded cart, a torn cable going onto the cart, and the ground under the cart in depot 6.
#   godot --headless --path godot -s res://test/cart_rattle_test.gd --fixed-fps 60
# Prints "CART RATTLE OK" (exit 0) or "CART RATTLE FAIL: <reason>" (exit 1).
extends SceneTree

const PlayerScene := preload("res://scenes/player.tscn")
const Cart := preload("res://scripts/scrap_cart.gd")
const Cable := preload("res://scripts/cable_run.gd")
const Pickup := preload("res://scripts/pickup_item.gd")
const Sense := preload("res://scripts/npc/guard_sense.gd")
const Steps := preload("res://scripts/stealth_sense.gd")
const GameData := preload("res://scripts/game_data.gd")

const HEAVY := "scrap_rod"

var _world: Node3D
var _player: CharacterBody3D
var _cart: CharacterBody3D
var _gs: Node

class FakePlayer extends Node3D:
	var stealth_visibility := 0.0
	var stealth_noise := 0.0
	var stealth_light := 0.0
	var stealth_move := "walk"

func _initialize() -> void:
	load("res://scripts/depot6/depot6_guards.gd").set("roll_places", false)  # walks laid out with the guards on their own beats (#1117)
	DirAccess.remove_absolute("user://save.json")
	Input.use_accumulated_input = false
	_run.call_deferred()

func _fail(why: String) -> void:
	print("CART RATTLE FAIL: ", why)
	quit(1)

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame
	await process_frame

func _key(code: Key, pressed: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = code
	ev.keycode = code
	ev.pressed = pressed
	Input.parse_input_event(ev)

func _box(at: Vector3, size: Vector3, surface := "") -> StaticBody3D:
	var b := StaticBody3D.new()
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	b.add_child(c)
	b.position = at
	if surface != "":
		b.set_meta("surface", surface)
	_world.add_child(b)
	return b

func _clear_world() -> void:
	for k in [KEY_W, KEY_E, KEY_CTRL, KEY_C]:
		_key(k, false)
	if is_instance_valid(_world):
		root.remove_child(_world)
		_world.free()
	_world = Node3D.new()
	root.add_child(_world)
	current_scene = _world

# A player at z = 2 and the cart at the origin, both facing -z. `strip` = a flush steel strip across the way at z = -3.
func _make(surface := "", load_kg := 0.0, strip := false) -> void:
	_gs.reset_state()
	_clear_world()
	if strip:
		_box(Vector3(0, -0.5, 47.0), Vector3(20, 1, 100), surface)
		_box(Vector3(0, -0.5, -3.25), Vector3(20, 1, 0.5), "metal")
		_box(Vector3(0, -0.5, -53.5), Vector3(20, 1, 100), surface)
	else:
		_box(Vector3(0, -0.5, 0), Vector3(200, 1, 200), surface)
	_player = PlayerScene.instantiate() as CharacterBody3D
	_player.position = Vector3(0, 0.02, 2.0)
	_world.add_child(_player)
	_cart = Cart.placed("yard")
	_world.add_child(_cart)
	_load(load_kg)
	await _ticks(20)

func _load(kg: float) -> void:
	var each: float = _cart.weight_of(HEAVY)
	while _cart.load_kg() + each <= kg + 0.01:
		_cart.load_ids.append(HEAVY)
	while _cart.load_kg() + _cart.weight_of("medal") <= kg + 0.01:
		_cart.load_ids.append("medal")

func _run() -> void:
	_gs = root.get_node("GameState")
	root.get_node("Places").autostart = false
	if not await _noise_cases():
		return
	if not await _slow_cases():
		return
	if not await _cable_cases():
		return
	if not await _guard_cases():
		return
	if not await _depot_case():
		return
	DirAccess.remove_absolute("user://save.json")
	print("CART RATTLE OK")
	quit(0)

func _noise_cases() -> bool:
	var cap := 60.0
	var levels := {}
	for surface: String in ["concrete", "slabs"]:
		for load_case: Array in [["empty", 0.0], ["half", cap * 0.5], ["full", cap]]:
			await _make(surface, float(load_case[1]))
			_cart.grab(_player)
			await _ticks(30)
			if _cart.rattle != 0.0 or _player.stealth_noise > 0.001:
				_fail("standing with the cart: rattle %.2f, noise %.2f" % [_cart.rattle, _player.stealth_noise])
				return false
			_key(KEY_W, true)
			await _ticks(150)
			var rattle: float = _cart.rattle
			var noise: float = _player.stealth_noise
			var bar := _player.get_node("NoiseBar")
			# Behind the cart you walk below your full 4 m/s, so your own steps are softer than a walk (#931).
			var steps: float = Steps.noise("stand", "walk", "concrete", {"pace": _cart.push_speed() / 4.0})
			if _cart.ground != surface or _cart.clanks != 0 or absf(noise - maxf(rattle, steps)) > 0.02 or int(bar.level) != mini(100, roundi(noise * 100.0)):
				_fail("%s %s: ground %s, clanks %d, rattle %.2f, noise %.2f, bar %d" % [surface, load_case[0], _cart.ground, _cart.clanks, rattle, noise, bar.level])
				return false
			levels[surface + " " + String(load_case[0])] = rattle
			print("OK: %s, %s (%.0f kg): standing 0; pushing: cart %.2f, you are heard as %.2f, bar %d" % [surface, load_case[0], _cart.load_kg(), rattle, noise, bar.level])
			_key(KEY_W, false)
			await _ticks(60)
			if _player.stealth_noise > 0.001 or int(bar.level) != 1:
				_fail("stopped: noise %.2f, bar %d" % [_player.stealth_noise, bar.level])
				return false
	for s: String in ["concrete", "slabs"]:
		if not (levels[s + " empty"] < levels[s + " half"] and levels[s + " half"] < levels[s + " full"]):
			_fail("not rising with load on " + s)
			return false
	for l: String in ["empty", "half", "full"]:
		if levels["slabs " + l] <= levels["concrete " + l]:
			_fail("slabs not louder, " + l)
			return false
	if absf(levels["concrete empty"] - 0.5) > 0.1 or levels["concrete full"] <= 1.0:
		_fail("empty should be about a walk (0.5), full above a sprint (1.0): %s" % levels)
		return false
	var half_speed: float = _cart.noise_level("concrete", 0.5)
	var full_speed: float = _cart.noise_level("concrete", 1.0)
	if half_speed >= full_speed * 0.8:
		_fail("slow is not quieter: %.2f at half speed, %.2f" % [half_speed, full_speed])
		return false
	print("OK: full cart at half speed %.2f instead of %.2f" % [half_speed, full_speed])

	# A wall: one clank, then quiet while I keep pushing into it.
	for kg: float in [0.0, cap]:
		await _make("", kg)
		_box(Vector3(0, 1.2, -5.0), Vector3(6, 2.4, 0.2))
		await _ticks(2)
		_cart.grab(_player)
		_key(KEY_W, true)
		var peak := 0.0
		var peak_after := 0
		for i in 360:
			await physics_frame
			if _cart.clanks > 0:
				peak = maxf(peak, _player.stealth_noise)
				peak_after += 1
		await _ticks(5)
		if _cart.clanks != 1 or _cart.sound.clank_count != 1 or absf(peak - _cart.clank_level()) > 0.01 or _player.stealth_noise > 0.001:
			_fail("wall, %.0f kg: %d clanks, peak %.2f, now %.2f" % [kg, _cart.clanks, peak, _player.stealth_noise])
			return false
		if _cart.sound.squeaks < 1 or _cart.sound.knocks < 5:
			_fail("sound: %d squeaks, %d knocks" % [_cart.sound.squeaks, _cart.sound.knocks])
			return false
		print("OK: wall, %.0f kg: one clank at %.2f, then silence while still pushing; %d squeaks, %d knocks on the way" % [kg, peak, _cart.sound.squeaks, _cart.sound.knocks])

	# A rail across the way: one clank when the wheels get onto it.
	await _make("", cap, true)
	_cart.grab(_player)
	_key(KEY_W, true)
	await _ticks(300)
	_key(KEY_W, false)
	if _cart.clanks != 1 or _cart.ground != "concrete" or _cart.global_position.z > -4.0:
		_fail("rail: %d clanks, ground %s, cart z %.2f" % [_cart.clanks, _cart.ground, _cart.global_position.z])
		return false
	print("OK: crossing a flush rail clanks once")
	for s: AudioStreamWAV in [_cart.sound.stream("squeak"), _cart.sound.stream("knock"), _cart.sound.stream("clank")]:
		if s.data.size() < 4000:
			_fail("a cart sound was not made")
			return false
	return true

func _measure_speed() -> float:
	await physics_frame
	var at := _cart.global_position
	for i in 30:
		await physics_frame
	return _cart.global_position.distance_to(at) * 2.0

# The crouch key held while pushing (#925).
func _slow_cases() -> bool:
	var brain_cfg: Dictionary = GameData.load_data("guard_brain")["BRAIN"]
	var reach := float(brain_cfg["hearRunning"]) / float(brain_cfg["suspectHear"])
	print("| concrete | normal | slow | heard at, normal | slow | you (with steps), normal | slow |")
	for kg: float in [0.0, 30.0, 60.0]:
		var got := {}
		for code: Key in [KEY_NONE, KEY_CTRL, KEY_C]:
			await _make("", kg)
			_cart.grab(_player)
			if code != KEY_NONE:
				_key(code, true)
			_key(KEY_W, true)
			await _ticks(60)   # up to speed in well under a second
			var speed := await _measure_speed()
			var crouched: bool = _player.get("_crouched")
			got[code] = [speed, _cart.rattle, _player.stealth_noise]
			if crouched or _cart.pusher == null:
				_fail("slow key %d: crouched %s" % [code, crouched])
				return false
			if code != KEY_NONE:
				_key(code, false)
				await physics_frame
				await physics_frame
				if _cart.slow or absf(_cart.top_speed() - _cart.push_speed()) > 0.001:
					_fail("released, still slow")
					return false
				await _ticks(30)
				var back := await _measure_speed()
				if absf(back - float(got[KEY_NONE][0])) > 0.02 or absf(_cart.rattle - float(got[KEY_NONE][1])) > 0.01:
					_fail("released: %.2f m/s, rattle %.2f" % [back, _cart.rattle])
					return false
			_key(KEY_W, false)   # no settling: the next case builds a new world
		var n: Array = got[KEY_NONE]
		for code: Key in [KEY_CTRL, KEY_C]:
			var s: Array = got[code]
			if absf(float(s[0]) - float(n[0]) * 0.5) > 0.02 or absf(float(s[1]) - float(n[1]) * 0.7) > 0.01:
				_fail("slow %.0f kg: %s, normal %s" % [kg, s, n])
				return false
		var c: Array = got[KEY_CTRL]
		if kg == 0.0 and (absf(float(c[2]) - float(c[1])) > 0.01 or float(c[2]) > float(n[2]) * 0.75):
			_fail("empty cart pushed slowly: you are heard as %.2f (cart %.2f, normal push %.2f)" % [c[2], c[1], n[2]])
			return false
		print("| %.0f kg: %.2f -> %.2f m/s | %.3f | %.3f | %.1f m | %.1f m | %.2f | %.2f |" % [kg, n[0], c[0], n[1], c[1], n[1] * reach, c[1] * reach, n[2], c[2]])
	return true

# The note on screen after a thing went somewhere; "" = none.
func _caption() -> String:
	var places := root.get_node("Places")
	var said := String(places.last_note)
	places.last_note = ""
	return said

func _cable(spot: String) -> Node:
	var c := Cable.new()
	c.item_id = "lead_sheathed_cable"
	c.spot_id = spot
	c.place_id = "yard"
	c.position = Vector3(1.0, 0.0, 1.0)
	_world.add_child(c)
	return c

func _cable_cases() -> bool:
	await _make()
	var kg: float = _cart.weight_of("lead_sheathed_cable")
	while _gs.bag_weight() + _cart.weight_of(HEAVY) <= _gs.bag_capacity():
		_gs.bag_add(HEAVY)
	while _gs.bag_fits("lead_sheathed_cable"):
		_gs.bag_add("medal")
	var bag: Array = (_gs.state["bag"] as Array).duplicate()
	var cable := _cable("t1")
	var want := "Na wózek: " + String(GameData.load_data("items")["ITEMS"]["lead_sheathed_cable"]["name"])
	_caption()
	if not cable.net_take() or _cart.load_ids != ["lead_sheathed_cable"] or _gs.state["bag"] != bag or not _gs.is_picked("yard", "t1"):
		_fail("cable with a full bag: cart %s, picked %s" % [_cart.load_ids, _gs.is_picked("yard", "t1")])
		return false
	if _caption() != want:
		_fail("cable onto the cart: no caption")
		return false
	var piece := Pickup.new()
	piece.item_id = HEAVY
	piece.spot_id = "p1"
	piece.place_id = "yard"
	_world.add_child(piece)
	if _gs.bag_fits(HEAVY) or not piece.net_take() or _caption() != "Na wózek: " + String(GameData.load_data("items")["ITEMS"][HEAVY]["name"]):
		_fail("pickup onto the cart: no caption")
		return false
	_cart.load_ids.pop_back()
	(_gs.state["bag"] as Array).pop_back()
	piece = Pickup.new()
	piece.item_id = "medal"
	piece.spot_id = "p2"
	piece.place_id = "yard"
	_world.add_child(piece)
	if not _gs.bag_fits("medal") or not piece.net_take() or _caption() != "":
		_fail("into the bag, yet a caption (or not taken)")
		return false
	_gs.state["bag"] = bag.duplicate()
	print("OK: overflow of a cable and of a pickup says \"Na wózek: ...\"; into the bag says nothing")
	print("OK: torn cable, bag full, cart at hand: cart 0 -> %.0f kg, bag unchanged, spot taken" % _cart.load_kg())
	_cart.position = Vector3(20, 0, 0)
	cable = _cable("t2")
	if cable.net_take() or _cart.load_ids.size() != 1 or _gs.state["bag"] != bag or _gs.is_picked("yard", "t2") or cable.is_queued_for_deletion():
		_fail("cart out of reach: cart %s" % [_cart.load_ids])
		return false
	_cart.position = Vector3.ZERO
	_load(60.0 - kg * 0.5)
	if cable.net_take() or _gs.is_picked("yard", "t2"):
		_fail("no room on the cart either, still taken")
		return false
	print("OK: cart out of reach, or no room on it: the cable stays on the wall")
	return true

# ---- the guard ------------------------------------------------------------------------------------------------

var _guard: GuardPatrol
var _brain: GuardBrain
var _wall: StaticBody3D

func _new_guard() -> void:
	if _guard != null:
		_guard.queue_free()
		await physics_frame
	var cfg := GameData.load_data("depot6/guards")
	var def := {"id": "T", "variant": "suchar", "speed": 1.6, "runSpeed": 3.05, "start": 0,
		"route": [{"x": 0, "z": 0, "pause_s": 1000.0, "look_yaw": 0}]}
	_guard = GuardPatrol.create(def, cfg["tuning"], true)
	_world.add_child(_guard)
	_guard.drive_enabled = false
	_brain = GuardBrain.attach(_guard)
	_brain.set_physics_process(false)
	_brain.cfg["arrivalGrace"] = 0.0
	_brain.cfg["coneSway"] = 0.0
	await _ticks(3)
	_steps([], 0.5)

# True as soon as he leaves his beat (suspicious or check) within `secs`.
func _steps(players: Array, secs: float) -> bool:
	for i in int(secs * 60.0):
		_guard.step(1.0 / 60.0)
		_guard.model.advance(1.0 / 60.0)
		_brain.tick(1.0 / 60.0, players)
		if _brain.state != "patrol":
			return true
	return false

func _guard_cases() -> bool:
	_clear_world()
	_box(Vector3(0, -0.5, 0), Vector3(100, 1, 100))
	_wall = _box(Vector3(100, 2, 0), Vector3(6, 4, 0.4))
	var nm := NavigationMesh.new()
	nm.vertices = PackedVector3Array([Vector3(-45, 0, -45), Vector3(45, 0, -45), Vector3(45, 0, 45), Vector3(-45, 0, 45)])
	nm.add_polygon(PackedInt32Array([0, 1, 2, 3]))
	var region := NavigationRegion3D.new()
	region.navigation_mesh = nm
	_world.add_child(region)
	_cart = Cart.placed("yard")
	_cart.position = Vector3(30, 0, 0)
	_world.add_child(_cart)
	await _ticks(10)

	# Hearing: the real brain, you behind his back in the dark, as loud as the cases above.
	var brain_cfg: Dictionary = GameData.load_data("guard_brain")["BRAIN"]
	var run := float(brain_cfg["hearRunning"])
	var rows: Array = [["walking", 0.5], ["running", 1.0]]
	for kg: float in [0.0, 30.0, 60.0]:
		_cart.load_ids.clear()
		_load(kg)
		rows.append(["cart %d kg, floor" % int(kg), _cart.noise_level("concrete", 1.0)])
		rows.append(["cart %d kg, slabs" % int(kg), _cart.noise_level("slabs", 1.0)])
		rows.append(["cart %d kg, floor, gently" % int(kg), _cart.noise_level("concrete", 1.0, true)])
	_cart.load_ids.clear()
	for row: Array in rows:
		var level := float(row[1])
		var far := level * run / float(brain_cfg["suspectHear"])
		for case: Array in [[far - 0.5, true], [far + 0.5, false]]:
			await _new_guard()
			var p := FakePlayer.new()
			p.add_to_group("player")
			_world.add_child(p)
			p.global_position = Vector3(0, 0, float(case[0]))
			p.stealth_noise = level
			var turned := _steps([p], 1.0)
			p.remove_from_group("player")
			p.queue_free()
			if turned != case[1]:
				_fail("%s at %.1f m: suspicious = %s" % [row[0], case[0], turned])
				return false
		print("OK: %s (%.2f): he stops to listen at %.0f m, is sure of it at %.0f m" % [row[0], level, far, level * run])

	# Seeing the cart: loaded and left standing, 7 m ahead of him.
	for case: Array in [["empty 7 m", 0.0, Vector3(0, 0, -7), false, false], ["loaded behind him", 60.0, Vector3(0, 0, 7), false, false],
			["loaded 9.5 m", 60.0, Vector3(0, 0, -9.5), false, false], ["loaded 7 m behind a wall", 60.0, Vector3(0, 0, -7), true, false],
			["loaded 7 m ahead", 60.0, Vector3(0, 0, -7), false, true]]:
		_cart.load_ids.clear()
		_load(float(case[1]))
		_cart.position = case[2]
		_wall.position = Vector3(0, 2, -4) if case[3] else Vector3(100, 2, 0)
		await _new_guard()
		await _ticks(3)
		var went := _steps([], 2.0)
		if went != case[4] or (went and _brain.state != "check"):
			_fail("cart %s: state %s" % [case[0], _brain.state])
			return false
		print("OK: cart %s: %s" % [case[0], "he goes to look" if went else "nothing"])
	_guard.drive_enabled = true
	var nearest := INF
	var came_back := false
	for i in 60 * 40:
		await physics_frame
		_brain.tick(1.0 / 60.0, [])
		nearest = minf(nearest, _guard.global_position.distance_to(_cart.global_position))
		if _brain.state == "patrol":
			came_back = true
			break
	if nearest > 2.5 or not came_back:
		_fail("he got within %.1f m of the cart, back on the beat: %s (%s)" % [nearest, came_back, _brain.state])
		return false
	if _steps([], 3.0):
		_fail("he went for the same cart again: %s" % _brain.state)
		return false
	print("OK: he walked to %.1f m of the cart, went back, and does not go for it again where it stands" % nearest)
	return true

# ---- depot 6 --------------------------------------------------------------------------------------------------

func _depot_case() -> bool:
	_gs.reset_state()
	_gs.state["cart_repaired"] = true  # the wreck at home is paid for (#852)
	_clear_world()
	_world.free()
	_world = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(_world)
	current_scene = _world
	await _ticks(30)
	_cart = _world.get_node("ScrapCart")
	var rail: Vector2 = Vector2.ZERO
	for t in GameData.load_data("depot6/tracks")["TRACKS"]:
		if t.get("id") != "goods":  # the first track starts beyond the map's floor
			continue
		var pts := Depot6Tracks.vec_pts(t["pts"])
		var a := pts[0]
		var b := pts[1]
		var side := (b - a).normalized().orthogonal() * float(GameData.load_data("depot6/shells")["tracks"]["gauge"]) * 0.5
		rail = a.lerp(b, 0.5) + side
		break
	var seen := {}
	for p: Array in [["by the bike", Vector2(33.2, 38.2)], ["road by the fence", Vector2(31.5, 55.0)], ["slab yard", Vector2(70.0, 40.0)], ["on a rail", rail]]:
		_cart.position = Vector3((p[1] as Vector2).x, 0.0, (p[1] as Vector2).y)
		await _ticks(2)
		seen[p[0]] = _cart.ground_kind()
	_cart.position = Vector3(31.5, 0.0, 55.0)  # open ground: the whole look, ray and map
	await _ticks(2)
	var t0 := Time.get_ticks_usec()
	for i in 200:
		_cart.ground_kind()
	var us := float(Time.get_ticks_usec() - t0) / 200.0
	print("OK: depot 6 ground: %s; one look costs %.0f us (at most one per 0.1 m rolled)" % [seen, us])
	if seen["slab yard"] != "slabs" or seen["on a rail"] != "metal":
		_fail("depot ground %s" % seen)
		return false
	return true
