# How awake depot 6 is (#1131): one hidden meter for the whole crew and three levels, 1 calm, 2 wary, 3 searching. A child
# "Alertness" of Depot6Guards, so it dies with the place and every raid starts at zero. Only the host counts (`thinking`);
# a guest's node only shows the level the host sends (apply_remote). Nothing on the HUD says the level: the world does.
# A level change shows at once (lamps: group "waking_lamps"; signal level_changed); what it does to the guards follows
# `effectDelay` seconds later, so the player reads the sign first. Numbers: data/depot6/alertness.json.
# Later callers (#1106 shot, #1109 worker): raise_to(level, pos) and trace(points, pos).
# Test: test/depot6_alertness_test.gd drives tick(dt) by hand.
class_name Depot6Alertness
extends Node

signal level_changed(level: int, instant: bool)

const GameData := preload("res://scripts/game_data.gd")
const LAMPS := "waking_lamps"
const SCRAP := "scrap_watch"   # told what left its place (pickup_item.gd, cable_run.gd)
const EPS := 0.001   # the meter is a sum of small float steps

var guards: Depot6Guards
var thinking := false        # the host (and single-player), with brains to listen to
var cfg: Dictionary
var level := 1
var applied := 1             # the level whose effects the guards have now (lags `level` by effectDelay)
var meter := 0.0             # 0..100
var last_trace := Vector3.INF
var quiet := 0.0             # seconds since the last trace

var _apply_in := 0.0
var _cool := {}              # "check|brain id" / "chase|brain id" -> seconds before it scores again
var _events: Array = []      # [brain, "check" | "chase"] since the last tick
var _gaps := {}              # "place|spot" -> {pos, kg}: taken, nobody has noticed yet
var _noticed := {}           # "place|spot" -> true: one of them has, the crew knows
var _scan_in := 0.0
var _own := {}               # brain -> the round he had before he was sent searching
var _want := {}              # brain -> the round he takes as soon as he is free
var _rng := RandomNumberGenerator.new()
var sound: Depot6AlertSound
var _mutter_in := 0.0
var _answer_in := 0.0        # seconds before a second man answers the call
var _caller: GuardBrain

static func create(guards_: Depot6Guards, thinking_: bool) -> Depot6Alertness:
	var a := Depot6Alertness.new()
	a.name = "Alertness"
	a.guards = guards_
	a.thinking = thinking_
	return a

func _ready() -> void:
	cfg = GameData.load_data("depot6/alertness")
	_rng.randomize()
	sound = Depot6AlertSound.create(cfg["sounds"])
	add_child(sound)
	set_physics_process(thinking)
	set_process_unhandled_input(thinking and (OS.is_debug_build() or OS.has_feature("playtest")))
	if not thinking:
		return
	add_to_group(SCRAP)
	for b in guards.brains:
		b.state_changed.connect(_on_state.bind(b))
		b.watch_hear_cap = float(cfg["caps"]["hear"])
		b.watch_view_cap = float(cfg["caps"]["view"])

func _physics_process(dt: float) -> void:
	tick(dt)

func tick(dt: float) -> void:
	if not thinking:
		return
	for key in _cool.keys():
		_cool[key] = float(_cool[key]) - dt
		if float(_cool[key]) <= 0.0:
			_cool.erase(key)
	_tick_events()
	# A chase that still runs is not "no new trace".
	quiet = 0.0 if _men().any(func(b: GuardBrain) -> bool: return b.state == "chase") else quiet + dt
	_tick_time(dt)
	_tick_gaps(dt)
	if level == 3 and quiet >= float(cfg["calm"]["quietSeconds"]) - EPS:
		meter = float(cfg["calm"]["meterAfter"])
		_set_level(2)
	if _apply_in > 0.0:
		_apply_in -= dt
		if _apply_in <= EPS:
			_apply_effects()
	_tick_routes()
	_tick_talk(dt)

# ---- the meter -------------------------------------------------------------------------------------------------

## Something a guard noticed: points on the meter, and `pos` is now the last trace of an intruder.
func trace(points: float, pos: Vector3) -> void:
	if not thinking:
		return
	meter = minf(100.0, meter + points)
	last_trace = pos
	quiet = 0.0
	_relevel()

## At least this level at once (a shot fired, #1106).
func raise_to(to: int, pos: Vector3) -> void:
	trace(maxf(0.0, _threshold(to) - meter), pos)

func _threshold(of: int) -> float:
	return 0.0 if of <= 1 else float(cfg["levels"]["two" if of == 2 else "three"])

func _tick_time(dt: float) -> void:
	var cap := float(cfg["time"]["cap"])
	if meter >= cap:
		return
	meter = minf(cap, meter + float(cfg["time"]["perMinute"]) * dt / 60.0)
	_relevel()

# Levels only go up here; the one way down is 3 -> 2 after a long quiet (tick).
func _relevel() -> void:
	var want := 3 if meter >= _threshold(3) - EPS else (2 if meter >= _threshold(2) - EPS else 1)
	if want > level:
		_set_level(want)

# Only noted here: the brain fills in where he is going right after the state changes.
func _on_state(_old: String, now: String, b: GuardBrain) -> void:
	if now == "check" or now == "chase":
		_events.append([b, now])

# The brains still there (a test may take the guards away and keep the place).
func _men() -> Array:
	return guards.brains.filter(func(b: Variant) -> bool: return is_instance_valid(b))

func _tick_events() -> void:
	for e: Array in _events:
		if not is_instance_valid(e[0]):
			continue
		var b: GuardBrain = e[0]
		var kind: String = e[1]
		var key := "%s|%d" % [kind, b.get_instance_id()]
		var points := 0.0
		if not _cool.has(key):
			points = float(cfg["points"][kind])
			_cool[key] = float(cfg["points"]["cooldown"])
		trace(points, b._check_pos if kind == "check" else b._last_seen_pos)
	_events.clear()

# ---- missing scrap ---------------------------------------------------------------------------------------------

## Something that was lying in the depot has been taken (not a thing a player had thrown down). Told twice, counted once.
func scrap_taken(key: String, pos: Vector3, kg: float) -> void:
	if thinking and not _noticed.has(key):
		_gaps[key] = {"pos": pos, "kg": kg}

## It lies there again (a joint raid gave it back, net_loot.gd).
func scrap_back(key: String) -> void:
	_gaps.erase(key)
	_noticed.erase(key)

func gap_points(kg: float) -> float:
	var p: Dictionary = cfg["points"]
	return lerpf(float(p["gapMin"]), float(p["gapMax"]), clampf(inverse_lerp(float(p["gapMinKg"]), float(p["gapMaxKg"]), kg), 0.0, 1.0))

# One empty place per man per look: he stops at it.
func _tick_gaps(dt: float) -> void:
	_scan_in -= dt
	if _gaps.is_empty() or _scan_in > 0.0:
		return
	var c: Dictionary = cfg["gaps"]
	_scan_in = float(c["scanEvery"])
	for b: GuardBrain in _men():
		if not b.can_miss_things():
			continue
		for key: String in _gaps:
			var pos: Vector3 = _gaps[key]["pos"]
			if not b.sees_spot(pos, float(c["noticeRange"]) * b.view_scale, float(c["coneShare"]), float(c["sameFloor"]), float(c["rayShort"])):
				continue
			var kg: float = _gaps[key]["kg"]
			_gaps.erase(key)
			_noticed[key] = true
			b.gawk(pos, float(c["lookSeconds"]))
			_say(b, "gap")
			trace(gap_points(kg), pos)
			break

# A line of data/guards.json GUARD_LINES over his head (a guest gets it too, GuardDuo.LINE_KEYS).
func _say(b: GuardBrain, key: String) -> void:
	var all: Array = (GameData.load_data("guards")["GUARD_LINES"] as Dictionary)[key]
	var n := _rng.randi_range(0, all.size() - 1)
	b.say_line(all[n], GuardDuo.LINE_KEYS.find(key), n)

# ---- searching rounds ------------------------------------------------------------------------------------------

# The two round-leaders nearest to the last trace get the two rounds nearest to it; the rest keep theirs.
func _plan_routes() -> void:
	if not last_trace.is_finite():
		return
	var at := Vector2(last_trace.x, last_trace.z)
	var men: Array = _men().filter(func(b: GuardBrain) -> bool: return not b.guard.follower)
	men.sort_custom(func(a: GuardBrain, b: GuardBrain) -> bool:
		return Vector2(a.guard.global_position.x, a.guard.global_position.z).distance_to(at) < Vector2(b.guard.global_position.x, b.guard.global_position.z).distance_to(at))
	men = men.slice(0, int(cfg["routes"]["searchers"]))
	var rounds: Array = []
	for poi: Dictionary in GameData.load_data("depot6/guards").get("pois", []):
		var route := GuardPatrol.parse_route(poi["route"])
		var near := INF
		for p: Dictionary in route:
			near = minf(near, Vector2(p["pos"].x, p["pos"].z).distance_to(at))
		rounds.append([near, route])
	rounds.sort_custom(func(a: Array, b: Array) -> bool: return a[0] < b[0])
	rounds = rounds.slice(0, men.size())
	# A man who is on one of them already stays on it.
	for i in rounds.size():
		for j in men.size():
			if j != i and _same_round((men[j] as GuardBrain).guard.route, rounds[i][1]):
				var swap: GuardBrain = men[j]
				men[j] = men[i]
				men[i] = swap
	for i in rounds.size():
		var b: GuardBrain = men[i]
		if not _own.has(b):
			_own[b] = b.guard.route
		_want[b] = rounds[i][1]

func _restore_routes() -> void:
	for b: Variant in _own:
		if is_instance_valid(b):
			_want[b] = _own[b]

static func _same_round(a: Array, b: Array) -> bool:
	return a.size() == b.size() and not a.is_empty() and a[0]["pos"] == b[0]["pos"]

# A man takes his new round once he is on a round at all; until then he finishes what he is at.
func _tick_routes() -> void:
	for b: Variant in _want.keys():
		if not is_instance_valid(b):
			_want.erase(b)
			continue
		if not (b.state in ["patrol", "return"]) or b.gawk_left > 0.0:
			continue
		var route: Array = _want[b]
		_want.erase(b)
		if not _same_round(b.guard.route, route):
			b.guard.route = route
			b.guard.resume_route(true)   # to the nearest point of it, on foot
			if applied == 3:
				b.guard.hurry(float(cfg["routes"]["hurrySpeed"]))   # at a stroll the far man would arrive after they had given up
			for d in guards.duos:
				if is_instance_valid(d) and d.young == b:
					d.waiting = false
		if _own.has(b) and _same_round(_own[b], route) and applied < 3:
			_own.erase(b)

# ---- the level -------------------------------------------------------------------------------------------------

func _set_level(to: int) -> void:
	var rose := to > level
	_apply_in = float(cfg["effectDelay"])
	_show(to, false)
	_answer_in = 0.0
	if rose:
		_speak()
	var net := NetGuards.shared(guards)
	if net != null:
		net.alert_changed(level)

## A guest: the host's level. `instant` = I have just come in: the lamps are as they are, no sound.
func apply_remote(to: int, instant: bool) -> void:
	if thinking or to < 1 or to > 3:
		return
	_show(to, instant)

# The part every player's machine does, at once: `instant` = he has just arrived, nothing "happens".
func _show(to: int, instant: bool) -> void:
	var rose := to > level
	level = to
	level_changed.emit(level, instant)
	get_tree().call_group(LAMPS, "wake", level, instant)
	if rose and not instant:
		sound.play(level, _listener())

# Where this machine's player hears from.
func _listener() -> Vector3:
	var camera := get_viewport().get_camera_3d()
	if camera != null:
		return camera.global_position
	var p := get_tree().get_first_node_in_group("player") as Node3D
	return p.global_position if p != null else Vector3.ZERO

# The part only the host's guards feel, a few seconds after the sign.
func _apply_effects() -> void:
	_apply_in = 0.0
	applied = level
	var e: Dictionary = cfg["effects"][str(applied)]
	for b: GuardBrain in _men():
		b.watch_hear = float(e["hear"])
		b.watch_view = float(e["view"])
		b.watch_chase = float(e["chase"])
		b.guard.set_pace(float(e["pace"]))
	for d: Variant in guards.duos:
		if is_instance_valid(d):
			d.smoke_gap = float(e["smokeGap"])
			d.smoke_ban = not bool(e["smoke"])
			d.hushed = applied >= 2
	if applied == 3:
		_plan_routes()
	else:
		_restore_routes()

# ---- what they say ---------------------------------------------------------------------------------------------

# `looking` = also those who have just stopped to look round.
func _calm_men(looking := false) -> Array:
	return _men().filter(func(b: GuardBrain) -> bool: return b.state in ["patrol", "return"] and (looking or b.gawk_left <= 0.0))

# With the sign: everybody calm mutters (wary), or one calls out and another answers (searching).
func _speak() -> void:
	var men := _calm_men(true)
	for b: GuardBrain in men:   # seen from afar: every torch stops and swings round
		b.look_round(float(cfg["lines"]["lookRound"]), 1.0 if _rng.randf() < 0.5 else -1.0)
	_mutter_in = _between(cfg["lines"]["mutterEvery"])
	if level == 2:
		for b: GuardBrain in men:
			_say(b, "wary")
	elif level == 3 and not men.is_empty():
		_caller = men[_rng.randi_range(0, men.size() - 1)]
		_say(_caller, "callOut")
		_answer_in = float(cfg["lines"]["answerAfter"])

func _tick_talk(dt: float) -> void:
	if _answer_in > 0.0:
		_answer_in -= dt
		if _answer_in <= EPS and is_instance_valid(_caller):
			# The man farthest from the caller: it has to carry.
			var far: GuardBrain = null
			for b: GuardBrain in _calm_men(true):
				if b != _caller and (far == null or b.guard.global_position.distance_to(_caller.guard.global_position) > far.guard.global_position.distance_to(_caller.guard.global_position)):
					far = b
			if far != null:
				_say(far, "callBack")
	if level != 2:
		return
	_mutter_in -= dt
	if _mutter_in <= 0.0:
		_mutter_in = _between(cfg["lines"]["mutterEvery"])
		var men := _calm_men()
		if not men.is_empty():
			_say(men[_rng.randi_range(0, men.size() - 1)], "wary")

func _between(r: Array) -> float:
	return _rng.randf_range(float(r[0]), float(r[1]))

# ---- debug -----------------------------------------------------------------------------------------------------

# Debug builds and the build of a pull request (export feature "playtest", .github/workflows/godot.yml), host: F3 puts the
# depot on the next level (1 2 3 1) and says so on the screen. Never in the released game.
func _unhandled_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k != null and k.pressed and not k.echo and k.physical_keycode == KEY_F3:
		force_level(level % 3 + 1)
		print("ALERT level %d, meter %.0f" % [level, meter])
		var places := get_node_or_null("/root/Places")
		if places != null:
			places.show_note("TEST: czujność %d z 3" % level, 3.0)

## Debug and tests: jump to a level, also back down.
func force_level(to: int) -> void:
	if not thinking:
		return
	meter = _threshold(to)
	quiet = 0.0
	if not last_trace.is_finite():
		var p := get_tree().get_first_node_in_group("player") as Node3D
		if p != null:
			last_trace = p.global_position
	if to != level:
		_set_level(to)
