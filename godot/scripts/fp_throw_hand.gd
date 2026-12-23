# The free (left) hand with the sausage (#324): while the throw key is held with the sausage chosen it comes up from below holding it and is
# drawn back as the throw charges; on letting go it swings forward, opens and drops out of view, empty. The view itself never moves.
# A child of fp_arms.gd with its own copy of the pack's rig, so the torch hand can be reworked (#837) without touching this.
# It only watches throwing.gd (holding, kind, power(), the signal "thrown"); the sausage in the fist is throwing.gd's own hand mesh.
# The other kinds are still shown the old way, without a hand. Test: test/throw_hand_test.gd.
extends Node3D

const Sleeve := preload("res://scripts/fp_sleeve.gd")
const SLEEVE_SLID := 0.045      # this arm is raised close to the eye: the cuff has to reach into view
const CLIP := "grab_L"          # the pack's reach: an open hand that closes
const FIST_AT := 0.35           # seconds into it: closed
const OPEN_AT := 0.2            # ... and still open: the hand after the throw
const LOOSEN := 6.0            # degrees the fingers are opened so the sausage fits in
const KIND := "sausage"
const SIZE := 0.7               # share of the real size it is drawn at (it sits close to the eye)
const GRIP := -0.55             # where along the sausage the fist holds it (-1 .. 1 = its two ends)
# Where the fist is in view (x right, y up, -z ahead), and how the arm is turned there: [place, degrees up, degrees rolled thumb up].
const BELOW := [Vector3(-0.30, -0.46, -0.32), 20.0, 40.0]
const REST := [Vector3(-0.15, -0.15, -0.42), 0.0, 40.0]
const DRAWN := [Vector3(-0.24, -0.08, -0.31), 28.0, 55.0]
const THROWN := [Vector3(-0.05, -0.05, -0.53), -22.0, 20.0]
const RAISE_SECONDS := 0.16
const SWING_SECONDS := 0.13
const DROP_SECONDS := 0.28

enum State { AWAY, HELD, SWING, DROP }

var state := State.AWAY
var _t := 0.0                   # 0..1 of the present move
var _from := []                 # the pose it began in
var _now := BELOW
var _rig: Node3D
var _skel: Skeleton3D
var _ap: AnimationPlayer
var _fist := Vector3.ZERO       # in the rig's space, from the closed hand
var _arm := Vector3.RIGHT       # from the elbow to the wrist, same space
var _held := Transform3D.IDENTITY   # the sausage in the rig's space
var _throwing: Throwing

func build(model: String, skin: Material, layer: int) -> void:
	name = "ThrowHand"
	process_priority = 10       # after throwing.gd has put its mesh where it would float
	_rig = (load(model) as PackedScene).instantiate() as Node3D
	add_child(_rig)
	for m: MeshInstance3D in _rig.find_children("*", "MeshInstance3D", true, false):
		m.material_override = skin
		m.layers = layer
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_skel = _rig.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	Sleeve.new().build(_skel, "L", skin, layer, SLEEVE_SLID)
	_ap = _rig.find_children("*", "AnimationPlayer", true, false)[0] as AnimationPlayer
	_ap.play(CLIP)
	_ap.pause()
	_pose(0.0)
	_measure()
	visible = false

func busy() -> bool:
	return state != State.AWAY

func _bone(n: String) -> Vector3:
	return _rig.transform.affine_inverse() * _skel_to_self() * _skel.get_bone_global_pose(_skel.find_bone(n)).origin

func _skel_to_self() -> Transform3D:
	var t := _skel.transform
	var n := _skel.get_parent() as Node3D
	while n != null and n != self:
		t = n.transform * t
		n = n.get_parent() as Node3D
	return t

# The hand from closed (0) to open (1).
func _pose(open: float) -> void:
	_ap.seek(lerpf(FIST_AT, OPEN_AT, open), true)
	_skel.set_bone_pose_scale(_skel.find_bone("shoulder.R"), Vector3.ONE * 0.0001)   # only the left arm
	for finger: String in ["index", "middle", "ring", "pinky"]:
		for joint: String in ["01", "02", "03"]:
			var b := _skel.find_bone("f_%s.%s.L" % [finger, joint])
			_skel.set_bone_pose_rotation(b, _skel.get_bone_pose_rotation(b) * Quaternion(Vector3.LEFT, deg_to_rad(LOOSEN * (1.0 - open))))

# Where the closed fist is and how a thing lies in it: across the palm, sticking out past the thumb, its bow upwards.
func _measure() -> void:
	_fist = (_bone("f_middle.01.L") + _bone("f_middle.02.L") + _bone("f_middle.03.L") + _bone("f_ring.02.L")) / 4.0
	_arm = (_bone("hand.L") - _bone("forearm.L")).normalized()
	var across := (_bone("f_index.01.L") - _bone("f_pinky.01.L")).normalized()
	var a := GRIP * ThrownSausage.ARC
	var along := Vector3(cos(a), 0.0, sin(a))              # the sausage's own direction where the fist holds it
	var bow := Vector3(-sin(a), 0.0, cos(a))
	var up := (Vector3.UP - across * across.y).normalized()
	var turn := Basis(across, up, across.cross(up)) * Basis(along, bow, along.cross(bow)).inverse()
	var hold := Vector3(sin(a), 0.0, 0.8 - cos(a)) * ThrownSausage.BEND * SIZE
	_held = Transform3D(turn.scaled_local(Vector3.ONE * SIZE), _fist - turn * hold)

func _process(delta: float) -> void:
	if _throwing == null and not _find():
		return
	step(delta)

func _find() -> bool:
	var n := get_parent()
	while n != null:
		for c in n.get_children():
			if c is Throwing:
				_throwing = c
				_throwing.thrown.connect(_on_thrown)
				return true
		n = n.get_parent()
	return false

func _on_thrown(stone: Node3D) -> void:
	if state == State.HELD and (stone as ThrownStone).what == KIND:
		_go(State.SWING)

func _go(to: State) -> void:
	state = to
	_t = 0.0
	_from = _now

func step(delta: float) -> void:
	var held := _throwing.holding and _throwing.kind == KIND
	if held and state != State.HELD:
		if state == State.AWAY:
			_now = BELOW
		_pose(0.0)
		_go(State.HELD)
	elif not held and state == State.HELD:   # put away, or another kind chosen
		_go(State.DROP)
	match state:
		State.HELD:
			_t = minf(1.0, _t + delta / RAISE_SECONDS)
			_now = _mix(_from, _mix(REST, DRAWN, smoothstep(0.0, 1.0, _throwing.power())), smoothstep(0.0, 1.0, _t))
		State.SWING:
			_t += delta / SWING_SECONDS
			_now = _mix(_from, THROWN, minf(1.0, _t))
			_pose(smoothstep(0.35, 0.8, _t))
			if _t >= 1.0:
				_go(State.DROP)
		State.DROP:
			_t += delta / DROP_SECONDS
			_now = _mix(_from, BELOW, smoothstep(0.0, 1.0, minf(1.0, _t)))
			if _t >= 1.0:
				state = State.AWAY
	visible = busy()
	if not visible:
		return
	_place()
	if held:
		_throwing._hand_of(KIND).global_transform = global_transform * _rig.transform * _held

static func _mix(a: Array, b: Array, k: float) -> Array:
	return [(a[0] as Vector3).lerp(b[0], k), lerpf(a[1], b[1], k), lerpf(a[2], b[2], k)]

# The rig faces +Z, we look along -Z. The arm is turned about its own fist, so the sleeve always runs off the bottom left of the view.
func _place() -> void:
	var shake: Vector2 = get_parent().get("shake") if get_parent().get("shake") != null else Vector2.ZERO   # hurt arms (#766)
	var turn := Basis(Vector3.RIGHT, deg_to_rad(float(_now[1]))) * Basis(Vector3.UP, PI) * Basis(_arm, deg_to_rad(float(_now[2])))
	var wobble := Basis(Vector3.UP, deg_to_rad(shake.x)) * Basis(Vector3.RIGHT, deg_to_rad(shake.y))
	_rig.transform = Transform3D(wobble, Vector3.ZERO) * Transform3D(turn, (_now[0] as Vector3) - turn * _fist)
