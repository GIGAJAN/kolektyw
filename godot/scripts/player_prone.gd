# Lying down and crawling (#1243): the numbers and the room to get up. The JS game's rules (src/raid/playerControls.js, prone).
# player.gd owns the keys, the capsule and the camera.
extends RefCounted

const WORLD_MASK := 1
const SKIN := 0.03   # the probe is this much thinner and lifted, so it does not touch the floor it stands on

var active := false       # lying
var space_held := false   # Space got you up: held on, it must not also grab a ledge

var radius: float
var height: float
var eye: float
var speed: float

var _probe := CapsuleShape3D.new()

func _init(cfg: Dictionary) -> void:
	radius = float(cfg["proneRadius"])
	height = float(cfg["proneHeight"])
	eye = float(cfg["proneEyeHeight"])
	speed = float(cfg["proneSpeed"])

# Where (feet) a body `tall` high and `full_radius` wide fits, getting up from here; null = nowhere.
# The lying body is the thinner one, so it can be closer to a wall than you could stand: you step off by up to the
# difference. A sweep of the thin body cannot tell whether the full one fits, so the place itself is probed.
func room_for(body: CharacterBody3D, tall: float, full_radius: float) -> Variant:
	var at := body.global_position
	if _fits(body, at, tall, full_radius):
		return at
	var from := body.global_transform.translated(Vector3.UP * 0.01)
	var reach := full_radius - radius
	for d: float in [reach * 0.5, reach]:
		for i in 8:
			var off := Vector3.FORWARD.rotated(Vector3.UP, TAU * i / 8.0) * d
			if not body.test_move(from, off) and _fits(body, at + off, tall, full_radius):
				return at + off
	return null

func _fits(body: CharacterBody3D, feet: Vector3, tall: float, full_radius: float) -> bool:
	_probe.radius = full_radius - SKIN
	_probe.height = tall - SKIN
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _probe
	q.transform = Transform3D(Basis.IDENTITY, feet + Vector3.UP * (SKIN + _probe.height * 0.5))
	q.collision_mask = WORLD_MASK
	q.exclude = [body.get_rid()]
	return body.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()
