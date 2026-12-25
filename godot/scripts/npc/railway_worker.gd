# The railway worker (pracownik kolei) as a model you can drop anywhere (#1102): a random but repeatable man, and poses as
# code. No movement, no sight, no sounds: a future brain calls only the API below.
#   var w := RailwayWorker.create(7)   # same seed = same man (look: w.look, name: w.person)
#   w.play(state)          idle | walk | inspect | pee | alarm; every change is eased, nothing snaps
#   w.speed_scale          the walk's pace: 1 = 1.1 m/s; stride and arm swing grow with it
#   w.looks_back = true    while walking he looks over his shoulder (hurrying to the guards after a theft)
#   w.set_head_yaw(a)      his head turns by this on top of the pose (radians, + = to his left); head_yaw() reads the sum
#   w.set_draw_range(e, m) not drawn beyond e metres (+ m)
#
# FORWARD IS -Z, like the guards: the model is built in the JS frame (+Z) inside `Model`, turned 180 degrees once.
# Hierarchy: RailwayWorker -> Model (180 deg) -> body (bob) -> legs -> knees -> feet / upper (hip bend) -> arms, head
class_name RailwayWorker
extends Node3D

const STATES := ["idle", "walk", "inspect", "pee", "alarm"]
const WALK_SPEED := 1.1   # m/s at speed_scale 1
const EASE := 11.0        # how fast a joint follows its goal (per second)

@export var look_seed := 0
@export var speed_scale := 1.0

var looks_back := false
var look := {}      # WorkerLook.roll()
var person := {}    # WorkerLook.roll_name()

var _parts := {}
var _state := "idle"
var _state_t := 0.0
var _t := randf() * 20.0   # random, so a row of men doesn't sway in step
var _phase := randf() * TAU
var _pose := {}            # the eased joint numbers, see _goal()
var _head_turn := 0.0
var _draw_end := 0.0       # 0 = drawn at any distance (the viewer)
var _draw_margin := 0.0

static func create(seed_: int) -> RailwayWorker:
	var w := RailwayWorker.new()
	w.build(seed_)
	return w

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # posed in _process; a walker above him is interpolated (#701)
	if _parts.is_empty():
		build(look_seed)

## (Re)builds him as the man of this seed.
func build(seed_: int) -> void:
	var old := get_node_or_null("Model")
	if old != null:
		remove_child(old)
		old.queue_free()
	look_seed = seed_
	look = WorkerLook.roll(seed_)
	person = WorkerLook.roll_name(seed_)
	var model := Node3D.new()
	model.name = "Model"
	model.rotation.y = PI
	add_child(model)
	_parts = WorkerBody.build(model, look)
	GuardGfx.set_draw_range(self, _draw_end, _draw_margin)   # a rebuild makes new meshes
	snap()

# --- API ------------------------------------------------------------------------------------------------

func play(state: String) -> void:
	if not STATES.has(state):
		push_warning("RailwayWorker: unknown state '%s', keeping '%s'" % [state, _state])
		return
	if state != _state:
		_state = state
		_state_t = 0.0

func get_state() -> String:
	return _state

func set_head_yaw(yaw: float) -> void:
	_head_turn = yaw

## Where his head points relative to his body, the pose's own sway included: his eyes will use it.
func head_yaw() -> float:
	return float(_pose.head_y) + _head_turn

func set_draw_range(end: float, margin: float) -> void:
	_draw_end = end
	_draw_margin = margin
	GuardGfx.set_draw_range(self, end, margin)

## Jumps into the current pose now, without easing: for a man who has just appeared.
func snap() -> void:
	_pose = _goal()
	_apply()

# --- animation ------------------------------------------------------------------------------------------

func _process(delta: float) -> void:
	advance(delta)

## One animation step. _process calls it every frame; tests call it with a fixed step.
func advance(dt: float) -> void:
	_t += dt
	_state_t += dt
	if _state == "walk":
		# The feet cover the ground he covers: one step (half a cycle) is as long as the legs open.
		var step: float = 2.0 * _parts.drop * sin(_stride())
		_phase += dt * PI * WALK_SPEED * speed_scale / step
	var goal := _goal()
	var a := 1.0 - exp(-dt * EASE)
	for k in goal:
		_pose[k] = lerpf(_pose[k], goal[k], a)
	_apply()

# How far each leg swings, radians: at 1.1 m/s he ambles, faster he strides and pumps his arms.
func _stride() -> float:
	return 0.38 * sqrt(speed_scale)

# The joint numbers the current state wants right now (the pose table of workerModel.js; radians, bob in metres).
# Negative x swings a leg or an arm forward. "l" is the side at -X of the model.
func _goal() -> Dictionary:
	var g := {
		"leg_l": 0.0, "leg_r": 0.0, "knee_l": 0.0, "knee_r": 0.0, "spread": 0.0,
		"arm_l": 0.0, "arm_r": 0.0, "arm_l_out": 0.0, "arm_r_out": 0.0,
		"lean_x": 0.0, "lean_z": 0.0, "bob": 0.0, "head_x": 0.0, "head_y": 0.0, "head_z": 0.0,
	}
	var t := _t
	match _state:
		"walk":
			var amp := _stride()
			var hurry := maxf(0.0, speed_scale - 1.0)
			var s := sin(_phase)
			var pump := 0.35 + 0.25 * hurry
			# The leg that swings forward bends at the knee, so its foot clears the gravel.
			g.merge({
				"leg_l": s * amp, "leg_r": -s * amp, "spread": 0.01,
				"knee_l": 0.9 * amp * maxf(0.0, -cos(_phase)), "knee_r": 0.9 * amp * maxf(0.0, cos(_phase)),
				"arm_l": -s * pump, "arm_r": s * pump, "arm_l_out": 0.05, "arm_r_out": 0.05,
				"lean_x": 0.03 + 0.05 * hurry, "lean_z": s * 0.02,
				"head_x": -0.05 if looks_back else 0.02, "head_y": 0.9 if looks_back else 0.0,
			}, true)
		"inspect":   # bends from the hips, one hand reaching to an axle box, the other on the hip
			g.merge({
				"spread": 0.06,
				"arm_l": -0.95 + sin(t * 1.3) * 0.07, "arm_r": -0.12, "arm_l_out": 0.10, "arm_r_out": 0.42,
				"lean_x": 0.32 + sin(t * 0.7) * 0.02, "head_x": 0.22, "head_y": sin(t * 0.45) * 0.3,
			}, true)
		"pee":   # feet apart, hands in front at the belt, head tipped up, a shudder now and then. Shown from behind.
			var shiver := pow(maxf(0.0, sin(t * 1.1)), 14.0)
			g.merge({
				"spread": 0.10,
				"arm_l": -0.55, "arm_r": -0.55, "arm_l_out": -0.30, "arm_r_out": -0.30,
				"lean_x": -0.05, "lean_z": sin(t * 0.8) * 0.012 + sin(t * 46.0) * 0.012 * shiver,
				"head_x": -0.2, "head_y": sin(t * 0.3) * 0.08, "head_z": 0.04,
			}, true)
		"alarm":   # flinches up on the spot, then one arm points and the other is flung out
			g.merge({
				"leg_l": 0.1, "leg_r": -0.1, "spread": 0.07,
				"arm_l": -0.55, "arm_r": -1.5, "arm_l_out": 0.55, "arm_r_out": 0.02,
				"lean_x": -0.2 if _state_t < 0.25 else 0.04,
				"bob": sin(minf(1.0, _state_t * 5.0) * PI) * 0.045, "head_x": -0.05,
			}, true)
		_:   # idle: weight on one leg, then the other, looking around slowly
			var shift := sin(t * 0.45)
			g.merge({
				"spread": 0.03 + absf(shift) * 0.02,
				"arm_l": 0.04 + sin(t * 0.9) * 0.02, "arm_r": 0.03, "arm_l_out": 0.07, "arm_r_out": 0.07,
				"lean_x": sin(t * 0.6) * 0.012, "lean_z": shift * 0.03,
				"head_x": 0.04 + sin(t * 0.5) * 0.03, "head_y": (sin(t * 0.3) + 0.5 * sin(t * 0.83 + 1.0)) * 0.42,
			}, true)
	return g

func _rot(joint: String, x: float, y := 0.0, z := 0.0) -> void:
	# Same Euler order as three.js (XYZ), so the angles read the way they did in the JS game.
	(_parts[joint] as Node3D).basis = Basis.from_euler(Vector3(x, y, z), EULER_ORDER_XYZ)

func _apply() -> void:
	var p := _pose
	var rest := WorkerBody.REST
	for side in [["L", p.leg_l, p.knee_l, -p.spread], ["R", p.leg_r, p.knee_r, p.spread]]:
		# The thigh leans forward by the rest bend, the shin back by twice that, and the foot undoes both: it stays level.
		var thigh: float = side[1] - rest
		var knee: float = side[2] + 2.0 * rest
		_rot("leg" + side[0], thigh, 0.0, side[3])
		_rot("knee" + side[0], knee)
		_rot("foot" + side[0], -(thigh + knee))
	_rot("armL", p.arm_l, 0.0, -p.arm_l_out)
	_rot("armR", p.arm_r, 0.0, p.arm_r_out)
	_rot("upper", p.lean_x, 0.0, p.lean_z)
	_rot("head", p.head_x, head_yaw(), p.head_z)
	# The body dips as the legs open, exactly as far as brings the lower sole to the floor. (JS used a shorter formula
	# that forgot the bent knee and the feet set apart: the boots sank up to 1 cm, more when he hurried.)
	(_parts.body as Node3D).position.y = p.bob - minf(_sole_y("L"), _sole_y("R"))

# Height of a sole's lower edge over the body's own origin.
func _sole_y(side: String) -> float:
	var foot: Transform3D = _parts["leg" + side].transform * _parts["knee" + side].transform * _parts["foot" + side].transform
	var edge := foot.basis.x.y * WorkerBody.SOLE_W / 2.0
	return foot.origin.y - foot.basis.y.y * WorkerBody.ANKLE - absf(edge)
