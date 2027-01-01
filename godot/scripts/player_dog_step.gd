# A guard's dog is no step up (player.gd): its body holds you up if you land on it, but a jump or a ledge climb from its back
# counts from the ground it stands on, so it takes you no higher than you get without it.
extends RefCounted

const DOG_MASK := 1 << 2     # the dog's own layer (npc/dog_brain.gd DOG_LAYER)
const WORLD_MASK := 1 | (1 << 3)   # world + friends, as player_ledge.gd
const SKIN := 0.03           # the probe is this much slimmer, so a wall you lean on does not count as footing
const DOWN := 0.08           # and it looks this far under your feet

var _probe := CapsuleShape3D.new()

# How high your feet are above the ground the dog stands on; 0 when anything else holds you up too.
func height(body: CharacterBody3D, capsule: CapsuleShape3D) -> float:
	_probe.radius = capsule.radius - SKIN
	_probe.height = capsule.height
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _probe
	q.transform = Transform3D(Basis.IDENTITY, body.global_position + Vector3.UP * (capsule.height * 0.5 - DOWN))
	q.exclude = [body.get_rid()]
	q.collision_mask = DOG_MASK
	var space := body.get_world_3d().direct_space_state
	var hits := space.intersect_shape(q, 1)
	if hits.is_empty():
		return 0.0
	q.collision_mask = WORLD_MASK
	if not space.intersect_shape(q, 1).is_empty():
		return 0.0   # beside the dog, not on it
	return maxf(0.0, body.global_position.y - (hits[0]["collider"] as Node3D).global_position.y)

# Take-off speed from `up` metres above the ground that peaks where a jump from the ground itself would.
static func jump_speed(speed: float, up: float, gravity: float) -> float:
	return sqrt(maxf(0.0, speed * speed - 2.0 * gravity * up))
