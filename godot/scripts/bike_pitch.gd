# The ridden bike's nose, up and down with the ground (#1185). The rider's body is one upright capsule over the rear
# wheel; the front wheel's drum hangs 1.2 m ahead of it at a fixed height, which on a ramp would be inside the ramp.
# So each tick the ground is felt along the wheelbase: where it rises or falls evenly (a slope, up to maxSlopeDeg)
# the bike tips to lie on it and the drum goes up or down with it; where it jumps (a kerb, a wall's foot, a hole)
# the bike stays as the ground under the rider has it, and the drum meets the thing. Called by bike_ground.gd.
extends RefCounted

# Numbers: bike.json BIKE.pitch (reachM, steps, probeM, stepSpareM, rateDeg).

var angle := 0.0            # radians, plus = nose up
var _ball: CollisionShape3D
var _home := Vector3.ZERO   # the drum's place on level ground

func start(ball: CollisionShape3D) -> void:
	_ball = ball
	_home = ball.position
	angle = 0.0

func feel(ground: RefCounted, body: CharacterBody3D, ahead: Vector3, delta: float) -> void:
	var bike: Variant = ground.get("bike")
	var space := body.get_world_3d().direct_space_state
	var skip: Array[RID] = [body.get_rid()]
	if bike.tow != null:
		skip.append((bike.tow.cart as CollisionObject3D).get_rid())
	var c: Dictionary = bike.cfg["pitch"]
	var reach := float(c["reachM"])
	var steps := int(c["steps"])
	var probe := float(c["probeM"])
	var most := tan(deg_to_rad(float(bike.cfg["maxSlopeDeg"]))) * reach / steps + float(c["stepSpareM"])   # more between two looks = a step
	var even := true
	var first := 0.0
	var last := 0.0
	for i in steps + 1:
		var p := body.global_position + ahead * (reach * i / steps)
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * probe, p + Vector3.DOWN * probe, body.collision_mask, skip))
		if hit.is_empty() or (i > 0 and absf((hit["position"] as Vector3).y - last) > most):
			even = false
			break
		last = (hit["position"] as Vector3).y
		if i == 0:
			first = last
	var want := 0.0
	if even:
		want = atan2(last - first, reach)
	elif body.is_on_floor() and bool(ground.call("_is_slope", body.get_floor_normal())):
		var n := body.get_floor_normal()
		want = atan2(-n.dot(ahead), n.y)   # as the ground under the rider lies
	angle = move_toward(angle, want, deg_to_rad(float(c["rateDeg"])) * delta)
	var out := -_home.z
	_ball.position = Vector3(_home.x, _home.y * cos(angle) + out * sin(angle), -(out * cos(angle) - _home.y * sin(angle)))
