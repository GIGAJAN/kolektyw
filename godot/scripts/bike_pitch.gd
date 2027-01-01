# The ridden bike's nose, up and down with the ground (#1185), and the height of the front wheel's drum (#1183).
# The rider's body is one upright capsule over the rear wheel; the drum hangs 1.2 m ahead of it on that body. So each
# tick the ground is felt along the wheelbase by rays:
#   - a slope (up to maxSlopeDeg) that goes on evenly tips the bike to lie on it, the drum going up or down with it.
#     Only the ground's own tilt counts: the flat top of a thing and the jump up to it are no slope, and neither is
#     the rounded edge the body's foot rests on (it dipped the nose, and the drum caught the next paling);
#   - the drum goes by the ground under the FRONT wheel: with the rider up on a low thing and the front wheel past it,
#     it hangs that much lower, so that what is too high for the bike still meets it.
# Called by bike_ground.gd.
extends RefCounted

# Numbers: bike.json BIKE.pitch (reachM, steps, probeM, stepSpareM, rateDeg).

var angle := 0.0            # radians, plus = nose up
var drop := 0.0             # metres, 0 or less: how far the drum hangs below its place for the ground under the rider
var _ball: CollisionShape3D
var _home := Vector3.ZERO   # the drum's place on level ground

func start(ball: CollisionShape3D) -> void:
	_ball = ball
	_home = ball.position
	angle = 0.0
	drop = 0.0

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
	var spare := float(c["stepSpareM"])
	var looks: Array[Dictionary] = []
	for i in steps + 2:
		# (The last one: where the front wheel will be after this tick, so that the drum is down before it gets there.)
		var at := reach * i / steps if i <= steps else reach + maxf(float(bike.speed), 0.0) * delta
		var p := body.global_position + ahead * at
		looks.append(space.intersect_ray(PhysicsRayQueryParameters3D.create(p + Vector3.UP * probe, p + Vector3.DOWN * probe, body.collision_mask, skip)))
	var even := true
	for i in steps + 1:
		var hit := looks[i]
		if hit.is_empty() or not bool(ground.call("_is_slope", hit["normal"])):
			even = false
			break
		if i > 0:
			# From one look to the next the ground rises no more, and no less, than its tilt at the two says.
			var rise := (hit["position"] as Vector3).y - (looks[i - 1]["position"] as Vector3).y
			var a := _tilt(looks[i - 1]["normal"], ahead) * reach / steps
			var b := _tilt(hit["normal"], ahead) * reach / steps
			if rise < minf(a, b) - spare or rise > maxf(a, b) + spare:
				even = false
				break
	var want := 0.0
	if even:
		want = atan2((looks[steps]["position"] as Vector3).y - (looks[0]["position"] as Vector3).y, reach)
	elif not looks[0].is_empty() and bool(ground.call("_is_slope", looks[0]["normal"])):
		want = atan(_tilt(looks[0]["normal"], ahead))   # as the ground under the rider lies
	angle = move_toward(angle, want, deg_to_rad(float(c["rateDeg"])) * delta)
	# The ground under the front wheel against where the tilted bike puts it. Lowered by no more than rollOverM (the
	# drum then still clears whatever the rider stands on); further down than that is a real drop, not a low thing.
	drop = 0.0
	var front := INF
	for hit: Dictionary in [looks[steps], looks[steps + 1]]:
		if not hit.is_empty():
			front = minf(front, (hit["position"] as Vector3).y)
	var over := float(bike.cfg["rollOverM"])
	var off := front - (body.global_position.y + reach * tan(angle))
	if front != INF and off >= -(over + float(ground.get("STEP_SPARE"))):
		drop = clampf(off, -over, 0.0)
	var out := -_home.z
	_ball.position = Vector3(_home.x, _home.y * cos(angle) + out * sin(angle) + drop, -(out * cos(angle) - _home.y * sin(angle)))

# Metres up for every metre ahead, of ground with this normal.
func _tilt(normal: Vector3, ahead: Vector3) -> float:
	return -normal.dot(ahead) / maxf(normal.y, 0.1)
