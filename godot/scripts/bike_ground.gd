# How the ridden bike meets the world (#1183): one tick's move of the rider's body, called by ride_bike.gd ride_tick.
# Before it moves, the way ahead is tried (a hair above the ground, so the floor itself is not "in the way"):
#   - nothing there, or a slope the wheels just follow (up to maxSlopeDeg): it rolls (Godot's move_and_slide);
#   - something low (up to rollOverM): ridden over, the body steps onto it and down again, a little speed is lost once;
#   - anything else is a wall. Met squarely (headOnShare and steeper) the bike stops at it. Met at a glance the bike
#     turns away to run along it, as a front wheel does when it scuffs a wall, and loses some speed.
# The body is only ever moved along where the bike points: Godot's own sliding along a wall is never used, because
# that carried the bike sideways. It also made the body dip into the floor for a tick on a hit (its floor snap, tried
# with the body pressed into a wall, went through the floor by up to the snap length), which is why a hit is handled here.
# Numbers: data/bike.json. Test: test/bike_ride_test.gd checks 8-14. Debug rides: tools/bike_debug_ride.gd.
extends RefCounted

const LOW := 0.005          # metres above the ground the way ahead is tried at
const GAP := 0.003          # left between the front wheel and a wall it scuffs, so that the next roll is not pushed off it sideways
const STEP_SPARE := 0.02
const PRESS := 6.0          # m/s down while rounding an obstacle's edge: keeps the tyre on it, so Godot goes on calling it floor
const LOOK := 0.75          # metres ahead that must be free above rollOverM for a thing to count as ridden over: a heap, a log
                            # or a tyre starts low and goes on up
const EDGE_ANGLE := 55.0    # degrees: the rim of a rollOverM obstacle under the body's round foot is this steep and still floor    # tried this much higher than rollOverM, so that a thing exactly that high passes

var bike                    # ride_bike.gd, untyped on purpose: its speed, steer and numbers are read and set here
var grounded := true        # the wheels are on something (Godot's is_on_floor is a tick late after a step)
var bumps := 0              # obstacles ridden over so far (tests)
var wall_ticks := 0         # ticks in which a wall was met (tests)
var met: Object = null      # what the last of them was (debug rides)
var _since_bump := 99.0     # metres rolled since the last one: one obstacle costs speed once
var _lost := 0              # ticks since Godot last saw floor under the body
var _base_y := 0.0          # the height of the real ground the bike last rolled on: it never gets more than rollOverM above that
var _floor_angle_was := 0.0

# Getting on and off: the walker's floor rules do not suit a wheel. His floor snap (0.4 m, for stairs) is what made the
# body dip on a hit, so it is off; and floor is floor up to EDGE_ANGLE, so that an obstacle's rim counts.
func start(body: CharacterBody3D) -> void:
	_floor_angle_was = body.floor_max_angle
	body.floor_max_angle = deg_to_rad(EDGE_ANGLE)
	_base_y = body.global_position.y
	body.set_meta("bike_snap_was", body.floor_snap_length)
	body.floor_snap_length = 0.0

func stop(body: CharacterBody3D) -> void:
	body.floor_max_angle = _floor_angle_was
	body.floor_snap_length = float(body.get_meta("bike_snap_was", body.floor_snap_length))
	body.remove_meta("bike_snap_was")

func move(body: CharacterBody3D, delta: float, gravity: float) -> void:
	var ahead := -body.global_basis.z
	var motion: Vector3 = ahead * (float(bike.speed) * delta)
	if grounded and motion.length() > 0.00001:
		var low := body.global_transform
		low.origin.y += LOW
		var hit := KinematicCollision3D.new()
		# What the front wheel's drum meets is always in the way (it hangs above all the bike rides over), however its
		# round underside touches it; what the body's foot meets may be a slope.
		# A touch whose face does not look back at the bike is not in the way (the body rests against something beside or behind it).
		if body.test_move(low, motion, hit) and (_on_ball(hit, Vector3.UP * LOW)
				or (hit.get_normal().angle_to(Vector3.UP) > deg_to_rad(float(bike.cfg["maxSlopeDeg"])) and _faces(hit, motion))):
			if not _ride_over(body, motion, hit):
				_meet_wall(body, motion, hit, delta)
			return
	_roll(body, ahead, delta, gravity)

# Free rolling. The speed is read back from the ground really covered.
func _roll(body: CharacterBody3D, ahead: Vector3, delta: float, gravity: float) -> void:
	var along := ahead
	if grounded:
		var n := body.get_floor_normal()
		# Up and down a real slope at the same speed. An obstacle's edge is no slope, however gently its top rounds off:
		# following that one throws the bike into the air.
		if body.is_on_floor() and _since_bump >= float(bike.cfg["rollOverRearmM"]) and n.angle_to(Vector3.UP) <= deg_to_rad(float(bike.cfg["maxSlopeDeg"])):
			along = ahead.slide(n).normalized()
		body.velocity = along * float(bike.speed)
		if _lost > 0 or (body.is_on_floor() and n.dot(ahead) * signf(bike.speed) > 0.05):
			body.velocity += Vector3.DOWN * PRESS   # down the far side of an obstacle with the tyre on its edge
	else:
		body.velocity = Vector3(ahead.x * bike.speed, body.velocity.y - gravity * delta, ahead.z * bike.speed)
	var before := body.global_position
	body.move_and_slide()
	if grounded:
		# A wall it only brushes (too lightly for the try above) makes move_and_slide push the body off it sideways: not kept.
		var side := body.global_basis.x
		body.global_position -= side * (body.global_position - before).dot(side)
	var went := (body.global_position - before) / delta
	if not grounded:
		went.y = 0.0
	# Walls were dealt with before the move, so on the ground the speed stands unless something this small still held the
	# body up (the last of an obstacle's edge slows the body a little, not the bike). In the air a wall takes it as before.
	var real := went.dot(along)
	if not grounded or absf(real) < absf(bike.speed) * 0.5:
		bike.speed = clampf(real, 0.0, bike.speed) if bike.speed >= 0.0 else clampf(real, bike.speed, 0.0)
	_since_bump += Vector2(went.x, went.z).length() * delta
	if body.is_on_floor():
		if not grounded or body.get_floor_normal().angle_to(Vector3.UP) <= deg_to_rad(float(bike.cfg["maxSlopeDeg"])):
			_base_y = body.global_position.y   # landed, or rolling on real ground
		elif body.global_position.y - _base_y > float(bike.cfg["rollOverM"]) + STEP_SPARE:
			# Creeping up the side of a heap: no further. (Slowly enough, the round foot finds no step to refuse.)
			body.global_position = before
			bike.speed = 0.0
		grounded = true
		_lost = 0
	elif grounded:
		_lost += 1   # off an edge: the press above finds what is just below; nothing there after two ticks = it falls
		if _lost > 2:
			grounded = false
			body.velocity.y = 0.0

# Something low is in the way: onto it (or over it), if the body fits there and it is no higher than rollOverM.
func _ride_over(body: CharacterBody3D, motion: Vector3, hit: KinematicCollision3D) -> bool:
	if _on_ball(hit, Vector3.UP * LOW):
		return false   # the front wheel's drum met it: higher than a bike rides over
	var most := float(bike.cfg["rollOverM"])
	var from := body.global_transform
	if body.test_move(from, Vector3.UP * (most + STEP_SPARE)):
		return false
	var high := from
	high.origin.y += most + STEP_SPARE
	if body.test_move(high, motion.normalized() * maxf(LOOK, motion.length())):
		return false   # it goes on up: not a thing to ride over
	high.origin += motion
	var drop := KinematicCollision3D.new()
	if not body.test_move(high, Vector3.DOWN * (most + STEP_SPARE + 0.05), drop) or _on_ball(drop, high.origin - from.origin):
		return false   # nothing under the body there, or it would hang by its front wheel
	var rise := high.origin.y + drop.get_travel().y - from.origin.y
	if rise > most + 0.005 or from.origin.y + rise - _base_y > most + 0.005:
		return false
	body.global_position = Vector3(high.origin.x, from.origin.y + rise, high.origin.z)
	if _since_bump >= float(bike.cfg["rollOverRearmM"]):
		bike.speed *= float(bike.cfg["rollOverKeep"])
		bumps += 1
	_since_bump = 0.0
	return true

# Does what was touched look back along the way the bike moves?
func _faces(hit: KinematicCollision3D, motion: Vector3) -> bool:
	var n := hit.get_normal()
	n.y = 0.0
	return n.length() < 0.05 or -motion.normalized().dot(n.normalized()) > 0.02

# Was it the front wheel's drum that touched? (A test_move does not say which shape; the touching point does.)
# `shift`: where the tried body stood against where it stands now.
func _on_ball(hit: KinematicCollision3D, shift: Vector3) -> bool:
	var ball := bike.front_ball() as CollisionShape3D
	var drum := ball.shape as CylinderShape3D
	var off := hit.get_position() - (ball.global_position + shift + hit.get_travel())
	return Vector2(off.x, off.z).length() <= drum.radius + 0.03 and absf(off.y) <= drum.height * 0.5 + 0.03

# A wall. Squarely: up to it and stop. At a glance: the bike turns away along it and rolls on where it now points.
# Either way the body only moves along its heading, never sideways.
func _meet_wall(body: CharacterBody3D, motion: Vector3, hit: KinematicCollision3D, delta: float) -> void:
	wall_ticks += 1
	met = hit.get_collider()
	var way := motion.normalized()
	var n := hit.get_normal()
	n.y = 0.0
	n = n.normalized() if n.length() > 0.05 else -way
	var into := -way.dot(n)   # 1 = straight at it, 0 = along it
	if bike.speed < 0.0 or into >= float(bike.cfg["headOnShare"]):
		body.global_position += way * clampf(hit.get_travel().dot(way), 0.0, motion.length())
		bike.speed = 0.0
		return
	var ahead := -body.global_basis.z
	var tangent := ahead - n * ahead.dot(n)
	tangent.y = 0.0
	var most := deg_to_rad(float(bike.cfg["deflectRateDeg"])) * delta
	var turn := clampf(ahead.signed_angle_to(tangent.normalized(), Vector3.UP), -most, most)
	body.rotation.y += turn
	var limit: float = bike.max_steer(bike.speed)
	bike.steer = clampf(float(bike.steer) + turn * float(bike.cfg["glanceBarShare"]), -limit, limit)   # the bar is knocked the same way
	into = maxf(into, 0.0)
	# What scuffing costs, but never more than sliding along the wall would have.
	bike.speed *= maxf(1.0 - float(bike.cfg["glanceScrub"]) * into, 1.0 - into * into)
	# On, the new way: turning has swung the front wheel off the wall, so there is usually room.
	ahead = -body.global_basis.z
	var low := body.global_transform
	low.origin.y += LOW
	var again := KinematicCollision3D.new()
	var room := motion.length()
	if body.test_move(low, ahead * room, again):
		room = clampf(again.get_travel().dot(ahead) - GAP, 0.0, room)
	body.global_position += ahead * room

# Turning the bar must not swing the front wheel into a wall beside it.
func wheel_free(body: CharacterBody3D) -> bool:
	var ball := bike.front_ball() as CollisionShape3D
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = ball.shape
	q.transform = ball.global_transform
	q.collision_mask = body.collision_mask
	var skip: Array[RID] = [body.get_rid()]
	if bike.tow != null:
		skip.append((bike.tow.cart as CollisionObject3D).get_rid())
	q.exclude = skip
	return body.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()
