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

# The fine numbers (bike.json BIKE.ground), read once when the rider gets on.
var LOW := 0.0              # metres above the ground the way ahead is tried at
var GAP := 0.0              # left between the front wheel and a wall it scuffs
var STEP_SPARE := 0.0
var PRESS := 0.0            # m/s down while rounding an obstacle's edge: keeps the tyre on it, so Godot goes on calling it floor
var PRESS_PER_SPEED := 0.0  # ... but no more than this many times the speed
var LOOK := 0.0             # metres ahead that must be free above rollOverM for a thing to count as ridden over
var SETTLE := 0.0           # m/s it rolls back off an edge it stopped on
var EDGE_ANGLE := 0.0       # degrees: the rim of a rollOverM obstacle under the body's round foot is this steep and still floor
var _fine: Dictionary

# Guards of the arithmetic and the geometry, not numbers to tune (those are in bike.json BIKE.ground).
const NO_MOVE := 0.00001    # metres: a move shorter than this is no move, nothing ahead needs trying
const RISE_SLACK := 0.005   # metres over rollOverM a landing may measure and still be "rollOverM high"
const FLAT_NORMAL := 0.05   # a touch whose normal is this near to straight up or down has no side to it
const TOUCH_SLACK := 0.03   # metres round the front wheel's drum within which a touching point is the drum's

const Pitch := preload("res://scripts/bike_pitch.gd")

var bike                    # ride_bike.gd, untyped on purpose: its speed, steer and numbers are read and set here
var grounded := true        # the wheels are on something (Godot's is_on_floor is a tick late after a step)
var bumps := 0              # obstacles ridden over so far (tests)
var wall_ticks := 0         # ticks in which a wall was met (tests)
var met: Object = null      # what the last of them was (debug rides)
var pivots := 0             # ticks in which the bike turned on the spot against something (tests)
var _since_bump := 99.0     # metres rolled since the last one: one obstacle costs speed once
var _lost := 0              # ticks since Godot last saw floor under the body
var pitch := Pitch.new()    # the nose up or down with the ground (slopes), and the front wheel's drum with it
var slope_dy := 0.0         # metres this tick's move rises or falls by the slope alone: the rest of a change in height is a step
var _settling := false      # this tick rolls back off an edge: that climbs nothing
var _floor_known := true    # Godot's floor flags are from this tick (they are stale after a tick that did not use move_and_slide)
var _base_y := 0.0          # the height of the real ground the bike last rolled on: it never gets more than rollOverM above that
var _floor_angle_was := 0.0

# Getting on and off: the walker's floor rules do not suit a wheel. His floor snap (0.4 m, for stairs) is what made the
# body dip on a hit, so it is off; and floor is floor up to EDGE_ANGLE, so that an obstacle's rim counts.
func start(body: CharacterBody3D) -> void:
	_fine = bike.cfg["ground"]
	LOW = float(_fine["lowM"])
	GAP = float(_fine["gapM"])
	STEP_SPARE = float(_fine["stepSpareM"])
	PRESS = float(_fine["pressSpeed"])
	PRESS_PER_SPEED = float(_fine["pressPerSpeed"])
	LOOK = float(_fine["lookAheadM"])
	SETTLE = float(_fine["settleSpeed"])
	EDGE_ANGLE = float(_fine["edgeAngleDeg"])
	_floor_angle_was = body.floor_max_angle
	body.floor_max_angle = deg_to_rad(EDGE_ANGLE)
	_base_y = body.global_position.y
	pitch.start(bike.front_ball() as CollisionShape3D)
	body.set_meta("bike_snap_was", body.floor_snap_length)
	body.floor_snap_length = 0.0

func stop(body: CharacterBody3D) -> void:
	body.floor_max_angle = _floor_angle_was
	body.floor_snap_length = float(body.get_meta("bike_snap_was", body.floor_snap_length))
	body.remove_meta("bike_snap_was")

func move(body: CharacterBody3D, delta: float, gravity: float) -> void:
	var ahead := -body.global_basis.z
	pitch.feel(self, body, ahead, delta)
	# Stopped part of the way up the edge of something: back down onto the ground, as a wheel rolls back.
	slope_dy = 0.0
	# Not while the front wheel stands against something: rolled back and pedalled up to it again, the bike rocked.
	if grounded and absf(float(bike.speed)) < float(_fine["stoppedSpeed"]) and _perched(body) and wheel_free(body, ahead * float(_fine["heldM"])):
		var asked: float = bike.speed
		bike.speed = -SETTLE
		_settling = true
		_roll(body, ahead, ahead, delta, gravity)
		_settling = false
		bike.speed = asked
		return
	var along := _along(body, ahead)
	var motion: Vector3 = along * (float(bike.speed) * delta)
	slope_dy = motion.y
	if grounded and motion.length() > NO_MOVE:
		var low := body.global_transform
		low.origin.y += LOW
		var hit := KinematicCollision3D.new()
		if body.test_move(low, motion, hit) and _in_the_way(hit, motion):
			if not _ride_over(body, motion, hit):
				_meet_wall(body, motion, hit, delta)
			return
	_roll(body, ahead, along, delta, gravity)

# Where the wheels roll: along a real slope (up to maxSlopeDeg), else level. An obstacle's edge is no slope, however
# gently its top rounds off: following that one throws the bike into the air.
func _along(body: CharacterBody3D, ahead: Vector3) -> Vector3:
	if grounded and _floor_known and body.is_on_floor() and _since_bump >= float(bike.cfg["rollOverRearmM"]) and _is_slope(body.get_floor_normal()):
		return ahead.slide(body.get_floor_normal()).normalized()
	return ahead

func _is_slope(n: Vector3) -> bool:
	return n.angle_to(Vector3.UP) <= deg_to_rad(float(bike.cfg["maxSlopeDeg"]))

# Is what the try met an obstacle? Not a slope, and not something beside or behind that the body only rests against.
# What the front wheel's drum meets is higher than all the bike rides over; a slope under it is the bike's own to
# follow (bike_pitch.gd lifts the drum with the ground).
func _in_the_way(hit: KinematicCollision3D, motion: Vector3) -> bool:
	# (Facing is asked of the drum too: backing away from a thing the drum still touches, the touch is behind the move.)
	return _faces(hit, motion) and (_on_ball(hit, Vector3.UP * LOW) or not _is_slope(hit.get_normal()))

# Resting above the ground it rolled on, on something that is not ground.
func _perched(body: CharacterBody3D) -> bool:
	return body.global_position.y - _base_y > float(_fine["perchM"]) and not (_floor_known and body.is_on_floor() and _is_slope(body.get_floor_normal()))

# Free rolling (Godot's move_and_slide): nothing is in the way but the ground.
func _roll(body: CharacterBody3D, ahead: Vector3, along: Vector3, delta: float, gravity: float) -> void:
	var before := body.global_position
	if grounded:
		var n := body.get_floor_normal()
		body.velocity = along * float(bike.speed)
		if _lost > 0 or (_floor_known and body.is_on_floor() and (near_bump() or not _is_slope(n)) and n.dot(ahead) * signf(bike.speed) > float(_fine["farSideLean"])):
			# Down the far side of an obstacle with the tyre on its edge. No steeper than pressPerSpeed against the way rolled:
			# pressed near enough straight down, Godot holds the body still on a floor, and a bike starting from rest on the
			# edge had its speed taken back every tick.
			body.velocity += Vector3.DOWN * minf(PRESS, absf(bike.speed) * PRESS_PER_SPEED)
	else:
		body.velocity = Vector3(ahead.x * bike.speed, body.velocity.y - gravity * delta, ahead.z * bike.speed)
	body.move_and_slide()
	_floor_known = true
	if grounded:
		# A wall it only brushes (too lightly for the try above) makes move_and_slide push the body off it sideways: not kept.
		var side := body.global_basis.x
		body.global_position -= side * (body.global_position - before).dot(side)
	var went := (body.global_position - before) / delta
	if not grounded:
		went.y = 0.0
	# Walls were dealt with before the move, so on the ground the speed stands unless something this small still held the
	# body up (the last of an obstacle's edge slows the body a little, not the bike). In the air a wall takes it as before.
	# Rounding up the edge of a thing, the round foot covers less ground than the wheel: that is not being held up.
	# (It was: from rest, or slowly, against a paling the speed was taken back every tick and the bike never got over.)
	var rose := body.global_position.y - before.y
	var climbing := grounded and body.is_on_floor() and rose > NO_MOVE and not _is_slope(body.get_floor_normal())
	var real := went.dot(along)
	if not grounded or (not climbing and absf(real) < absf(bike.speed) * float(_fine["heldUpShare"])):
		bike.speed = clampf(real, 0.0, bike.speed) if bike.speed >= 0.0 else clampf(real, bike.speed, 0.0)
	_since_bump += Vector2(went.x, went.z).length() * delta
	if body.is_on_floor():
		if not grounded or _is_slope(body.get_floor_normal()):
			_base_y = body.global_position.y   # landed, or rolling on real ground
		elif rose > NO_MOVE and not _settling:
			# Up the edge of something without a step (slowly enough, the round foot finds none): only onto a thing
			# to ride over, and never more than rollOverM above the ground.
			var way := (along * signf(bike.speed)).normalized()
			if _too_tall(body) or body.global_position.y - _floor_y(body) > float(bike.cfg["rollOverM"]) + STEP_SPARE \
					or (_since_bump >= float(bike.cfg["rollOverRearmM"]) and not _rollable(body, Transform3D(body.global_basis, before), way * LOOK)):
				body.global_position = before
				bike.speed = 0.0
			else:
				_bump()
		grounded = true
		_lost = 0
	elif grounded:
		_lost += 1   # off an edge: the press above finds what is just below; nothing there after two ticks = it falls
		if _lost > 2:
			grounded = false
			body.velocity.y = 0.0

# The ground a thing's height is counted from: the real ground the bike last rolled on, or what is under the front
# wheel where that is lower (the rider still up on one low thing, a higher one ahead of the front wheel).
func _floor_y(body: CharacterBody3D) -> float:
	return minf(_base_y, body.global_position.y + pitch.drop)

# Is the edge the round foot climbs higher than a bike rides over? Asked of the edge itself, where the foot touches
# it: by how high the body has got, a 14 cm thing was climbed bit by bit. The front wheel's drum never carries the
# bike up: it hangs by the ground (bike_pitch.gd), so resting on a ramp too steep it would lift the rider under it.
func _too_tall(body: CharacterBody3D) -> bool:
	for i in body.get_slide_collision_count():
		var c := body.get_slide_collision(i)
		var n := c.get_normal()
		if n.y > FLAT_NORMAL and not _is_slope(n) and (c.get_local_shape() == bike.front_ball() or c.get_position().y - _floor_y(body) > float(bike.cfg["rollOverM"]) + RISE_SLACK):
			return true
	return false

func near_bump() -> bool:
	return _since_bump < float(_fine["nearBumpM"])

# One obstacle costs speed once, however many ticks its edge takes.
func _bump() -> void:
	if _since_bump >= float(bike.cfg["rollOverRearmM"]):
		bike.speed *= float(bike.cfg["rollOverKeep"])
		bumps += 1
	_since_bump = 0.0

# Room over it: headroom, and nothing higher than rollOverM for `reach` ahead (a heap, a log or a tyre starts low and goes on up).
# Asked of the rider's body alone: it is what met the thing, the front wheel is past it already, and what the wheel
# would find that far on is a wall it has yet to reach (with that counted, the body rocked before a low thing for good).
func _rollable(body: CharacterBody3D, from: Transform3D, reach: Vector3) -> bool:
	var ball := bike.front_ball() as CollisionShape3D
	ball.disabled = true
	var free := _body_rollable(body, from, reach)
	ball.disabled = false
	return free

func _body_rollable(body: CharacterBody3D, from: Transform3D, reach: Vector3) -> bool:
	var up := Vector3.UP * (float(bike.cfg["rollOverM"]) + STEP_SPARE)
	var over := KinematicCollision3D.new()
	# Only what faces down is in the way upwards: resting against the thing's rim, Godot reports that rim here too.
	if body.test_move(from, up, over) and over.get_normal().y < 0.0:
		return false
	return not body.test_move(Transform3D(from.basis, from.origin + up), reach)

# Something low is in the way: onto it (or over it), if the body fits there and it is no higher than rollOverM.
func _ride_over(body: CharacterBody3D, motion: Vector3, hit: KinematicCollision3D) -> bool:
	if _on_ball(hit, Vector3.UP * LOW):
		return false   # the front wheel's drum met it: higher than a bike rides over
	var most := float(bike.cfg["rollOverM"])
	var floor_y := _floor_y(body)
	if hit.get_position().y - floor_y > most + RISE_SLACK:
		return false   # its edge is higher than that: not even part of the way onto it
	var from := body.global_transform
	if not _rollable(body, from, motion.normalized() * maxf(LOOK, motion.length())):
		return false   # no headroom, or it goes on up: not a thing to ride over
	var high := from
	high.origin.y += most + STEP_SPARE
	high.origin += motion
	var drop := KinematicCollision3D.new()
	if not body.test_move(high, Vector3.DOWN * (most + STEP_SPARE + float(_fine["landingReachM"])), drop) or _on_ball(drop, high.origin - from.origin):
		return false   # nothing under the body there, or it would hang by its front wheel
	var rise := high.origin.y + drop.get_travel().y - from.origin.y
	if rise > most + RISE_SLACK or from.origin.y + rise - floor_y > most + RISE_SLACK:
		return false
	if _wheel_meets(body, motion):
		return false   # the body would be lifted over it, but the front wheel, where it rolls, runs into something
	body.global_position = Vector3(high.origin.x, from.origin.y + rise, high.origin.z)
	_floor_known = false   # placed by hand: Godot's floor flags are of the tick before
	_bump()
	return true

# Does what was touched look back along the way the bike moves?
func _faces(hit: KinematicCollision3D, motion: Vector3) -> bool:
	var n := hit.get_normal()
	n.y = 0.0
	return n.length() < FLAT_NORMAL or -motion.normalized().dot(n.normalized()) > float(_fine["inTheWayShare"])

# Was it the front wheel's drum that touched? (A test_move does not say which shape; the touching point does.)
# `shift`: where the tried body stood against where it stands now.
func _on_ball(hit: KinematicCollision3D, shift: Vector3) -> bool:
	var ball := bike.front_ball() as CollisionShape3D
	var drum := ball.shape as CylinderShape3D
	var off := hit.get_position() - (ball.global_position + shift + hit.get_travel())
	return Vector2(off.x, off.z).length() <= drum.radius + TOUCH_SLACK and absf(off.y) <= drum.height * 0.5 + TOUCH_SLACK

# A wall. Squarely: up to it and stop. At a glance: the bike turns away along it and rolls on where it now points.
# Either way the body only moves along its heading, never sideways.
func _meet_wall(body: CharacterBody3D, motion: Vector3, hit: KinematicCollision3D, delta: float) -> void:
	wall_ticks += 1
	met = hit.get_collider()
	var way := motion.normalized()          # the way it travels: ahead, or back when pushed back with the feet
	var back := float(bike.speed) < 0.0
	var n := hit.get_normal()
	n.y = 0.0
	n = n.normalized() if n.length() > FLAT_NORMAL else -way
	var into := -way.dot(n)   # 1 = straight at it, 0 = along it
	if into >= float(bike.cfg["headOnShare"]):
		body.global_position += way * clampf(hit.get_travel().dot(way) - GAP, 0.0, motion.length())
		bike.speed = 0.0
		_pivot(body, -1.0 if back else 1.0, delta)
		return
	# A glance, forwards or backwards alike: the bike turns so that its way lies along the wall.
	var tangent := way - n * way.dot(n)
	tangent.y = 0.0
	var most := deg_to_rad(float(bike.cfg["deflectRateDeg"])) * delta
	var turn := clampf(way.signed_angle_to(tangent.normalized(), Vector3.UP), -most, most)
	body.rotation.y += turn
	if not back:
		var limit: float = bike.max_steer(bike.speed)
		bike.steer = clampf(float(bike.steer) + turn * float(bike.cfg["glanceBarShare"]), -limit, limit)   # the bar is knocked the same way
	into = maxf(into, 0.0)
	# What scuffing costs, but never more than sliding along the wall would have.
	bike.speed *= maxf(1.0 - float(bike.cfg["glanceScrub"]) * into, 1.0 - into * into)
	# On, the new way: turning has swung the front wheel off the wall, so there is usually room.
	way = _along(body, -body.global_basis.z) * (-1.0 if back else 1.0)
	var low := body.global_transform
	low.origin.y += LOW
	var again := KinematicCollision3D.new()
	var room := motion.length()
	if body.test_move(low, way * room, again):
		room = clampf(again.get_travel().dot(way) - GAP, 0.0, room)
	body.global_position += way * room

# Stopped squarely against something with the bar turned: the bike cannot roll on, but the turned front wheel can
# roll sideways along the thing, the bike turning about its rear wheel, until its way is a glance and it rides off.
# (Without this a thing met head-on needs two metres of backing up, and a pocket shorter than that has no way out.)
# Nothing turns if that would swing the front wheel into something.
func _pivot(body: CharacterBody3D, travel: float, delta: float) -> void:
	if absf(float(bike.steer)) < deg_to_rad(float(bike.cfg["pivotBarDeg"])):
		return
	var turn := signf(bike.steer) * travel * deg_to_rad(float(bike.cfg["pivotRateDeg"])) * delta
	body.rotation.y += turn
	if wheel_free(body):
		pivots += 1
	else:
		body.rotation.y -= turn

# Turning the bar must not swing the front wheel into a wall beside it. `shift`: the same, asked that far from where it is.
func wheel_free(body: CharacterBody3D, shift := Vector3.ZERO) -> bool:
	var q := _wheel_query(body)
	q.transform.origin += shift
	return body.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

# Does the front wheel's drum, at the height it is now, run into something on the way `motion`?
func _wheel_meets(body: CharacterBody3D, motion: Vector3) -> bool:
	var q := _wheel_query(body)
	q.motion = motion
	return body.get_world_3d().direct_space_state.cast_motion(q)[0] < 1.0

func _wheel_query(body: CharacterBody3D) -> PhysicsShapeQueryParameters3D:
	var ball := bike.front_ball() as CollisionShape3D
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = ball.shape
	q.transform = ball.global_transform
	q.collision_mask = body.collision_mask
	var skip: Array[RID] = [body.get_rid()]
	if bike.tow != null:
		skip.append((bike.tow.cart as CollisionObject3D).get_rid())
	q.exclude = skip
	return q
