# The OKT railway guard as a model you can drop anywhere (#534): body, torch with a real SpotLight3D, and
# poses as code. No movement, no navigation, no AI: a future brain calls only the API below.
#   play(state)          idle | walk | run | look_around | crouch_look | shine_torch | cuff | stagger | smoke
#   set_torch(on)        beam and lens glow on / off
#   look_at_point(p)     head (and the torch beam) follow a world point; the body does not turn. clear_look() lets go
#   get_state()          the current state name;  speed_scale  scales the walk / run cycle
#
# FORWARD IS -Z (Godot's forward), so Node3D.look_at() and basis.z conventions work on him. The model itself
# is ported from the JS game, where the face looks along +Z, and is built inside `Model`, turned 180 degrees
# about Y once. The beam light is turned the same way, so it shines out of the lens in front of him.
#
# Hierarchy:  RailwayGuard -> Model (180 deg) -> body (bob, sway) -> legs / upper (hip bend) -> trunk -> arms, head
class_name RailwayGuard
extends Node3D

const GameData := preload("res://scripts/game_data.gd")

@export var variant := "kaban"
@export var speed_scale := 1.0   # how fast the walk / run cycle goes (1 = a normal patrol walk)

var _cfg: Dictionary
var _v: Dictionary
var _parts := {}
var _state := "idle"
var _w := {}          # the blended pose weights (see guard_pose.gd)
var _goal := {}       # the weights the state wants
var _phase := 0.0
var _t := randf() * 6.28   # sway time; random so a row of guards doesn't sway in step
var _torch_on := true
var _look_on := false
var _look_point := Vector3.ZERO
var _look_w := 0.0
var _beam_home := Basis()
var _built := false
var _draw_end := 0.0   # set_draw_range(); 0 = drawn at any distance (the viewer)
var _draw_margin := 0.0
var _smoke: GuardSmoke   # the papirosa and its smoke; null until he first lights one

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # posed in _process; the walker above is interpolated (#701)
	_cfg = GameData.load_data("guard_model")
	build(variant)

## (Re)builds the model as the given variant: kaban, suchar, kapiszon or musor. Unknown names give kaban.
func build(variant_name: String) -> void:
	var old := get_node_or_null("Model")
	if old != null:
		remove_child(old)
		old.queue_free()
	if _cfg.is_empty():
		_cfg = GameData.load_data("guard_model")
	_v = GuardVariants.get_variant(variant_name)
	variant = _v.name
	var model := Node3D.new()
	model.name = "Model"
	model.rotation.y = PI   # the JS model faces +Z; the guard faces -Z
	add_child(model)
	_parts = GuardBody.build(model, _v, _cfg.beam)
	_beam_home = (_parts.beam as Node3D).basis
	_goal = GuardPose.target_weights(_state)
	_w = _goal.duplicate()
	_built = true
	_smoke = null   # the old one went with the old model
	_show_smoke()
	_apply_draw_range()   # a rebuild makes new meshes
	set_torch(_torch_on)
	_apply()

# --- API ------------------------------------------------------------------------------------------------

func play(state: String) -> void:
	if not GuardPose.STATE_WEIGHTS.has(state):
		push_warning("RailwayGuard: unknown state '%s', keeping '%s'" % [state, _state])
		return
	_state = state
	_goal = GuardPose.target_weights(state)
	if _built:
		_show_smoke()
		_show_torch()

func get_state() -> String:
	return _state

func set_torch(on: bool) -> void:
	_torch_on = on
	if _built:
		_show_torch()

# He switches the torch off for a smoke. Only the picture: is_torch_on() still says what the brain asked for, and the beam
# is back the moment he does anything else.
func _show_torch() -> void:
	var on := _torch_on and _state != "smoke"
	(_parts.beam as SpotLight3D).visible = on
	(_parts.lens_mat as StandardMaterial3D).albedo_color = Palette.GUARD_LENS if on else Palette.GUARD_LENS_OFF

func _show_smoke() -> void:
	var on := _state == "smoke"
	if _smoke == null:
		if not on:
			return
		_smoke = GuardSmoke.new(get_node("Model") as Node3D, _parts.head, _v, _cfg.smoke)
		_smoke.set_draw_range(_draw_end, _draw_margin)
	_smoke.set_on(on)

func is_torch_on() -> bool:
	return _torch_on

## The head turns toward a world point (yaw up to ~70 degrees, pitch up to ~35) and the torch beam aims at it.
## The body stays as it is: turning the whole guard is the brain's job.
func look_at_point(p: Vector3) -> void:
	_look_on = true
	_look_point = p

func clear_look() -> void:
	_look_on = false

## The world point he is looking at, or null (net_guards.gd sends it to the guests).
func look_target() -> Variant:
	return _look_point if _look_on else null

## Not drawn beyond `end` metres (+ margin); the torch beam fades out over the margin instead of snapping off.
func set_draw_range(end: float, margin: float) -> void:
	_draw_end = end
	_draw_margin = margin
	if _built:
		_apply_draw_range()

func _apply_draw_range() -> void:
	GuardGfx.set_draw_range(self, _draw_end, _draw_margin)
	if _smoke != null:
		_smoke.set_draw_range(_draw_end, _draw_margin)
	var beam := _parts.beam as SpotLight3D
	beam.distance_fade_enabled = _draw_end > 0.0
	beam.distance_fade_begin = _draw_end
	beam.distance_fade_length = _draw_margin

## Where the beam comes out of the lens, in world space.
func lens_position() -> Vector3:
	return (_parts.beam as Node3D).global_position

## Eye height above the guard's feet, for line-of-sight checks later.
func eye_height() -> float:
	return float(_v.headY)

# --- animation ---------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	advance(delta)

## One animation step. _process calls it every frame; tests call it with a fixed step.
func advance(dt: float) -> void:
	if not _built:
		return
	var anim: Dictionary = _cfg.anim
	_t += dt
	var rate: float = anim.blend_rate_cuff if _state == "cuff" else anim.blend_rate
	var a := 1.0 - exp(-rate * dt)
	for k in GuardPose.WEIGHTS:
		_w[k] = lerpf(float(_w[k]), float(_goal[k]), a)
	_look_w = lerpf(_look_w, 1.0 if _look_on else 0.0, 1.0 - exp(-float(anim.look_blend_rate) * dt))
	# The cycle runs as fast as the gait weight lets it, so a stop or a start has no jerk.
	var cycle: float = lerpf(float(anim.walk_phase_rate), float(anim.run_phase_rate), float(_w.run))
	_phase += dt * cycle * float(_w.gait) * speed_scale
	_apply()
	_aim_beam(dt)
	if _smoke != null:
		_smoke.advance(dt)

func _rot(n: Node3D, x: float, y: float, z: float) -> void:
	# Same Euler order as three.js (XYZ), so the angles read the way they did in the JS game.
	n.basis = Basis.from_euler(Vector3(x, y, z), EULER_ORDER_XYZ)

func _apply() -> void:
	var o := GuardPose.compute(_w, _phase, _t, _v)
	var body := _parts.body as Node3D
	body.position.y = o.body_y
	_rot(body, o.body_x, 0.0, o.body_z)
	_rot(_parts.upper, o.upper_x, o.upper_y, 0.0)
	_rot(_parts.legL, o.legL_x, 0.0, 0.0)
	_rot(_parts.legR, o.legR_x, 0.0, 0.0)
	_rot(_parts.kneeL, o.kneeL, 0.0, 0.0)
	_rot(_parts.kneeR, o.kneeR, 0.0, 0.0)
	_rot(_parts.footL, o.footL, 0.0, 0.0)
	_rot(_parts.footR, o.footR, 0.0, 0.0)
	_rot(_parts.armL, o.armL_x, 0.0, o.armL_z)
	_rot(_parts.armR, o.armR_x, 0.0, o.armR_z)
	# A shortened arm reads as a bent one (no elbow); the fist and what is in it keep their size.
	var arm_len: float = o.armR_len
	(_parts.armR as Node3D).scale = Vector3(1.0, arm_len, 1.0)
	(_parts.handR as Node3D).scale = Vector3(1.0, 1.0 / arm_len, 1.0)
	_rot(_parts.torch, o.torch_tilt, 0.0, 0.0)
	var hx: float = o.head_x
	var hy: float = o.head_y
	if _look_w > 0.001:
		var look := _head_look(o)
		hx = lerpf(hx, look.x, _look_w)
		hy = lerpf(hy, look.y, _look_w)
	if _smoke != null:
		hx -= _smoke.head_lift() * float(_w.smoke)   # chin up on the drag
	_rot(_parts.head, hx, hy, o.head_z)
	# Cuffing: the cuffs come out into the right hand, the baton and the belt pair are out of the way.
	var cuffing := float(_w.cuff) > 0.35
	(_parts.handCuffs as Node3D).visible = cuffing
	(_parts.baton as Node3D).visible = not cuffing and float(_w.stagger) <= 0.35   # that hand is on his head
	if _parts.has("hipCuffs"):
		(_parts.hipCuffs as Node3D).visible = not cuffing

# The head angles (x pitch, y yaw, in the head's own frame) that look at the world point.
func _head_look(o: Dictionary) -> Vector2:
	var anim: Dictionary = _cfg.anim
	var d := to_local(_look_point) - Vector3(0.0, float(_v.headY), 0.0)
	var flat := Vector2(d.x, d.z).length()
	if flat < 0.01 and absf(d.y) < 0.01:
		return Vector2(o.head_x, o.head_y)
	# The guard faces -Z, so -X is on his left: a point there gives a positive (left) turn about Y.
	var yaw := clampf(atan2(-d.x, -d.z), -deg_to_rad(float(anim.head_yaw_max_deg)), deg_to_rad(float(anim.head_yaw_max_deg)))
	var pitch := clampf(atan2(d.y, maxf(flat, 0.001)), -deg_to_rad(float(anim.head_pitch_max_deg)), deg_to_rad(float(anim.head_pitch_max_deg)))
	# The shoulders may be turned or bent by the pose: take that out, the head adds the rest.
	return Vector2(0.16 - pitch - float(o.upper_x), yaw - float(o.upper_y))

# The beam follows the world point too, as far as the arm lets the torch turn; otherwise it lies along the torch.
func _aim_beam(dt: float) -> void:
	var beam := _parts.beam as Node3D
	var want := _beam_home
	if _look_on and _state != "smoke":   # dark, it hangs down: it must not aim at anybody (the brain reads where it points)
		var torch := _parts.torch as Node3D
		var dir := torch.global_transform.basis.inverse() * (_look_point - beam.global_position)
		if dir.length() > 0.05:
			dir = dir.normalized()
			var up := Vector3.UP if absf(dir.y) < 0.95 else Vector3.RIGHT
			want = Basis.looking_at(dir, up)
	var k := 1.0 - exp(-float(_cfg.anim.beam_follow_rate) * dt)
	beam.basis = Basis(Quaternion(beam.basis.orthonormalized()).slerp(Quaternion(want.orthonormalized()), k))
