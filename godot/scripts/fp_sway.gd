# How the first-person hands move with you (#837): a lying figure of eight in step with the footsteps you hear, larger when running, almost
# none crouched; a slow breath when standing; a lean into a step sideways; a turn of the view leaves them a little behind; and at a wall
# they are drawn in and lowered. Only what you see: nothing here is read by the guards, sent to friends or moves the camera.
# fp_arms.gd owns it, feeds it (tick: every physics tick, frame: every drawn frame) and lays move() over both hands.
# Numbers: data/player.json HANDS.sway and HANDS.wallPose. Test: test/fp_sway_test.gd.
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const LATE := 1.1               # radians: up and down comes after sideways, so the path is an eight and not an arc
const NOD_LATE := 0.9           # the torch's nose nods after its fist

var cfg: Dictionary = GameData.load_data("player")["HANDS"]["sway"]
var wall_cfg: Dictionary = GameData.load_data("player")["HANDS"]["wallPose"]
var phase := 0.0                # steps walked, for the picture (a whole number = a foot comes down)
var wall := 0.0                 # 0 free .. 1 drawn in
var turned := Vector2.ZERO      # what the hand is turned by, degrees (x left, y up), without the wall: the light follows a share of it
var _steps := 0                 # footfalls so far
var _last := 0.0                # the player's step_progress() at the last tick
var _want_move := Vector3.ZERO  # how far it may go now, eased into _far_*
var _want_deg := Vector3.ZERO
var _want_side := 0.0
var _far_move := Vector3.ZERO
var _far_deg := Vector3.ZERO
var _side := 0.0
var _behind := Vector2.ZERO     # degrees (x left, y up) the hand is behind the view
var _swing := Vector2.ZERO      # the same as shown: with the multipliers
var _view := Vector2.INF        # where you looked in the last frame
var _near := 0.0                # 0..1 how near the wall is, without the band
var _held := 0.0
var _move := Vector3.ZERO       # this frame, metres
var _roll := 0.0
var _breath := Vector3.ZERO
var _time := 0.0

static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

## Every physics tick, from the real player.
func tick(player: CharacterBody3D) -> void:
	var p: float = player.step_progress()
	if p < _last and p < 0.05:
		_steps += 1             # the footstep has just sounded
	_last = p
	var st: Dictionary = player.stealth_state()
	var pace: Dictionary = GameData.load_data("player")["PLAYER"]
	var speed: float = st["speed"]
	var walking := float(pace["walkSpeed"])
	var on_foot: bool = st["on_floor"] and not (st["slide"] or st["ledge"] or st["climbing"])
	if not on_foot or speed < 0.3:
		_want_move = Vector3.ZERO
		_want_deg = Vector3.ZERO
		_want_side = 0.0
		return
	var much := minf(speed / walking, 1.0) * (float(cfg["crouched"]) if st["crouched"] else 1.0)
	var run := 0.0 if st["crouched"] else clampf(inverse_lerp(walking, float(pace["runSpeed"]), speed), 0.0, 1.0)
	_want_move = _v(cfg["walk"]["move"]).lerp(_v(cfg["run"]["move"]), run) * much
	_want_deg = _v(cfg["walk"]["deg"]).lerp(_v(cfg["run"]["deg"]), run) * much
	_want_side = clampf((player.global_basis.inverse() * player.velocity).x / walking, -1.0, 1.0) * (0.5 if st["crouched"] else 1.0)

## player.gd's sweep ahead: 0 = nothing within armsWallDist, 1 = touching. The one ray (a sphere) there is.
func set_near(pull: float, reach: float, radius: float) -> void:
	var metres := radius + reach * (1.0 - pull)
	_near = 0.0 if pull <= 0.0 else clampf(inverse_lerp(float(wall_cfg["from"]), float(wall_cfg["full"]), metres), 0.0, 1.0)

## Every drawn frame. `view`: where you look (yaw, pitch in radians); `scale`: the head bob comfort setting; `hurt`: 0..1 the arms tremble.
func frame(delta: float, view: Vector2, scale: float, hurt: float) -> void:
	var all := float(cfg["sway"]) * scale * lerpf(1.0, float(cfg["hurt"]), hurt)
	var ease_in := 1.0 - exp(-3.0 / float(cfg["easeSeconds"]) * delta)
	_far_move = _far_move.lerp(_want_move, ease_in)
	_far_deg = _far_deg.lerp(_want_deg, ease_in)
	_side = lerpf(_side, _want_side, ease_in)
	# Only ever onwards: starting to run makes the step longer, which would take it back.
	phase += maxf(0.0, float(_steps) + _last - phase) * (1.0 - exp(-float(cfg["followSteps"]) * delta)) if _want_move != Vector3.ZERO else 0.0
	var a := phase * PI
	var eight := Vector3(sin(a), -cos(2.0 * a - LATE), sin(a - LATE))   # low just after a foot comes down
	var turn: Dictionary = cfg["turn"]
	if _view != Vector2.INF:
		_behind -= Vector2(angle_difference(_view.x, view.x), view.y - _view.y) * (180.0 / PI) * float(turn["share"])
	_view = view
	_behind = (_behind * exp(-float(turn["back"]) * delta)).limit_length(float(turn["maxDeg"]))
	_swing = _behind * all
	_move = (Vector3(eight.x * _far_move.x - _side * float(cfg["strafe"]["trail"]), eight.y * _far_move.y, -eight.z * _far_move.z)) * all
	turned = Vector2(-sin(a - LATE) * _far_deg.y, -cos(2.0 * a - LATE - NOD_LATE) * _far_deg.x) * all + _swing
	_roll = (sin(a - NOD_LATE) * _far_deg.z + _side * float(cfg["strafe"]["rollDeg"])) * all
	_time += delta
	var air: Array = cfg["breath"]
	_breath = Vector3(sin(_time * 0.9) * float(air[0]), sin(_time * 1.6) * float(air[1]), 0.0) * (1.0 - hurt)
	# The band: the wall has to come nearer or go farther by that much before the hand follows; at both ends it is all the way.
	var band := float(wall_cfg["band"])
	_held = clampf(_held, _near - band, _near + band)
	var to := smoothstep(0.0, 1.0, clampf(inverse_lerp(band, 1.0 - band, _held), 0.0, 1.0))
	wall = lerpf(wall, to, 1.0 - exp(-float(wall_cfg["ease"]) * delta))

## Other hands have taken over: nothing of the old step or turn is left when these come back.
func still() -> void:
	_want_move = Vector3.ZERO
	_want_deg = Vector3.ZERO
	_want_side = 0.0
	_far_move = Vector3.ZERO
	_far_deg = Vector3.ZERO
	_side = 0.0
	_behind = Vector2.ZERO
	_swing = Vector2.ZERO
	_view = Vector2.INF
	turned = Vector2.ZERO

## What a hand is moved by, in view, turning about its `fist`. `side`: 1 the right hand, -1 the left.
func move(fist: Vector3, side := 1.0) -> Transform3D:
	var share := 1.0 if side > 0.0 else float(cfg["left"])
	var w := wall * clampf(inverse_lerp(float(wall_cfg["nearest"]), float(wall_cfg["keepFrom"]), -fist.z), 0.0, 1.0)
	var to := fist + _move * share + _breath + Vector3(-side * float(wall_cfg["in"]), -float(wall_cfg["down"]), float(wall_cfg["back"])) * w
	var roll := deg_to_rad(_roll * share + side * float(wall_cfg["elbowDeg"]) * w)
	var b := Basis(Vector3.UP, deg_to_rad(turned.x * share)) * Basis(Vector3.RIGHT, deg_to_rad(turned.y * share - float(wall_cfg["nodDeg"]) * w)) * Basis(Vector3.FORWARD, roll)
	# left behind by a turn: the whole hand, about the eyes
	var swing := Basis(Vector3.UP, deg_to_rad(_swing.x * share)) * Basis(Vector3.RIGHT, deg_to_rad(_swing.y * share))
	return Transform3D(b, swing * to - b * fist)
