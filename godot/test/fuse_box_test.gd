# Headless test of the first electrical box of depot 6 (#846, fuse_box.gd): it hangs on its wall with a collider; holding E in
# front of it opens it and Esc closes it; a pulled part goes into the bag and leaves its spot; a part too heavy for the bag
# stays with a line saying why; reopening and save/load keep the spot empty; in a room a guest's box loses what the host took;
# the tree is never paused; opening and pulling are as loud as boxes.json says, a guard in earshot reacts, one beyond does not.
# Stage 2 (#847), by real mouse events: a click on a live part shocks (seeded luck: arm HP, crack, spark for its frames, part
# stays), a full hold takes it safely (longer with bad arms), moving off or letting go does nothing, the main switch makes it
# all safe with a clunk, the crack and the clunk carry to a guard as far as their noise says, and a room shares the switch.
#   godot --headless --fixed-fps 60 --path godot -s res://test/fuse_box_test.gd
# Stage 3 (#848): b1 worked with no tool / screwdriver / pliers / both takes T, T/2, T, T/2 and gives Y, Y, 1.5Y, 1.5Y; a live
# part bites bare hands and not gloved ones; every other box hangs on a wall clear of everything, the player can walk to it
# from the spawn (his own collider, cell by cell), a room's take empties it and it is full again the next day.
# What lies in the slots is rolled (#1101, loot_roll.gd): the test takes the first seed whose day-1 roll puts in b1 the
# things it had before (two relays, a board, a telephone cable).
# Prints "FUSE BOX OK" (exit 0) or "FUSE BOX FAIL: <reason>" (exit 1).
extends SceneTree

const LootRoll := preload("res://scripts/loot_roll.gd")
const B1 := ["relay_silver", "relay_silver", "circuit_board", "telephone_cable"]

var _place: Node3D
var _player: CharacterBody3D
var _box: Node3D
var _gs: Node
var _spawn := Vector3.ZERO   # where the raid puts the player (the walk to each box starts there)

func _initialize() -> void:
	load("res://scripts/depot6/depot6_guards.gd").set("roll_places", false)  # walks laid out with the guards on their own beats (#1117)
	DirAccess.remove_absolute("user://save.json")
	Depot6Doors.start_open = true   # the player opens them with E; the walk to each box goes through
	var places := root.get_node_or_null("Places")
	if places != null:
		places.autostart = false
		places.current = "depot"
	_gs = root.get_node("GameState")
	_gs.reset_state()
	_gs.state["worldSeed"] = _seed_of_b1()
	_place = (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(_place)
	current_scene = _place
	_run.call_deferred()

func _seed_of_b1() -> int:
	var data := LootRoll.data()
	for world_seed in 20000:
		var got := {}
		for e: Dictionary in LootRoll.roll(data, world_seed, 1):
			got[e["id"]] = e["item"]
		if range(4).all(func(i: int) -> bool: return got["b1_k%d@1" % (i + 1)] == B1[i]):
			return world_seed
	return -1

func _fail(why: String) -> void:
	print("FUSE BOX FAIL: ", why)
	quit(1)

func _wait(seconds: float) -> void:
	for i in int(ceil(seconds * 60.0)):
		await physics_frame
		await process_frame

func _key(code: Key) -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = code
		e.keycode = code
		e.pressed = down
		Input.parse_input_event(e)
		await _wait(0.05)

func _open_by_e() -> bool:
	Input.action_press("interact")
	await _wait(1.5)
	Input.action_release("interact")
	await _wait(0.8)
	return _box.is_open()

# The stealth noise while the box works, and what a guard with his back to you makes of it at 6 m and at 20 m (he stops to listen from 0.7 of what he needs to hear, data/guard_brain.json suspectHear).
func _noise_case() -> bool:
	var cfg: Dictionary = load("res://scripts/game_data.gd").load_data("depot6/boxes")
	var stealth: Node = _player.stealth
	(_player.get_node("Head/Camera3D/Flashlight") as Node3D).visible = false
	for what: String in ["open", "pull"]:
		var level := float(cfg[what + "Noise"]["level"])
		for far: bool in [false, true]:
			await _wait(1.5)   # quiet again
			var still: float = stealth.noise
			var guard := await _guard_at(20.0 if far else 6.0)
			if what == "open":
				_box.open()
			else:
				_box.part_pulled("", "")
			await _wait(0.1)
			if still > 0.01 or absf(float(stealth.noise) - level) > 0.001:
				_fail("%s noise %.2f (before %.2f), wanted %.2f" % [what, stealth.noise, still, level])
				return false
			var brain: GuardBrain = guard[1]
			var heard := 0.0
			for i in 54:   # 0.9 s, inside the 1 s the noise rings
				(guard[0] as GuardPatrol).step(1.0 / 60.0)
				brain.tick(1.0 / 60.0, [_player])
				heard = maxf(heard, float(brain.best.get("hear", 0.0)))
				await physics_frame
			print("%s %.2f, guard at %s m: hear margin %.2f, state %s" % [what, level, "20" if far else "6", heard, brain.state])
			if far and (heard >= 1.0 or brain.state != "patrol"):
				_fail("a guard beyond earshot reacted to %s" % what)
				return false
			if not far and (heard < 1.0 or brain.state == "patrol"):
				_fail("a guard in earshot did not react to %s" % what)
				return false
			guard[0].queue_free()
			if _box.is_open():
				_box.close(true)
	return true

# [GuardPatrol, GuardBrain] standing `dist` metres into the hall from the player, looking away from him.
func _guard_at(dist: float) -> Array:
	var away := _box.global_basis.z
	var at := Vector3(_player.position.x, 0.0, _player.position.z) + away * dist
	var cfg: Dictionary = load("res://scripts/game_data.gd").load_data("depot6/guards")
	var yaw := rad_to_deg(atan2(-away.x, -away.z))
	var def := {"id": "T", "variant": "suchar", "speed": 1.6, "runSpeed": 3.0, "start": 0, "route": [{"x": at.x, "z": at.z, "pause_s": 1000.0, "look_yaw": yaw}]}
	var g := GuardPatrol.create(def, cfg["tuning"], true)
	_place.add_child(g)
	g.drive_enabled = false
	var b := GuardBrain.attach(g)
	b.set_physics_process(false)
	b.cfg = b.cfg.duplicate()
	b.cfg["arrivalGrace"] = 0.0
	for i in 20:
		g.step(1.0 / 60.0)
		await physics_frame
	g.global_position = at
	g.rotation.y = deg_to_rad(yaw)
	return [g, b]

func _run() -> void:
	await _wait(0.5)
	_player = _place.get_node("Player") as CharacterBody3D
	_spawn = _player.position
	_box = _place.get_node_or_null("FuseBox_b1") as Node3D
	if _box == null:
		return _fail("no FuseBox_b1 in depot6")
	print("box at ", _box.position, " facing ", _box.global_basis.z)
	for g in _place.guards.brains:   # the depot's own guards stay out of this
		g.set_physics_process(false)
	if _box.get_node_or_null("Solid") == null:
		return _fail("no collider")
	if _box.parts.size() != 4:
		return _fail("expected 4 parts, have %d" % _box.parts.size())

	# a metre in front of it, looking at it
	var front := _box.global_position + _box.global_basis.z * 1.1
	_player.position = Vector3(front.x, 0.02, front.z)
	_player.rotation.y = atan2(_box.global_basis.z.x, _box.global_basis.z.z)
	(_player.get_node("Head") as Node3D).rotation.x = -0.2
	_place.update_cells()
	await _wait(0.6)
	var space := _player.get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(front, _box.global_position + _box.global_basis.z * 0.02 - Vector3(0, 0.3, 0), 1, [_player.get_rid()])
	var hit := space.intersect_ray(q)
	if hit.is_empty() or (hit["collider"] as Node).get_parent() != _box:
		return _fail("something else is in front of the box: %s" % str(hit))
	if _player.interactor.aimed == null:
		return _fail("the crosshair finds nothing on the box")
	if not await _open_by_e():
		return _fail("holding E did not open it")
	if paused:
		return _fail("the tree is paused")
	if _player.is_physics_processing():
		return _fail("the player still walks while the box is open")
	await _key(KEY_ESCAPE)
	await _wait(0.8)
	if _box.is_open() or not _player.is_physics_processing() or not _player.interactor.is_physics_processing():
		return _fail("Esc did not close it and give the player back")

	if not await _noise_case():
		return

	# take one thing with Enter: into the bag, weight on the bag, spot empty
	if not await _open_by_e():
		return _fail("second open")
	var kg: float = _gs.bag_weight()
	await _key(KEY_ENTER)
	await _wait(2.0)
	if _gs.state["bag"] != ["relay_silver"] or absf(_gs.bag_weight() - kg - 0.3) > 0.001:
		return _fail("bag after Enter: %s %.2f kg" % [_gs.state["bag"], _gs.bag_weight()])
	if _box.parts.has("b1_k1@1") or not _gs.is_picked("depot", "b1_k1@1"):
		return _fail("spot b1_k1 not emptied")
	if paused:
		return _fail("the tree is paused after a pull")

	# too heavy: stays, with a line
	var fill: Array = _gs.state["bag"]
	while _gs.bag_fits("scrap_rod"):
		fill.append("scrap_rod")
	while _gs.bag_fits("relay_silver"):
		fill.append("relay_silver")
	var n := fill.size()
	_box.pick("b1_k4@1")   # the cable, 3 kg
	await _wait(2.0)
	if not _box.parts.has("b1_k4@1") or (_gs.state["bag"] as Array).size() != n or _box.line == "":
		return _fail("a heavy part: kept %s, line '%s'" % [_box.parts.has("b1_k4@1"), _box.line])
	_gs.state["bag"] = []

	# caught or hurt: out of the box
	_player.health.hurt("arms", 1.0)
	await _wait(1.0)
	if _box.is_open() or not _player.is_physics_processing():
		return _fail("a hit did not close the box")

	# reopen, then save and load: the emptied spot stays empty
	if not await _open_by_e():
		return _fail("open after the hit")
	if _box.parts.size() != 3:
		return _fail("reopened with %d parts" % _box.parts.size())
	await _key(KEY_ESCAPE)
	await _wait(0.8)
	_gs.save_game()
	_gs.reset_state()
	_gs.load_game()
	var walls := []
	for z in _place.zones.values():
		for bx in z.boxes:
			walls.append([bx[0], bx[1]])
	var cfg: Dictionary = load("res://scripts/game_data.gd").load_data("depot6/boxes")
	cfg = LootRoll.box_cfg()
	var again: Node3D = load("res://scripts/fuse_box.gd").new()
	again.setup(cfg, cfg["BOXES"][0], walls)
	_place.add_child(again)
	if again.parts.has("b1_k1@1") or again.parts.size() != 3:
		return _fail("after load the box holds %s" % str(again.parts.keys()))

	# a room: the host's take reaches a guest's box as "gone"
	if NetLoot._spot_item("depot", "b1_k3@1") != "circuit_board":
		return _fail("net_loot does not know the box's spots")
	var loot := NetLoot.new()
	root.add_child(loot)
	var guest_part: Node3D = again.parts["b1_k3@1"]
	loot.register(guest_part)
	loot._on_answer("depot", "b1_k3@1", false, false)
	await _wait(0.2)
	if again.parts.has("b1_k3@1") or not _gs.is_picked("depot", "b1_k3@1") or (_gs.state["bag"] as Array).has("circuit_board"):
		return _fail("the guest still sees what the host took")
	again.queue_free()
	if not await _power_case():
		return
	if not await _room_case():
		return
	if not await _tool_case():
		return
	if not await _boxes_case():
		return
	_place.queue_free()   # freed before quitting, so nothing is reported as leaked
	loot.queue_free()
	await _wait(0.5)
	print("FUSE BOX OK")
	quit(0)

# ---- stage 2: electricity (#847) ----

const NetScript := preload("res://scripts/net.gd")

# The pointer over a control of the open box, or over bare board ("" = nothing).
func _point(id: String) -> void:
	var e := InputEventMouseMotion.new()
	var screen = _box._view.screen
	e.position = screen.camera.unproject_position(_box.to_global(Vector3(-0.22, -0.34, 0.02))) if id == "" else screen.on_picture(id)
	e.position = root.get_final_transform() * e.position
	Input.parse_input_event(e)
	await _wait(0.05)

func _button(down: bool) -> void:
	var e := InputEventMouseButton.new()
	e.button_index = MOUSE_BUTTON_LEFT
	e.pressed = down
	e.position = root.get_final_transform() * _box._view.screen.on_picture(_box._view.screen.focused if _box._view.screen.focused != "" else "main_switch")
	Input.parse_input_event(e)

# A click: down for a tenth of a second and up.
func _click(id: String) -> void:
	await _point(id)
	_button(true)
	await _wait(0.1)
	_button(false)

# The seed whose first roll is on the shocking side (or not).
func _seed_for(shock: bool) -> int:
	var chance := float(_box._cfg["power"]["shockChance"])
	var r := RandomNumberGenerator.new()
	for i in 1000:
		r.seed = i
		if (r.randf() < chance) == shock:
			return i
	return 0

# Holds the button on a part until it is in the bag (or `most` seconds); returns the seconds it took.
func _hold_until_taken(id: String, most: float) -> float:
	await _point(id)
	_button(true)
	var frames := 0
	while _box.parts.has(id) and frames < int(most * 60.0):
		await physics_frame
		await process_frame
		frames += 1
	_button(false)
	return frames / 60.0

func _restock() -> void:
	_gs.state["picked"] = {}
	_gs.state["bag"] = []
	for i in 4:
		_box.respawn_spot("b1_k%d@1" % (i + 1))

func _arms(hp: float, legs := 60.0) -> void:
	_gs.state["health"] = {"arms": hp, "legs": legs}

# A clear line of `dist` metres from where the player stands (the box's own normal first), as a flat direction.
func _open_line(dist: float) -> Vector3:
	var space := _player.get_world_3d().direct_space_state
	var from := _player.global_position + Vector3.UP * 1.2
	var out := _box.global_basis.z
	for i in 72:
		var d := out.rotated(Vector3.UP, deg_to_rad(5.0 * i * (1.0 if i % 2 == 0 else -1.0)))
		var q := PhysicsRayQueryParameters3D.create(from, from + d * dist + Vector3.UP * 0.4, 1, [_player.get_rid()])
		if space.intersect_ray(q).is_empty():
			return d
	return Vector3.ZERO

func _listener(dist: float, dir: Vector3) -> Array:
	var at := Vector3(_player.position.x, 0.0, _player.position.z) + dir * dist
	var tune: Dictionary = load("res://scripts/game_data.gd").load_data("depot6/guards")["tuning"]
	var yaw := rad_to_deg(atan2(-dir.x, -dir.z))
	var g := GuardPatrol.create({"id": "T", "variant": "suchar", "speed": 1.6, "runSpeed": 3.0, "start": 0,
		"route": [{"x": at.x, "z": at.z, "pause_s": 1000.0, "look_yaw": yaw}]}, tune, true)
	_place.add_child(g)
	g.drive_enabled = false
	var b := GuardBrain.attach(g)
	b.set_physics_process(false)
	b.cfg = b.cfg.duplicate()
	b.cfg["arrivalGrace"] = 0.0
	for i in 10:
		g.step(1.0 / 60.0)
		await physics_frame
	g.global_position = at
	g.rotation.y = deg_to_rad(yaw)
	return [g, b]

# The real click that makes the noise ("crack" or "lever"), and a guard `dist` m away with a clear line: did he turn to it?
func _guard_hears(what: String, dist: float, want: bool) -> bool:
	await _wait(1.5)
	_arms(40.0)
	_restock()
	_box.set_live(true)
	if not await _open_by_e():
		return _no("open before the guard at %.1f m" % dist)
	var dir := _open_line(dist)
	if dir == Vector3.ZERO:
		return _no("no clear %.1f m line from the box" % dist)
	var guard := await _listener(dist, dir)
	_box.rng.seed = _seed_for(true)
	await _click("b1_k2@1" if what == "crack" else "main_switch")
	var brain: GuardBrain = guard[1]
	var heard := 0.0
	for i in 45:
		(guard[0] as GuardPatrol).step(1.0 / 60.0)
		brain.tick(1.0 / 60.0, [_player])
		heard = maxf(heard, float(brain.best.get("hear", 0.0)))
		await physics_frame
		await process_frame
	print("%s (noise %.2f), guard at %.1f m: hear margin %.2f, state %s" % [what, _player.stealth.noise, dist, heard, brain.state])
	var state := brain.state
	guard[0].queue_free()
	_box.close(true)
	await _wait(0.3)
	if (state != "patrol") != want:
		return _no("%s at %.1f m: state %s, wanted reaction %s" % [what, dist, state, want])
	return true

func _no(why: String) -> bool:
	_fail(why)
	return false

func _power_case() -> bool:
	var power: Dictionary = _box._cfg["power"]
	_arms(40.0)
	_restock()
	await _wait(1.5)
	if not _box.live or not _box.hum_on:
		return _no("a fresh box is not live and humming")
	var hum: AudioStreamWAV = load("res://scripts/fuse_box_sound.gd").stream("hum")
	if hum.loop_mode != AudioStreamWAV.LOOP_FORWARD or load("res://scripts/fuse_box_sound.gd").stream("crack").data.is_empty():
		return _no("the box sounds are not built")
	(_player.get_node("Head/Camera3D/Flashlight") as Node3D).visible = false
	await _wait(0.4)
	print("standing at the box, torch off: visibility %.2f" % _player.stealth.visibility)
	(_player.get_node("Head/Camera3D/Flashlight") as Node3D).visible = true
	await _wait(0.4)
	print("standing at the box, torch on: visibility %.2f" % _player.stealth.visibility)

	_gs.state["tools"] = ["voltage_tester"]   # the live tag is the tester's (#1288)
	if not await _open_by_e():
		return _no("open for stage 2")
	await _point("b1_k2@1")
	var head: String = _box._view.caption.lines[0].text.replace("\n", " ")
	if not head.contains("pod napięciem"):
		return _no("a live part is not named as live: '%s'" % head)
	await _point("b1_k1@1")
	if _box._view.caption.lines[0].text.replace("\n", " ").contains("pod napięciem"):
		return _no("a dead part is named as live")
	_gs.state["tools"] = []

	# a click on a live part: shock
	await _wait(1.2)
	_box.rng.seed = _seed_for(true)
	await _point("b1_k2@1")
	_button(true)
	await _wait(0.1)
	_button(false)
	var flash := 0
	var jolt := 0.0
	var noise := 0.0
	var lit := 0.0
	for i in 40:
		await process_frame
		await physics_frame
		if _box.get_node_or_null("Spark") != null:
			flash += 1
		jolt = maxf(jolt, _box._view.position.z)
		noise = maxf(noise, _player.stealth.noise)
		lit = maxf(lit, _player.stealth.visibility)
	print("shock: arms %.0f, noise %.2f, spark %d frames, jolt %.2f m, visibility %.2f" % [_player.health.hp("arms"), noise, flash, jolt, lit])
	if absf(_player.health.hp("arms") - (40.0 - float(power["shockDamage"]))) > 0.01 or absf(noise - float(power["shockNoise"]["level"])) > 0.001:
		return _no("shock: arms %.1f noise %.2f" % [_player.health.hp("arms"), noise])
	if flash != int(power["flashFrames"]) or jolt < 0.05 or _box._view.position != Vector3.ZERO:
		return _no("spark %d frames, jolt %.2f, camera left at %s" % [flash, jolt, _box._view.position])
	if not _box.parts.has("b1_k2@1") or not (_gs.state["bag"] as Array).is_empty() or not _box.is_open():
		return _no("after a shock the part must stay, the box open")

	# the steady hand: held for the whole time
	await _wait(1.2)
	_box.rng.seed = _seed_for(true)
	var secs := await _hold_until_taken("b1_k2@1", 6.0)
	if _box.parts.has("b1_k2@1") or _gs.state["bag"] != ["relay_silver"]:
		return _no("a full hold did not take the part")
	if absf(secs - float(power["carefulSeconds"])) > 0.25 or absf(_player.health.hp("arms") - 28.0) > 0.01:
		return _no("careful pull took %.2f s, arms %.1f" % [secs, _player.health.hp("arms")])
	await _wait(0.1)
	print("careful pull, sound arms: %.2f s, arms %.0f, noise %.2f" % [secs, _player.health.hp("arms"), _player.stealth.noise])
	if absf(_player.stealth.noise - float(_box._cfg["pullNoise"]["level"])) > 0.001:
		return _no("careful pull noise %.2f" % _player.stealth.noise)

	# half way: the pointer moves off, or the finger lets go
	for how: String in ["moved off", "let go"]:
		_restock()
		await _wait(1.5)
		await _point("b1_k2@1")
		_button(true)
		await _wait(float(power["carefulSeconds"]) * 0.5)
		if how == "moved off":
			await _point("")
			await _wait(2.0)
		_button(false)
		await _wait(2.0)
		if not _box.parts.has("b1_k2@1") or not (_gs.state["bag"] as Array).is_empty() or _player.stealth.noise > 0.001 \
				or absf(_player.health.hp("arms") - 28.0) > 0.01 or absf(_box.parts["b1_k2@1"].position.z - 0.01) > 0.001:
			return _no("%s half way did something" % how)

	# a lucky click: it comes out like any other
	_restock()
	_box.rng.seed = _seed_for(false)
	await _click("b1_k2@1")
	await _wait(2.0)
	if _box.parts.has("b1_k2@1") or absf(_player.health.hp("arms") - 28.0) > 0.01:
		return _no("a lucky click did not simply pull")

	# the main switch: a clunk, the buzz stops, a click on a live part is safe
	_restock()
	await _wait(1.5)
	await _click("main_switch")
	await _wait(0.3)
	print("lever: noise %.2f, live %s, hum %s" % [_player.stealth.noise, _box.live, _box.hum_on])
	if _box.live or _box.hum_on or absf(_player.stealth.noise - float(power["leverNoise"]["level"])) > 0.001:
		return _no("the switch: live %s hum %s noise %.2f" % [_box.live, _box.hum_on, _player.stealth.noise])
	_box.rng.seed = _seed_for(true)
	await _click("b1_k2@1")
	await _wait(2.0)
	if _box.parts.has("b1_k2@1") or absf(_player.health.hp("arms") - 28.0) > 0.01:
		return _no("with the switch down a click still bit")
	_box.close(true)

	# hurt and bad arms: the steady hand takes longer
	for c: Array in [[20.0, 1], [8.0, 2]]:
		_arms(c[0])
		_restock()
		_box.set_live(true)
		await _wait(0.5)
		if not await _open_by_e():
			return _no("open with hurt arms")
		var want := float(power["carefulSeconds"]) * float(power["armsSlow"][c[1]])
		var took := await _hold_until_taken("b1_k4@1", 8.0)
		print("careful pull, arms %.0f of 40 (level %d): %.2f s" % [c[0], _player.health.level("arms"), took])
		if absf(took - want) > 0.3:
			return _no("arms %.0f: %.2f s, wanted %.2f" % [c[0], took, want])
		_box.close(true)

	# nothing left in the arms: the burn goes on into the legs
	_arms(0.0)
	_restock()
	await _wait(0.5)
	if not await _open_by_e():
		return _no("open with no arms")
	_box.rng.seed = _seed_for(true)
	await _click("b1_k2@1")
	await _wait(0.5)
	if absf(_player.health.hp("legs") - 48.0) > 0.01 or _player.health.hp("arms") != 0.0 or not _box.is_open():
		return _no("arms at 0: legs %.1f arms %.1f" % [_player.health.hp("legs"), _player.health.hp("arms")])
	_box.close(true)

	# how far a guard on his beat turns his head (suspectHear), on concrete, nothing in between
	for c: Array in [["crack", 33.8, true], ["crack", 39.3, false], ["lever", 38.0, true], ["lever", 43.5, false]]:
		if not await _guard_hears(c[0], c[1], c[2]):
			return false
	return true

# ---- stage 3: tools (#848) ----

func _tools(list: Array) -> void:
	_gs.state["tools"] = list
	_gs.state["picked"] = {}
	_gs.state["bag"] = []
	for id: String in _box.parts.keys():
		var p: Node = _box.parts[id]
		_box.parts.erase(id)
		p.free()
	_arms(40.0)

# [seconds from holding E to the first thing in the bag, things the box held]
func _work_once() -> Array:
	_box.set_live(true)
	await _wait(1.0)
	Input.action_press("interact")
	var frames := 0
	while not _box.is_open() and frames < 600:
		await physics_frame
		await process_frame
		frames += 1
	Input.action_release("interact")
	var held := frames / 60.0
	await _wait(0.8)
	var count: int = _box.parts.size()
	_box.pick("b1_k1@1")   # a dead part
	var pull := 0
	while _box.parts.has("b1_k1@1") and pull < 600:
		await physics_frame
		await process_frame
		pull += 1
	_box.close(true)
	return [held + pull / 60.0, count]

func _tool_case() -> bool:
	var cfg: Dictionary = _box._cfg
	var t := float(cfg["openHoldSeconds"]) + float(cfg["pullSeconds"])
	var y: int = cfg["BOXES"][0]["items"].size()
	for c: Array in [[[], 1.0, 1.0], [["screwdriver"], 0.5, 1.0], [["pliers"], 1.0, 1.5], [["screwdriver", "pliers"], 0.5, 1.5]]:
		_tools(c[0].duplicate())
		var got := await _work_once()
		print("tools %s: %.2f s (T %.2f), %d things (Y %d)" % [c[0], got[0], t, got[1], y])
		if absf(got[0] - t * c[1]) > 0.15 or got[1] != roundi(y * c[2]):
			return _no("tools %s: %.2f s, %d things" % [c[0], got[0], got[1]])
	var words: Dictionary = cfg["words"]
	for c: Array in [[["voltage_tester"], "b1_k2@1", words["needGloves"]], [["voltage_tester"], "b1_k1@1", words["needScrewdriver"]], [["voltage_tester", "screwdriver"], "b1_k1@1", words["needPliers"]],
			[["screwdriver", "pliers", "insulated_gloves"], "b1_k2@1", ""], [["insulated_gloves"], "b1_k2@1", words["needScrewdriver"]]]:
		_tools(c[0].duplicate())
		await _wait(0.3)
		if not await _open_by_e():
			return _no("open for the hint")
		await _point(c[1])
		var shown: String = _box._view.caption.lines[1].text.replace("\n", " ")
		print("tools %s on %s: '%s'" % [c[0], c[1], shown])
		_box.close(true)
		if shown != c[2]:
			return _no("hint with %s on %s: '%s'" % [c[0], c[1], shown])
	# a click on a live part: bare hands get the shock, gloved ones the part
	for c: Array in [[[], false], [["insulated_gloves"], true]]:
		_tools(c[0].duplicate())
		_box.set_live(true)
		await _wait(1.2)
		if not await _open_by_e():
			return _no("open for the gloves")
		_box.rng.seed = _seed_for(true)
		await _click("b1_k2@1")
		await _wait(2.0)
		var safe: bool = c[1]
		print("tools %s, click on a live part: arms %.0f of 40, taken %s" % [c[0], _player.health.hp("arms"), not _box.parts.has("b1_k2@1")])
		if safe == _box.parts.has("b1_k2@1") or (_player.health.hp("arms") == 40.0) != safe:
			return _no("gloves %s: arms %.0f, part left %s" % [safe, _player.health.hp("arms"), _box.parts.has("b1_k2@1")])
		_box.close(true)
	_tools([])
	return true

# ---- stage 3: the other boxes ----

func _cell(at: Vector3) -> Vector2i:
	return Vector2i(roundi(at.x / 0.5), roundi(at.z / 0.5))

# The floor cells the player's own collider can walk to from the spawn (0.5 m grid, the ground floor), until every
# `goals` cell is among them.
func _walkable(from: Vector3, goals: Array) -> Dictionary:
	const STEP := 0.5
	var start := Vector2i(roundi(from.x / STEP), roundi(from.z / STEP))
	var seen := {start: true}
	var todo: Array[Vector2i] = [start]
	var head := 0
	while head < todo.size() and not goals.all(func(g: Vector2i) -> bool: return seen.has(g)):
		var c: Vector2i = todo[head]
		head += 1
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var n := c + d
			if seen.has(n) or absf(n.x * STEP) > 100.0 or n.y * STEP < -45.0 or n.y * STEP > 160.0:
				continue
			var at := Transform3D(Basis.IDENTITY, Vector3(c.x * STEP, 0.3, c.y * STEP))   # lifted over steps and thresholds
			if _player.test_move(at, Vector3(d.x * STEP, 0, d.y * STEP)):
				continue
			seen[n] = true
			todo.append(n)
	return seen

func _boxes_case() -> bool:
	var cfg: Dictionary = _box._cfg
	var boxes: Array = _place.find_children("FuseBox_*", "Node3D", false, false)
	if boxes.size() != (cfg["BOXES"] as Array).size() or boxes.size() < 6:
		return _no("%d boxes in the depot" % boxes.size())
	var goals := boxes.map(func(b: Node3D) -> Vector2i: return _cell(b.global_position + b.global_basis.z))
	var walk := _walkable(_spawn, goals)
	print("walkable from the spawn: %d cells of 0.5 m" % walk.size())
	var space := _player.get_world_3d().direct_space_state
	var dead := 0
	for b: Node3D in boxes:
		var out := b.global_basis.z
		var side := b.global_basis.x
		for c: Vector2 in [Vector2(-0.29, -0.39), Vector2(0.29, -0.39), Vector2(-0.29, 0.39), Vector2(0.29, 0.39)]:
			var o := b.global_position + side * c.x + Vector3.UP * c.y
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(o + out * 0.3, o - out * 0.1, 1, [_player.get_rid(), b.get_node("Solid").get_rid()]))
			if hit.is_empty() or absf(((hit["position"] as Vector3) - b.global_position).dot(out)) > 0.02:
				return _no("%s: no flat wall behind a corner" % b.name)
		var q := PhysicsShapeQueryParameters3D.new()
		var shape := BoxShape3D.new()
		shape.size = Vector3(0.7, 0.9, 0.6)
		q.shape = shape
		q.transform = Transform3D(b.global_basis, b.global_position + out * 0.33)
		q.exclude = [_player.get_rid(), b.get_node("Solid").get_rid()]
		var ui: Array = []
		for hit: Dictionary in space.intersect_shape(q, 8):
			if not (hit["collider"] as Node).get_parent() == b:
				ui.append(str((hit["collider"] as Node).get_path()))
		if not ui.is_empty():
			return _no("%s is inside %s" % [b.name, ui])
		var stand := b.global_position + out * 1.0
		if not walk.has(_cell(stand)):
			return _no("%s: the player cannot walk to %s" % [b.name, stand])
		# the crosshair meets it from there
		_player.position = Vector3(stand.x, 0.15, stand.z)
		_player.velocity = Vector3.ZERO
		_player.rotation.y = atan2(out.x, out.z)
		(_player.get_node("Head") as Node3D).rotation.x = -0.2
		_place.update_cells()
		await _wait(0.8)
		if _player.interactor.aimed != b._it:
			return _no("%s: the crosshair finds %s" % [b.name, _player.interactor.aimed])
		if not b.live:
			dead += 1
		print("%s at %s, %d things, %s: reachable" % [b.name, b.global_position, b.parts.size(), "live" if b.live else "dead"])
	if dead == 0 or dead == boxes.size():
		return _no("%d dead boxes of %d" % [dead, boxes.size()])

	# a room: the host's takes empty a guest's box; the next day it is full again
	var walls := []
	for z in _place.zones.values():
		for bx in z.boxes:
			walls.append([bx[0], bx[1]])
	var loot := NetLoot.new()
	root.add_child(loot)
	for spec: Dictionary in cfg["BOXES"].slice(1):
		_gs.state["picked"] = {}
		var guest: Node3D = load("res://scripts/fuse_box.gd").new()
		guest.setup(cfg, spec, walls)
		_place.add_child(guest)
		var full: int = guest.parts.size()
		for id: String in guest.parts.keys():
			if NetLoot._spot_item("depot", id) != guest.parts[id].item_id:
				return _no("net_loot does not know %s" % id)
			loot.register(guest.parts[id])
			loot._on_answer("depot", id, false, false)
		await _wait(0.2)
		if full != spec["items"].size() or not guest.parts.is_empty():
			return _no("%s: the guest still holds %s" % [spec["id"], guest.parts.keys()])
		guest.free()
		_gs.state["day"] = int(_gs.state["day"]) + 1
		var fresh: Node3D = load("res://scripts/fuse_box.gd").new()
		var next := LootRoll.box_cfg(int(_gs.state["day"]))   # the next day's roll, as a new visit builds it
		var next_spec: Dictionary = (next["BOXES"] as Array).filter(func(x: Dictionary) -> bool: return x["id"] == spec["id"])[0]
		fresh.setup(next, next_spec, walls)
		_place.add_child(fresh)
		if fresh.parts.size() != full:
			return _no("%s: %d things the next day" % [spec["id"], fresh.parts.size()])
		fresh.free()
		_gs.state["day"] = int(_gs.state["day"]) - 1   # or the raid's own clock sends us home mid-test
	loot.queue_free()
	return true

# ---- a room: host and two guests in one process (as net_loot_test.gd), the switch is shared ----

class FakeLever extends Node:
	var place_id := "depot"
	var box_id := "b1"
	var live := true
	func set_live(on: bool) -> void:
		live = on

func _side(label: String) -> Node:
	var side := Node.new()
	side.name = label
	root.add_child(side)
	set_multiplayer(SceneMultiplayer.new(), NodePath("/root/" + label))
	var n: Node = NetScript.new()
	n.name = "Net"
	n.skip_upnp = true
	side.add_child(n)
	n.get_node("NetView").send_local = false
	return n

func _until(cond: Callable) -> bool:
	var end := Time.get_ticks_msec() + 4000
	while Time.get_ticks_msec() < end and not cond.call():
		await process_frame
	return cond.call()

func _lever(net: Node) -> FakeLever:
	var l := FakeLever.new()
	root.add_child(l)
	net.loot.register_lever(l)
	return l

func _room_case() -> bool:
	var h := _side("H")
	var g1 := _side("G1")
	var g2 := _side("G2")
	var port: int = int(JSON.parse_string(FileAccess.get_file_as_string("res://data/net.json"))["NET"]["port"]) + 47
	if h.host("Janek", port) != OK:
		return _no("host() failed")
	g1.join("127.0.0.1:%d" % port, "Ola")
	g2.join("127.0.0.1:%d" % port, "Kuba")
	if not await _until(func(): return h.players.size() == 3 and g1.players.size() == 3 and g2.players.size() == 3):
		return _no("room did not fill")
	for n in [h, g1, g2]:
		n.raid.raid_place = "depot"
	var hb := _lever(h)
	_box.set_live(true)
	_box.net_loot = g1.loot
	g1.loot.register_lever(_box)   # the real box is a guest's
	h.loot.set_lever(hb, false)
	if not await _until(func(): return not _box.live):
		return _no("the guest's box did not see the host's switch")
	var late := _lever(g2)   # a floor built after the throw asks the host
	if not await _until(func(): return not late.live):
		return _no("a late floor did not learn the switch is down")
	_box.throw_switch()   # the guest throws it back up
	if not await _until(func(): return hb.live and late.live):
		return _no("a guest's throw did not reach host %s / other guest %s" % [hb.live, late.live])
	print("room: host -> guest, late floor, guest -> everybody: shared")
	_box.net_loot = null
	for n in [h, g1, g2]:
		n.get_parent().queue_free()
	await _wait(0.3)
	return true
