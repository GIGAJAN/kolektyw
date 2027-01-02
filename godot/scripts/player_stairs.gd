# Stair and kerb walking for the player (called from player.gd).
# Over steps the feet do not hop from tread to tread: they follow a smooth line through the step edges ("glide"), so there
# is nothing to jam on, the camera has no hops to hide and the body stays standing all the way (#878).
# How: short rays find the step edges ahead, behind and beside the feet. Every edge holds the feet up at least at
# (its height - a penalty that grows with the distance): the capsule's own round bottom close to the edge, a straight
# line as steep as the stairs further away. The highest of these is where the feet are. No invisible ramps in the places.
# The older one-step lift (step_up, idea from COGITO's step_check, MIT, see godot/THIRD_PARTY.md) and snap_down stay as a
# fallback for what the rays can miss (something thinner than the probe spacing).
extends RefCounted

const MIN_RISE := 0.05       # lower than this the capsule just rolls over it
const CAM_MAX := 0.1         # the camera never lags more than this behind the body
const FLAT_FLOOR := 0.98     # floor normal.y: the fallback only steps from flat ground (not from a ramp)
const WORLD_MASK := 1

const PROBE := 0.05          # spacing of the rays along a probe line (a rail thinner than this could slip between them)
const REACH := 0.7           # how far ahead and behind the line of a step is felt (a 0.4 m kerb starts to lift here)
const SIDE_ANGLES := [45.0, -45.0, 90.0, -90.0, 135.0, -135.0]  # beside the walking line only the round bottom counts
const EDGE_JUMP := 0.03      # a rise this big within a few millimetres is a step edge (a ramp is not)
const CLEARANCE := 0.005     # the feet ride this much above what the edges ask, so the capsule does not scrape them
const FREE_LIFT := 0.02      # m: how far unstick() raises the body off the floor to feel what really blocks it
const SUNK := 0.003          # m: feet deeper than this in the floor are put back on it (less is ordinary contact)
const FIT_MARGIN := 0.03    # m: _fits() asks with a body this much slimmer, so a wall the player already touches does not count
const MIN_TREAD := 0.15      # m: a tread with the next riser closer than this is no stair, only a ledge under a low wall
const MAX_SLANT := 52.0       # degrees between the wanted way and straight at a step: up to here _next_step() helps
const LIFT_FROM := 0.008     # less lift than this is plain ground: ordinary physics
const DEFAULT_SLOPE := 0.65  # of the line over a single edge (kerb, first and last step)
const MIN_SLOPE := 0.45
const MAX_SLOPE := 0.85

var cam_offset := 0.0        # metres to add to the head height: a fallback step gives a small value that eases back to 0
var active := false          # the feet are held by step edges this tick: standing, although Godot says "in the air"

var _step_height: float
var _min_tread_y: float      # cos(max slope): the top must be at least this flat
var _cam_lerp: float
var _radius: float
var _climb_speed: float      # fastest the feet go up or down on steps, m/s (it also caps the pace on steep stairs)
var _slope := DEFAULT_SLOPE
var _dir := Vector3.FORWARD  # the last walking direction: the probe line while standing
var _wish := Vector3.ZERO    # where the keys point this tick; the speed itself turns from tick to tick while sliding along a wall
var _near: PhysicsShapeQueryParameters3D  # "is anything standing around the feet?", asked before the rays
var _torso: PhysicsShapeQueryParameters3D  # the body above the height of one more step, for _fits()
var _toes: PhysicsShapeQueryParameters3D  # room for the foot below that height, for _fits()

func _init(cfg: Dictionary) -> void:
	_step_height = float(cfg["stepHeight"])
	_min_tread_y = cos(deg_to_rad(float(cfg["stepMaxSlopeDeg"])))
	_cam_lerp = float(cfg["stepCameraLerp"])
	_radius = float(cfg["radius"])
	_climb_speed = float(cfg["stairClimbSpeed"])
	var around := BoxShape3D.new()
	around.size = Vector3(REACH * 2.0, _step_height - EDGE_JUMP, REACH * 2.0)
	_near = PhysicsShapeQueryParameters3D.new()
	_near.shape = around
	_near.collision_mask = WORLD_MASK
	_torso = _cylinder(_radius - FIT_MARGIN, 0.5)
	_toes = _cylinder(MIN_TREAD, _step_height - EDGE_JUMP)

func _cylinder(radius: float, height: float) -> PhysicsShapeQueryParameters3D:
	var shape := CylinderShape3D.new()
	shape.radius = radius
	shape.height = height
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape
	q.collision_mask = WORLD_MASK
	return q

# Jumping, falling, climbing or a teleport: forget the stairs under the feet.
func stop() -> void:
	active = false
	_slope = DEFAULT_SLOPE

# Instead of move_and_slide while standing: if step edges hold the feet, move the body over them and return true.
# False = plain ground, nothing was done. `wish` = where the keys point, see _next_step().
func walk(body: CharacterBody3D, delta: float, wish := Vector3.ZERO) -> bool:
	_wish = wish.normalized()
	var flat := Vector3(body.velocity.x, 0.0, body.velocity.z)
	if flat.length() > 0.05:
		_dir = flat.normalized()
	elif not active:
		return false  # standing still on plain ground
	if active:  # not faster than the feet can climb: a sprint up steep stairs is a little slower
		flat = flat.limit_length(_climb_speed / _slope)
	var space := body.get_world_3d().direct_space_state
	var target := _feet_height(space, body, body.global_position + flat * delta)
	if is_nan(target):
		stop()
		return false
	active = true
	var y := move_toward(body.global_position.y, target, _climb_speed * delta)
	var up := y - body.global_position.y
	if up > 0.0 and body.test_move(body.global_transform, Vector3.UP * up):
		stop()  # no headroom: leave it to ordinary physics
		return false
	body.velocity = flat
	var snap := body.floor_snap_length
	body.floor_snap_length = 0.0  # the snap would pull the feet back down onto the tread
	if up > 0.0:  # up first, then along: the other way round scrapes the edge we are climbing
		body.global_position.y = y
		body.move_and_slide()
		body.global_position.y = y
	else:
		body.move_and_slide()
		body.global_position.y = y
	body.floor_snap_length = snap
	body.velocity.y = 0.0
	return true

# Where the feet belong at `at` (the body's position after this tick), or NAN when no step edge lifts them.
func _feet_height(space: PhysicsDirectSpaceState3D, body: CharacterBody3D, at: Vector3) -> float:
	var skip: Array[RID] = [body.get_rid()]
	# Look further down than up: going down fast, the feet can be a little behind the line.
	var ground := _ground(space, skip, at, body.global_position.y, _step_height * 2.0)
	if is_nan(ground):
		return NAN
	# Open floor has nothing to stand on around the feet: one cheap question instead of seventy rays.
	_near.transform = Transform3D(Basis.IDENTITY, Vector3(at.x, ground + EDGE_JUMP + (_step_height - EDGE_JUMP) * 0.5, at.z))
	_near.exclude = skip
	if space.intersect_shape(_near, 1).is_empty():
		return NAN
	var feet := ground
	var hold := ground  # by ledges too narrow to stand on: they keep the feet from sinking past them, but never lift them (#1302)
	var most := ground + _step_height  # the feet go no higher than one step above what is under the middle of the body, except:
	var slope := 0.0
	var lines: Array = []
	for d: Vector3 in [_dir, -_dir]:  # along the walking line: find the edges and how steep the flight is
		var edges := _edges(space, skip, at, d, ground, REACH)
		if edges.size() > 1:
			var run: float = edges[1].x - edges[0].x
			if run > PROBE * 0.5 and slope == 0.0 and edges[0].z + edges[1].z == 0.0:
				slope = clampf((edges[1].y - edges[0].y) / run, MIN_SLOPE, MAX_SLOPE)
		lines.append(edges)
	if slope > 0.0:
		_slope = slope
	var touch := _radius * _slope / sqrt(1.0 + _slope * _slope)  # where the round bottom is as steep as the line
	for edges: Array[Vector3] in lines:
		for e in edges:
			if e.z > 0.0:
				hold = maxf(hold, _held(e, touch))
			else:
				feet = maxf(feet, _held(e, touch))
				if edges == lines[0]:
					most = maxf(most, _next_step(space, skip, at, _dir, e, ground, _held(e, touch)))
	for a: float in SIDE_ANGLES:
		# Walking into a step at a slant: its slant rays draw the line too. Walking past something: only the round bottom.
		var toward: bool = (absf(a) < 90.0 and not (lines[0] as Array).is_empty()) or (absf(a) > 90.0 and not (lines[1] as Array).is_empty())
		var d := _dir.rotated(Vector3.UP, deg_to_rad(a))
		for e in _edges(space, skip, at, d, ground, REACH if toward else _radius):
			var h := _held(e, touch) if toward else e.y - _round(e.x) + CLEARANCE
			if e.z > 0.0:
				hold = maxf(hold, h)
			else:
				feet = maxf(feet, h)
				if absf(a) < 90.0:
					most = maxf(most, _next_step(space, skip, at, d, e, ground, h))
	feet = minf(maxf(feet, minf(hold, body.global_position.y)), most)
	return feet if feet - ground > LIFT_FROM else NAN

# The height an edge (distance, height, narrow) holds the feet at: round bottom up to `touch`, the straight line further out.
func _held(e: Vector3, touch: float) -> float:
	return e.y - _round(minf(e.x, touch)) - _slope * maxf(0.0, e.x - touch) + CLEARANCE

# On steep stairs (the old signal box: 32 cm up, 31 cm deep) the body leans on the second step before its middle is over the first one.
# Then one step above the ground is too low to pass and the player stood still (#1310): the feet may go as high as that second step
# holds them. Only for the player and steps ahead (straight on or at 45 degrees): nothing behind or beside has to be passed. _edges() has already
# found it to be a step of its own, no more than a step above the one before, with room to stand.
# At a sharper slant than MAX_SLANT it stays as it was: squeezed along a side wall the rays see the step only now and then, and the feet
# would tremble halfway up. Without a wish (keys let go, or a guard, who walks on his own mesh: he got caught on other steps) likewise.
func _next_step(space: PhysicsDirectSpaceState3D, skip: Array[RID], at: Vector3, d: Vector3, e: Vector3, ground: float, held: float) -> float:
	if _wish == Vector3.ZERO or e.y - ground <= _step_height + 0.02:
		return -INF
	var from := Vector3(at.x, e.y - EDGE_JUMP * 0.5, at.z)  # the face of the step, just under its edge
	var face := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + d * (e.x + PROBE), WORLD_MASK, skip))
	if face.is_empty():
		return -INF
	var into := -(face["normal"] as Vector3)
	if e.x * d.dot(into) > _radius + 0.02:  # straight across to the step, not along the ray: the body does not touch it yet
		return -INF
	return held if into.dot(_wish) > cos(deg_to_rad(MAX_SLANT)) else -INF

# How far below an edge `d` metres away the capsule's round bottom rests on it.
func _round(d: float) -> float:
	return _radius - sqrt(maxf(0.0, _radius * _radius - d * d))

# Top of walkable ground under (at.x, at.z), at most a step above `ref` (and `down` below). NAN: a wall, a hole or too steep.
func _ground(space: PhysicsDirectSpaceState3D, skip: Array[RID], at: Vector3, ref: float, down := 0.0) -> float:
	var q := PhysicsRayQueryParameters3D.create(Vector3(at.x, ref + _step_height + 0.02, at.z),
		Vector3(at.x, ref - (down if down > 0.0 else _step_height) - 0.02, at.z), WORLD_MASK, skip)
	q.hit_from_inside = true  # a ray that starts inside a block is a wall, not the floor underneath it
	var r := space.intersect_ray(q)
	if r.is_empty() or (r["normal"] as Vector3).y < _min_tread_y:
		return NAN
	return (r["position"] as Vector3).y

# The step edges going up along `dir` from `at`: Vector3(distance, height of the tread behind the edge, 1 = too narrow to stand on).
func _edges(space: PhysicsDirectSpaceState3D, skip: Array[RID], at: Vector3, dir: Vector3, ground: float, reach: float) -> Array[Vector3]:
	var out: Array[Vector3] = []
	var h := ground
	var stand := ground  # the last height there is room to stand at: the next step is taken from there, not from a narrow ledge
	var from := 0.0
	while from < reach - 0.001:
		var to := minf(from + PROBE, reach)
		var top := _ground(space, skip, at + dir * to, h)
		if is_nan(top):
			break
		var narrow := h > stand + EDGE_JUMP and top > h - EDGE_JUMP  # still on a narrow ledge
		if top - h > EDGE_JUMP:
			var lo := from
			var hi := to
			var low := h
			var high := top
			for i in 5:  # close in on the edge (to about 3 mm)
				var mid := (lo + hi) * 0.5
				var y := _ground(space, skip, at + dir * mid, h)
				if is_nan(y):
					break
				if y - h > EDGE_JUMP:
					hi = mid
					high = y
				else:
					lo = mid
					low = y
			if high - low > EDGE_JUMP:
				if high - stand > _step_height + 0.02:  # the same slack as in _ground()
					break  # a wall, though the ledge in front of it is less than a step lower
				var tread := at + dir * (hi + 0.01)
				narrow = not _fits(space, skip, Vector3(tread.x, high, tread.z))
				out.append(Vector3(hi, high, 1.0 if narrow else 0.0))
		if not narrow:
			stand = top
		h = top
		from = to
	return out

# Is the top at `on` a step: could the player stand there? A foundation sticking out 10 cm under a wall is not: taken for a step it
# lifted the player for a moment and dropped them again (#1302). A wall pushes the body away: standing on a stair beside a side wall
# it is still over the tread, on a narrow ledge it is pushed off it. What is no higher than one more step may be the next tread, so it
# only has to leave room for the foot (a 0.6 m wall behind a 0.12 m ledge is no flight of stairs).
func _fits(space: PhysicsDirectSpaceState3D, skip: Array[RID], on: Vector3) -> bool:
	return _room(space, skip, on, _toes, EDGE_JUMP + 0.01) and _room(space, skip, on, _torso, _step_height + 0.02)

# Is there room over the tread at `on` for the cylinder `q`, its bottom `from` above the tread?
func _room(space: PhysicsDirectSpaceState3D, skip: Array[RID], on: Vector3, q: PhysicsShapeQueryParameters3D, from: float) -> bool:
	var shape := q.shape as CylinderShape3D
	var up := from + shape.height * 0.5
	q.exclude = skip
	var at := on
	for i in 3:  # a corner has two walls: out of one, then out of the other
		q.transform.origin = at + Vector3.UP * up
		var hit := space.get_rest_info(q)
		if hit.is_empty():
			return true
		var away := at - (hit["point"] as Vector3)
		away.y = 0.0
		var d := away.length()
		if d < 0.001:
			return false
		at += away / d * (shape.radius - d + 0.005)
		var ground := _ground(space, skip, at, on.y)
		if is_nan(ground) or ground < on.y - EDGE_JUMP:
			return false
	return false

func is_flat_floor(body: CharacterBody3D) -> bool:
	return body.is_on_floor() and body.get_floor_normal().y >= FLAT_FLOOR

# Fallback, before move_and_slide: `motion` (horizontal, this tick) would run into something low: lift the body onto its top.
# Returns the lift in metres (0 = nothing done).
func step_up(body: CharacterBody3D, motion: Vector3) -> float:
	motion.y = 0.0
	if motion.length() < 0.0005 or not is_flat_floor(body):
		return 0.0
	var xf := body.global_transform
	var hit := KinematicCollision3D.new()
	if not body.test_move(xf, motion, hit) or hit.get_normal().y > 0.7:
		return 0.0  # free to walk (or a floor-like face): nothing to climb
	# Where is the top of the thing? Probe a ray down just inside it, along the motion and along the face we bumped.
	var dirs: Array[Vector3] = [motion.normalized()]
	var face := Vector3(-hit.get_normal().x, 0.0, -hit.get_normal().z)
	if face.length() > 0.1:
		dirs.append(face.normalized())
	var space := body.get_world_3d().direct_space_state
	var feet := xf.origin.y
	for d in dirs:
		var r := {}
		for past in [0.04, 0.005]:  # the second, nearer probe catches something thinner than the first one reaches past
			var p: Vector3 = xf.origin + d * (_radius + float(past))
			var q := PhysicsRayQueryParameters3D.create(
				Vector3(p.x, feet + _step_height + 0.02, p.z), Vector3(p.x, feet + MIN_RISE, p.z), WORLD_MASK, [body.get_rid()])
			r = space.intersect_ray(q)
			if not r.is_empty():
				break
		if r.is_empty() or (r["normal"] as Vector3).y < _min_tread_y:
			continue
		var rise: float = (r["position"] as Vector3).y - feet
		if rise < MIN_RISE or rise > _step_height:
			continue
		if not _fits(space, [body.get_rid()], r["position"]):
			continue
		# Room to go up, and the wall must not go on above the step (a tall wall behind a low step stays a wall).
		if body.test_move(xf, Vector3.UP * rise):
			continue
		var raised := xf
		raised.origin.y += rise + 0.002
		var again := KinematicCollision3D.new()
		if body.test_move(raised, motion, again) and again.get_normal().y < 0.7:
			continue
		body.global_position.y += rise + 0.002
		cam_offset = clampf(cam_offset - rise, -CAM_MAX, CAM_MAX)
		return rise
	return 0.0

# After move_and_slide that started at `from` and wanted `motion` (horizontal, this tick): Godot sometimes blocks a capsule that rubs
# along a wall or railing at the foot or head of a ramp, but reports only the floor, so the body has nothing to slide along and stands
# still. Then: a hair up, along (now the wall is felt, slide on it), and down again.
func unstick(body: CharacterBody3D, from: Vector3, motion: Vector3) -> void:
	motion.y = 0.0
	var moved := body.global_position - from
	moved.y = 0.0
	if motion.length() < 0.005 or moved.length() > motion.length() * 0.05 or body.get_slide_collision_count() == 0:
		return
	for i in body.get_slide_collision_count():
		if body.get_slide_collision(i).get_normal().y < _min_tread_y:
			return  # a real wall was felt: standing still is right
	# Headroom is asked from the raised place: a sweep up from here is blocked by the same false contact.
	if body.test_move(body.global_transform.translated(Vector3.UP * FREE_LIFT), Vector3.UP * 0.001):
		return
	body.global_position.y += FREE_LIFT
	for i in 3:
		var hit := body.move_and_collide(motion)
		if hit == null:
			break
		motion = hit.get_remainder().slide(hit.get_normal())
		motion.y = maxf(motion.y, 0.0)  # a ramp may lift us, nothing pushes us into the floor
	body.move_and_collide(Vector3.DOWN * FREE_LIFT)
	body.apply_floor_snap()
	out_of_floor(body, from.y)

# Godot's floor snap (inside move_and_slide and apply_floor_snap) can miss the floor while the capsule is pressed a little into
# a wall: for one tick the feet end up to 0.2 m under the floor, and the camera blinks (#1248). Solid ground in the middle of
# the body, above the feet, is always that: put the feet back on it.
func out_of_floor(body: CharacterBody3D, y_before: float) -> void:
	if not body.is_on_floor():
		return  # in the air nothing snaps
	var pos := body.global_position
	var q := PhysicsRayQueryParameters3D.create(
		Vector3(pos.x, maxf(pos.y, y_before) + _radius, pos.z), pos, WORLD_MASK, [body.get_rid()])
	var r := body.get_world_3d().direct_space_state.intersect_ray(q)
	if r.is_empty() or (r["normal"] as Vector3).y < _min_tread_y:
		return
	var ground: float = (r["position"] as Vector3).y
	if ground - pos.y > SUNK:
		body.global_position.y = ground

# After move_and_slide, when we were walking on flat ground and are now in the air: the capsule's round bottom slides off
# a step edge and would fall (and Godot's floor snap fails on that edge's steep normal). If flat ground lies within one
# step below, put the feet on it. Returns true if snapped (the body counts as standing).
func snap_down(body: CharacterBody3D, y_before: float) -> bool:
	var pos := body.global_position
	var q := PhysicsRayQueryParameters3D.create(
		pos + Vector3.UP * 0.05, pos + Vector3.DOWN * (_step_height + 0.05), WORLD_MASK, [body.get_rid()])
	var r := body.get_world_3d().direct_space_state.intersect_ray(q)
	if r.is_empty() or (r["normal"] as Vector3).y < _min_tread_y:
		return false
	var ground: float = (r["position"] as Vector3).y
	if pos.y - ground > _step_height + 0.02 or pos.y - ground < 0.02:
		return false
	body.global_position.y = ground + 0.002
	body.velocity.y = 0.0
	body.apply_floor_snap()  # settle the last millimetres so is_on_floor() is true again
	out_of_floor(body, ground)
	cam_offset = clampf(cam_offset - (body.global_position.y - y_before), -CAM_MAX, CAM_MAX)
	return true

# After move_and_slide: if flat ground to flat ground dropped us a step, keep the camera where it was and ease it down.
func note_drop(body: CharacterBody3D, y_before: float, was_flat: bool) -> void:
	var dy := body.global_position.y - y_before
	if was_flat and dy < -0.03 and dy >= -(_step_height + 0.05) and is_flat_floor(body):
		cam_offset = clampf(cam_offset - dy, -CAM_MAX, CAM_MAX)

func update(delta: float) -> void:
	cam_offset = lerpf(cam_offset, 0.0, 1.0 - exp(-_cam_lerp * delta))
