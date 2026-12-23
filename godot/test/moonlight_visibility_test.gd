# Moonlight through the roof and windows makes you easier to see (#582), in the real depot 6 wagon hall.
#   godot --headless --path godot -s res://test/moonlight_visibility_test.gd --fixed-fps 60
# Prints "MOONLIGHT_VISIBILITY OK" (exit 0) or "MOONLIGHT_VISIBILITY FAIL: <reason>" (exit 1).
extends SceneTree

const Sense := preload("res://scripts/stealth_sense.gd")
const GameData := preload("res://scripts/game_data.gd")
const Stealth := preload("res://scripts/player_stealth.gd")
const PATCH := Vector3(-75.5, 0.1, 38.6)       # on the floor patch of the west window, by the stairs
const BESIDE := Vector3(-75.5, 0.1, 39.6)      # one metre beside it, under the solid wall's shadow
const WALK_Z := 38.6
const WALK_FROM := -80.5       # further west a lamp by the stairs counts too
const WALK_TO := -72.5

var fails: Array[String] = []
var _player: CharacterBody3D
var _st: Node
var _hold := Vector3.ZERO

func _initialize() -> void:
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	var map := (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(map)
	_player = map.get_node("Player") as CharacterBody3D
	await _frames(30)
	_st = _player.get("stealth")
	(_player.get("_flashlight") as SpotLight3D).visible = false
	await _run(map)
	if fails.is_empty():
		print("MOONLIGHT_VISIBILITY OK")
	else:
		print("MOONLIGHT_VISIBILITY FAIL: " + "; ".join(fails))
	quit(0 if fails.is_empty() else 1)

func _check(ok: bool, what: String) -> void:
	if not ok:
		fails.append(what)

func _frames(n: int) -> void:
	for i in n:
		if _hold != Vector3.ZERO:
			_player.global_position = _hold
			_player.velocity = Vector3.ZERO
		await process_frame

# Stands him on the spot until everything has settled; returns the visibility level (1..100).
func _stand(at: Vector3, frames := 60) -> int:
	_hold = at
	await _frames(frames)
	return Sense.level(_st.visibility)

func _run(map: Node3D) -> void:
	var cfg: Dictionary = GameData.load_data("stealth")["LIGHT"]
	# 1. In the patch against one metre beside it.
	var dark := await _stand(BESIDE)
	var dark_v: float = _st.visibility
	_check(_st.moon == 0.0, "moonlight beside the patch: %.2f" % _st.moon)
	var lit := await _stand(PATCH)
	var lit_v: float = _st.visibility
	var lit_moon: float = _st.moon
	print("standing: beside %d (light %.3f) | patch %d (moon %.2f, light %.3f) | lamps %d" % [dark, dark_v / 0.8, lit, lit_moon, _st.light, _st.lamps_near])
	_check(lit >= dark * 2, "the patch (%d) is not clearly easier to see than beside it (%d)" % [lit, dark])
	_check(lit_v < Sense.visibility(Sense.light_level(false, [{"distance": 4.5, "range": 9.0, "energy": 1.5}]), "stand", 0.0), "the patch is as bright as a lamp pool")
	_check(_st.ambient > 0.0 and is_equal_approx(_st.ambient, _st.light), "the eye's ambient light lacks the moon")
	await _guard(map, dark, lit)
	# 2. Out of the patch: down within one sample and the smoothing time.
	await _stand(PATCH)
	_hold = BESIDE
	var n := 0
	while _st.visibility > dark_v + 0.0005 and n < 120:
		await _frames(1)
		n += 1
	var most := int(ceil((float(cfg["moonSmooth"]) + float(cfg["updateEvery"])) * 60.0)) + 2
	print("out of the patch: back to %d after %.2f s of game time (at most %.2f)" % [Sense.level(_st.visibility), n / 60.0, most / 60.0])
	_check(n <= most, "took %d frames to go dark, at most %d" % [n, most])
	await _stand(BESIDE)    # his head in the dark, so only the asked points count below
	await _bars(dark)
	await _walk(dark, cfg)
	await _crouched()
	await _feet_only()
	_pale_floor()
	await _elsewhere()
	_cost()

# A guard between the two sure-sight ranges sees him in the patch and not beside it.
func _guard(map: Node3D, dark: int, lit: int) -> void:
	var per := float(GameData.load_data("stealth")["EYE"]["perMetre"]) * float(GameData.load_data("stealth")["EYE"]["refView"])
	var gcfg := GameData.load_data("depot6/guards")
	var def := {"id": "T", "variant": "suchar", "speed": 1.0, "runSpeed": 3.0, "start": 0,
		"route": [{"x": PATCH.x, "z": PATCH.z, "pause_s": 1000.0, "look_yaw": 0}]}
	var guard := GuardPatrol.create(def, gcfg["tuning"], true)
	map.add_child(guard)
	guard.drive_enabled = false
	guard.set_physics_process(false)
	var brain := GuardBrain.attach(guard)
	brain.set_physics_process(false)
	brain.set("_beam", null)
	for l in guard.find_children("*", "Light3D", true, false):
		(l as Light3D).visible = false    # his torch off: this is about the moon
	var view := float(brain.cfg["viewDistance"])
	var far_dark := dark * view / per
	var far_lit := lit * view / per
	var d := (far_dark + far_lit) * 0.5
	var found := false
	for a in 16:
		var dir := Vector3(sin(a * TAU / 16.0), 0.0, cos(a * TAU / 16.0))
		guard.global_position = PATCH + dir * d
		guard.rotation.y = atan2(dir.x, dir.z)
		await physics_frame
		await _stand(PATCH, 30)
		var seen: Dictionary = brain.call("_perceive_player", _player)
		var to: Vector3 = (seen["chest"] as Vector3) - guard.eye_position()
		guard.rotation.y += angle_difference(float(brain.call("_gaze_yaw")), atan2(-to.x, -to.z))   # he looks straight at him
		seen = brain.call("_perceive_player", _player)
		if not (seen["los"] and float(seen["angle_off"]) < 10.0):
			continue
		found = true
		_check(float(seen["sight"]) >= 1.0, "a guard %.1f m off does not see him in the patch (margin %.2f)" % [d, seen["sight"]])
		# the same place on the guard's side, the player one metre aside in the dark
		await _stand(BESIDE)
		var unseen: Dictionary = brain.call("_perceive_player", _player)
		_check(float(unseen["sight"]) < 1.0, "a guard %.1f m off sees him in the dark (margin %.2f)" % [float(unseen["dist"]), unseen["sight"]])
		print("guard (view %.0f m): sure of him within %.1f m beside, %.1f m in the patch; at %.1f m margin %.2f in the patch, %.2f beside" % [view, far_dark, far_lit, d, seen["sight"], unseen["sight"]])
		break
	_check(found, "no clear line from %.1f m to the patch" % d)
	guard.queue_free()

# The bars of the window: points whose chest and head are both in a bar's shadow still count the light on the rest of him.
func _bars(dark: int) -> void:
	var covered := 0
	var saved := 0
	var shadow_at := 0.0
	var x := -77.5
	while x < -74.5:
		if MoonPatches.at(Vector3(x, 1.1, WALK_Z)) == 0.0 and MoonPatches.at(Vector3(x, 1.8, WALK_Z)) == 0.0:
			covered += 1
			if Stealth.moonlight_on(Vector3(x, 0.1, WALK_Z), 1.0, Vector3(x, 1.8, WALK_Z)) > 0.0:
				saved += 1
				shadow_at = x
		x += 0.05
	# stripe widths along the line, at chest height
	var runs := {true: [], false: []}
	var was := false
	var run := 0
	x = -79.0
	while x < -73.0:
		var on := MoonPatches.at(Vector3(x, 1.1, WALK_Z)) > 0.0
		if on != was:
			if run > 0:
				runs[was].append(run * 0.025)
			was = on
			run = 0
		run += 1
		x += 0.025
	print("stripes at chest height (m): lit %s | shadow %s" % [runs[true], (runs[false] as Array).slice(1)])
	print("chest and head in shadow at %d points, the rest of the body still lit at %d" % [covered, saved])
	_check(covered > 0 and saved > 0, "no bar shadow was bridged by the body's width (%d of %d)" % [saved, covered])
	var there := await _stand(Vector3(shadow_at, 0.1, WALK_Z))
	print("standing with chest and head in a bar's shadow at x %.2f: %d (moon %.2f)" % [shadow_at, there, _st.moon])
	_check(there > dark + 3, "a bar's shadow hides him: %d, dark %d" % [there, dark])

# Walking along the window's stripes: the bar never moves faster than the smoothing allows.
func _walk(dark: int, cfg: Dictionary) -> void:
	var limit := float(cfg["moonPatch"]) * float(cfg["moon"]) / float(cfg["moonSmooth"])   # light per second
	var x := WALK_FROM
	await _stand(Vector3(x, 0.1, WALK_Z))
	var before: float = _st.visibility
	var worst := 0.0
	var seen: Array[int] = []
	while x < WALK_TO:
		x += 4.0 / 60.0
		_hold = Vector3(x, 0.1, WALK_Z)
		await _frames(1)
		worst = maxf(worst, absf(_st.visibility - before) * 60.0)
		before = _st.visibility
		seen.append(Sense.level(before))
	var line := []
	for i in range(0, seen.size(), 9):
		line.append(seen[i])
	print("walking across (4 m/s), bar every 0.15 s: %s; fastest change %.0f levels/s (at most %.0f)" % [line, worst * 100.0, limit * 100.0])
	_check(worst <= limit + 0.001, "the bar changed by %.2f/s, at most %.2f/s" % [worst, limit])
	_check(seen.max() > dark * 2, "walking across the patch never raised the bar")

func _crouched() -> void:
	_player.set("_crouch_toggle", true)
	var dark := await _stand(BESIDE)
	var lit := await _stand(PATCH)
	var want := Sense.visibility(float(_st.light), "crouch", 0.0)
	print("crouched: beside %d | patch %d (moon %.2f)" % [dark, lit, _st.moon])
	_check(lit >= dark * 2, "crouched in the patch %d, beside %d" % [lit, dark])
	_check(is_equal_approx(_st.visibility, want), "crouched in the patch is not the plain crouch rule: %.3f vs %.3f" % [_st.visibility, want])
	_player.set("_crouch_toggle", false)

# The brightest moonlight at these heights above the floor at a spot, spread a body's radius like the player's own look.
func _lit_at(spot: Vector3, heights: Array) -> float:
	var r := float(GameData.load_data("player")["PLAYER"]["radius"])
	var most := 0.0
	for y: float in heights:
		for side: Vector3 in [Vector3.ZERO, Vector3(r, 0, 0), Vector3(-r, 0, 0), Vector3(0, 0, r), Vector3(0, 0, -r)]:
			most = maxf(most, MoonPatches.at(spot + side + Vector3.UP * y))
	return most

# Only the boots in the light: about half way between the dark hall and the lit body, standing and crouched.
func _feet_only() -> void:
	var share := float(GameData.load_data("stealth")["LIGHT"]["moonFeet"])
	var spot := Vector3.ZERO
	var x := -79.0
	while x < -73.0 and spot == Vector3.ZERO:
		var z := 37.0
		while z < 39.4 and spot == Vector3.ZERO:
			var p := Vector3(x, 0.1, z)
			if _lit_at(p, [0.65, 1.0, 1.05, 1.7]) == 0.0 and _lit_at(p, [0.15, 0.45]) > 0.7:
				spot = p
			z += 0.1
		x += 0.1
	_check(spot != Vector3.ZERO, "no spot where only the feet are lit")
	var view := float(GameData.load_data("guard_brain")["BRAIN"]["viewDistance"])
	var per := float(GameData.load_data("stealth")["EYE"]["perMetre"]) * float(GameData.load_data("stealth")["EYE"]["refView"])
	for crouched: bool in [false, true]:
		_player.set("_crouch_toggle", crouched)
		var dark := await _stand(BESIDE)
		var body := await _stand(PATCH)
		var feet := await _stand(spot)
		var name := "crouched" if crouched else "standing"
		print("%s: dark %d | only feet lit %d (moon %.2f, at %s) | body lit %d; guard sure within %.1f / %.1f / %.1f m" % [name, dark, feet, _st.moon, spot, body, dark * view / per, feet * view / per, body * view / per])
		_check(feet > dark + 1 and feet < body - 1, "%s, only the feet lit: %d, not between %d and %d" % [name, feet, dark, body])
		_check(is_equal_approx(_st.moon, share * _lit_at(spot, [0.15, 0.45])), "%s: the feet do not count at moonFeet: %.3f" % [name, _st.moon])
	_player.set("_crouch_toggle", false)

# The floor patch is what the player reads: standing on a pale spot the bar must nearly always rise.
func _pale_floor() -> void:
	for stance: Array in [["standing", 1.0, 1.7], ["crouched", 0.65, 1.05]]:
		var lit := 0
		var nothing := 0
		var x := -83.0
		while x < -72.0:
			var z := 36.4
			while z < 40.4:
				var p := Vector3(x, 0.1, z)
				if MoonPatches.at(p) > 0.0:
					lit += 1
					nothing += 1 if Stealth.moonlight_on(p, stance[1], p + Vector3.UP * float(stance[2])) == 0.0 else 0
				z += 0.05
			x += 0.05
		var share := 100.0 * nothing / maxi(1, lit)
		print("%s on the pale floor: no rise at %.1f%% of %d spots" % [stance[0], share, lit])
		_check(lit > 500 and share < 10.0, "%s: the bar stays put on %.1f%% of the pale floor" % [stance[0], share])

# Under the solid roof, outside and in the other halls nothing changes: the numbers are those of the lamps alone.
func _elsewhere() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 582
	var boxes := [Rect2(-70, 41, 25, 3), Rect2(-60, 70, 40, 20), Rect2(-120, 30, 25, 20), Rect2(-30, 30, 20, 15)]
	var same := 0
	var n := 0
	var i := 0
	while n < 50 and i < 400:
		var b: Rect2 = boxes[i % boxes.size()]
		var p := Vector3(b.position.x + rng.randf() * b.size.x, 0.1, b.position.y + rng.randf() * b.size.y)
		i += 1
		if _shaft_at(p):
			continue   # a shaft of moonlight stands here
		await _stand(p, 40)
		if Vector2(_player.global_position.x - p.x, _player.global_position.z - p.z).length() > 0.05:
			continue
		n += 1
		var without := Sense.visibility(Sense.light_level(false, _st.get("_lamps")), "stand", 0.0)
		same += 1 if _st.moon == 0.0 and is_equal_approx(_st.visibility, without) else 0
	print("roof, other halls, outside: %d of %d points exactly as without the moon" % [same, n])
	_check(n == 50 and same == n, "%d of %d points differ" % [n - same, n])

func _shaft_at(p: Vector3) -> bool:
	for x in [-0.4, 0.0, 0.4]:
		for z in [-0.4, 0.0, 0.4]:
			for y in [0.25, 0.55, 0.9, 1.0, 1.1, 1.6, 1.7, 1.8]:
				if MoonPatches.at(p + Vector3(x, y, z)) > 0.0:
					return true
	return false

func _cost() -> void:
	var t := Time.get_ticks_usec()
	for i in 2000:
		_st.call("_moonlight", 1.0)
	print("cost: %.0f us per look, %.1f looks a second" % [(Time.get_ticks_usec() - t) / 2000.0, 1.0 / float(GameData.load_data("stealth")["LIGHT"]["updateEvery"])])
