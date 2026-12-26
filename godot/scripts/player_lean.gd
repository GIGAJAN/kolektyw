# Leaning for the player: Alt + A / D peeks round a corner, Alt + W leans forward (crouched it also rises a bit, to look over a crate).
# The roll and the easing follow Thief Controller's _lean (MIT, Copyright (c) 2020 Alex Nagel, see godot/THIRD_PARTY.md); the
# numbers, the diagonal rule and the crouched rise are our JS game's (src/raid/playerControls.js). The head never goes into a
# wall: a small sphere is swept from the eye to the leaned head and the lean stops where it hits (the JS only halved it).
extends RefCounted

const WORLD_MASK := WorldLayers.BODY

var offset := Vector3.ZERO   # head position change, in the body's own frame (x right, y up, -z forward)
var roll := 0.0              # radians for the head (z axis); lean right = negative

var _side := 0.0             # eased -1..1
var _fwd := 0.0              # eased 0..1
var _distance: float
var _roll_deg: float
var _up: float
var _ease: float
var _ease_in: float
var _since := 0.0      # seconds since the wanted lean last changed
var _want := Vector2.ZERO
var _eye_stand: float
var _head_radius: float
var _sphere := SphereShape3D.new()

func _init(cfg: Dictionary) -> void:
	_distance = float(cfg["leanDistance"])
	_roll_deg = float(cfg["leanRollDeg"])
	_up = float(cfg["leanUp"])
	_ease = float(cfg["leanEase"])
	_ease_in = float(cfg["leanEaseIn"])
	_eye_stand = float(cfg["eyeHeight"])
	_head_radius = float(cfg["leanHeadRadius"])
	_sphere.radius = _head_radius

func is_leaning() -> bool:
	return absf(_side) > 0.02 or _fwd > 0.02

# want_side -1..1 (A / D), want_fwd 0..1 (W), both 0 when not leaning. `eye` = current eye height above the feet.
func update(body: CharacterBody3D, delta: float, want_side: float, want_fwd: float, eye: float, crouched: bool) -> void:
	if Vector2(want_side, want_fwd) != _want:
		_want = Vector2(want_side, want_fwd)
		_since = 0.0
	_since += delta
	# The head starts off gently: the rate grows from nothing over the first moment (#1084).
	var k := 1.0 - exp(-_ease * delta * minf(1.0, _since / maxf(_ease_in, 0.001)))
	_side = lerpf(_side, want_side, k)
	_fwd = lerpf(_fwd, want_fwd, k)
	var len := Vector2(_side, _fwd).length()
	var norm := 1.0 / len if len > 1.0 else 1.0  # a diagonal lean is no longer than a straight one
	var s := _side * norm
	var f := _fwd * norm
	var want := Vector3(s * _distance, 0.0, -f * _distance)
	if crouched:
		want.y = f * maxf(0.0, minf(_up, _eye_stand - eye))  # never above the standing eye
	offset = _clip(body, want, eye)
	roll = deg_to_rad(-s * _roll_deg)

# Sweep the head sphere from the unleaned eye towards the leaned one; stop where it would touch something.
func _clip(body: CharacterBody3D, want: Vector3, eye: float) -> Vector3:
	if want.length_squared() < 1e-6:
		return want
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _sphere
	q.transform = Transform3D(Basis.IDENTITY, body.global_position + Vector3.UP * eye)
	q.motion = body.global_transform.basis * want
	q.collision_mask = WORLD_MASK
	q.exclude = [body.get_rid()]
	var res := body.get_world_3d().direct_space_state.cast_motion(q)
	if res.size() < 2:
		return want
	return want * float(res[0])
