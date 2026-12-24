# Crouched at a drop (#1084, as in Thief), a helper of player.gd: you do not walk off anything higher than edgeDrop. Walking at
# a slant you slide along the edge. Pushing straight at it for edgeHold seconds lets you down, as do jumping, standing up,
# sprinting and sliding (player.gd does not ask then). Stairs, kerbs and slopes have ground close below, so they are no edge.
extends RefCounted

const WORLD_MASK := 1
const AROUND := 16   # directions sampled to find which way the edge faces

var _drop: float
var _hold: float
var _push_share: float
var _pushed := 0.0
var _let_go := false
var _sphere := SphereShape3D.new()
var _near := SphereShape3D.new()   # wider: "is there still ground under my body"

func _init(cfg: Dictionary) -> void:
	_drop = float(cfg["edgeDrop"])
	_hold = float(cfg["edgeHold"])
	_push_share = float(cfg["edgePush"])
	_sphere.radius = float(cfg["edgeProbe"])
	_near.radius = float(cfg["radius"])

# `wish`: where the keys point (world, flat, any length). `careful`: the rule applies this tick. Changes body.velocity.
func hold_back(body: CharacterBody3D, delta: float, wish: Vector3, careful: bool) -> void:
	var step := Vector3(body.velocity.x, 0.0, body.velocity.z) * delta
	if not careful or (step.length_squared() < 1e-8 and wish.length_squared() < 1e-6):
		_pushed = 0.0
		_let_go = false
		return
	if _let_go:
		return
	# Where the next tick (or, standing still at the edge, the next push) would put you.
	var ahead := step if step.length() > 0.02 else wish.normalized() * 0.03
	var here := body.global_position
	if _held(body, here + ahead) or not _held(body, here, _near):   # already out over nothing: never a trap
		_pushed = 0.0
		return
	var out := Vector3.ZERO
	for i in AROUND:
		var d := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / AROUND)
		if not _held(body, here + ahead + d * (_sphere.radius + 0.02)):
			out += d
	out = out.normalized()
	if wish.length_squared() > 1e-6 and wish.normalized().dot(out) >= _push_share:
		_pushed += delta
		if _pushed >= _hold:
			_let_go = true
			return
	else:
		_pushed = 0.0
	var v := Vector3(body.velocity.x, 0.0, body.velocity.z)
	var along := v - out * maxf(0.0, v.dot(out))
	for lean in [0.0, 0.25]:   # the sampled direction is a few degrees off: the second try leans inwards
		var w: Vector3 = along - out * (lean * along.length())
		if _held(body, here + w * delta):
			body.velocity.x = w.x
			body.velocity.z = w.z
			return
	body.velocity.x = 0.0
	body.velocity.z = 0.0

# Is there ground no more than edgeDrop below this spot?
func _held(body: CharacterBody3D, at: Vector3, sphere: SphereShape3D = _sphere) -> bool:
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sphere
	var up := float(sphere.radius) + 0.45   # from above any step you could walk up
	q.transform = Transform3D(Basis.IDENTITY, at + Vector3.UP * up)
	q.motion = Vector3.DOWN * (up - sphere.radius + _drop)
	q.collision_mask = WORLD_MASK
	q.exclude = [body.get_rid()]
	var res := body.get_world_3d().direct_space_state.cast_motion(q)
	return res.size() < 2 or float(res[0]) < 1.0
