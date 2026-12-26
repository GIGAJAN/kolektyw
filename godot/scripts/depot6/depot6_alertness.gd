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

static func create(guards_: Depot6Guards, thinking_: bool) -> Depot6Alertness:
	var a := Depot6Alertness.new()
	a.name = "Alertness"
	a.guards = guards_
	a.thinking = thinking_
	return a

func _ready() -> void:
	cfg = GameData.load_data("depot6/alertness")
	set_physics_process(thinking)
	set_process_unhandled_input(thinking and OS.is_debug_build())
	if not thinking:
		return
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
	quiet = 0.0 if guards.brains.any(func(b: GuardBrain) -> bool: return b.state == "chase") else quiet + dt
	_tick_time(dt)
	if level == 3 and quiet >= float(cfg["calm"]["quietSeconds"]) - EPS:
		meter = float(cfg["calm"]["meterAfter"])
		_set_level(2)
	if _apply_in > 0.0:
		_apply_in -= dt
		if _apply_in <= EPS:
			_apply_effects()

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

func _tick_events() -> void:
	for e: Array in _events:
		var b: GuardBrain = e[0]
		var kind: String = e[1]
		var key := "%s|%d" % [kind, b.get_instance_id()]
		var points := 0.0
		if not _cool.has(key):
			points = float(cfg["points"][kind])
			_cool[key] = float(cfg["points"]["cooldown"])
		trace(points, b._check_pos if kind == "check" else b._last_seen_pos)
	_events.clear()

# ---- the level -------------------------------------------------------------------------------------------------

func _set_level(to: int) -> void:
	_apply_in = float(cfg["effectDelay"])
	_show(to, false)

# The part every player's machine does, at once: `instant` = he has just arrived, nothing "happens".
func _show(to: int, instant: bool) -> void:
	level = to
	level_changed.emit(level, instant)
	get_tree().call_group(LAMPS, "wake", level, instant)

# The part only the host's guards feel, a few seconds after the sign.
func _apply_effects() -> void:
	_apply_in = 0.0
	applied = level
	var e: Dictionary = cfg["effects"][str(applied)]
	for b in guards.brains:
		b.watch_hear = float(e["hear"])
		b.watch_view = float(e["view"])
		b.watch_chase = float(e["chase"])
	for d in guards.duos:
		d.smoke_gap = float(e["smokeGap"])
		d.smoke_ban = not bool(e["smoke"])
		d.hushed = applied >= 2

# ---- debug -----------------------------------------------------------------------------------------------------

# Debug builds, host: F3 puts the depot on the next level (1 2 3 1) and prints the meter.
func _unhandled_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k != null and k.pressed and not k.echo and k.physical_keycode == KEY_F3:
		force_level(level % 3 + 1)
		print("ALERT level %d, meter %.0f" % [level, meter])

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
