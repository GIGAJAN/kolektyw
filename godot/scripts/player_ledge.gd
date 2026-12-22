# Ledge climbing for the player (Space at a ledge: pull yourself up and over; called from player.gd).
# The tests are ported from Thief Controller's clamber_manager.gd (MIT, Copyright (c) 2020 Alex Nagel, see godot/THIRD_PARTY.md):
# a ray down from above the reach finds the top, a body-sized shape checks there is room, an under-shape check
# finds vents (a gap only a crouched body fits). The numbers and the two-part movement (up, then over) are our own JS
# game's tryLedge/ledgeStep (src/raid/playerControls.js). A body with the meta "no_climb" is never grabbed (depot boost ledge).
extends RefCounted

const WORLD_MASK := 1 | (1 << 3)   # world + friends (physics layer 4): a crouching friend is a ledge (net_avatar.gd)
const SKIN := 0.03           # capsule probes are this much thinner and lifted, so they don't touch the thing they test
const DEEP := 0.45           # a top at least this deep is stood on
const MIN_WALL := 0.15       # a top at least this deep (a low wall) is climbed over; thinner = a rail or a pipe
const MAX_DROP := 1.6        # vaulting a wall: the far side's ground must be at most this far below its top (under the 1.8 m reach, so you can climb back)

var active := false
var rest := 0.0              # seconds left before the next grab is allowed
var eye := 0.0               # eye height while climbing (player.gd copies it)
var finished_stand := true   # after the climb: stand, or stay crouched (a low ceiling, a vent)

var _min_rise: float
var _reach: float
var _time: float
var _time_per_m: float
var _rest_time: float
var _quick_below: float
var _radius: float
var _headroom: float
var _eye_stand: float
var _eye_crouch: float

var _from := Vector3.ZERO
var _to := Vector3.ZERO      # feet position at the end
var _feet0 := 0.0
var _top := 0.0
var _eye0 := 0.0
var _t := 0.0
var _duration := 1.0
var _quick := false
var _probe := CapsuleShape3D.new()

func _init(cfg: Dictionary) -> void:
	_min_rise = float(cfg["ledgeMinRise"])
	_reach = float(cfg["ledgeReach"])
	_time = float(cfg["ledgeTime"])
	_time_per_m = float(cfg["ledgeTimePerM"])
	_rest_time = float(cfg["ledgeRest"])
	_quick_below = float(cfg["ledgeQuickBelow"])
	_radius = float(cfg["radius"])
	_headroom = float(cfg["headroom"])
	_eye_stand = float(cfg["eyeHeight"])
	_eye_crouch = float(cfg["crouchEyeHeight"])

func tick_rest(delta: float) -> void:
	rest = maxf(0.0, rest - delta)

# Is there a ledge ahead? `launch_y` = feet height where they last left the ground (the reach counts from there).
# Returns {} or {to: Vector3 (feet at the end), top: float, stand: bool}.
func find(body: CharacterBody3D, forward: Vector3, launch_y: float) -> Dictionary:
	forward.y = 0.0
	if forward.length() < 0.1:
		return {}
	forward = forward.normalized()
	var space := body.get_world_3d().direct_space_state
	var pos := body.global_position
	var max_top := launch_y + _reach
	var min_top := pos.y + _min_rise
	if max_top <= min_top:
		return {}
	# 1. The edge: the first point ahead of the body whose highest surface (below the reach) is a flat, grabbable top.
	var d0 := -1.0
	var top := 0.0
	var top_hit := {}
	var d := _radius + 0.02
	while d <= _radius + 0.5:
		var p := pos + forward * d
		var hit := _ray(space, body, Vector3(p.x, max_top + 0.05, p.z), Vector3(p.x, min_top, p.z))
		if not hit.is_empty() and (hit["normal"] as Vector3).y > 0.7 and not _no_climb(hit) \
				and (hit["position"] as Vector3).y <= max_top and (hit["position"] as Vector3).y >= min_top:
			d0 = d
			top = (hit["position"] as Vector3).y
			top_hit = hit
			break
		d += 0.06
	if d0 < 0.0:
		return {}
	# Not the thing we stand on (a crate top is not a ledge of the crate), unless it is a big all-in-one level mesh.
	if body.is_on_floor():
		var under := _ray(space, body, pos + Vector3.UP * 0.1, pos + Vector3.DOWN * 0.3)
		if not under.is_empty() and under["rid"] == top_hit["rid"] and under["shape"] == top_hit["shape"] \
				and not _is_trimesh(top_hit):
			return {}
	# 2. How deep is the top? A deep top: stand on it. A wall top (MIN_WALL..DEEP): go over it and drop down the far
	# side (a low wall, #451). Thinner (a rail, a pipe, a sill) or narrow sideways (a rail lying along the view): no grab.
	var side := Vector3(-forward.z, 0.0, forward.x) * (_radius * 0.7)
	var depth := 0.0
	for i in range(1, int(round(DEEP / 0.05)) + 1):   # integer steps: adding 0.05 nine times gives 0.4499.., which read every crate as a wall
		var dd := i * 0.05
		if not _supported(space, body, pos + forward * (d0 + dd), top):
			break
		depth = dd
	if depth < MIN_WALL:
		return {}
	var mid := pos + forward * (d0 + minf(depth, _radius) * 0.5)
	if not _supported(space, body, mid + side, top) or not _supported(space, body, mid - side, top):
		return {}
	var over := depth < DEEP - 0.01
	var td := d0 + _radius + 0.08 if not over else d0 + depth + _radius + 0.06
	var to := pos + forward * td
	to.y = top
	# 3. Room: a standing body on top (else a crouched one: vents, low ceilings), a clear shaft up the wall and nothing in the way.
	var stand := not _blocked(space, body, to, _eye_stand, _radius - SKIN)
	if not stand and _blocked(space, body, to, _eye_crouch, _radius - SKIN):
		return {}
	if over:  # the far side must have ground within a safe drop, or this is a parapet over a pit: no vault
		var below := _ray(space, body, to + Vector3.UP * 0.05, to + Vector3.DOWN * MAX_DROP)
		if below.is_empty():
			return {}
	if _blocked_tall(space, body, pos, pos.y, top + _eye_crouch):
		return {}
	for k in [0.35, 0.7]:
		var m := pos.lerp(to, k)
		m.y = top
		if _blocked(space, body, m, _eye_crouch, _radius - SKIN):
			return {}
	return {"to": to, "top": top, "stand": stand}

# `time_factor`: hurt legs pull you up slower (player_health.gd).
func start(body: CharacterBody3D, found: Dictionary, eye_now: float, time_factor := 1.0) -> void:
	_from = body.global_position
	_to = found["to"]
	_feet0 = _from.y
	_top = found["top"]
	_eye0 = eye_now
	eye = eye_now
	finished_stand = bool(found["stand"])
	var rise := _top - _feet0
	_quick = rise < _quick_below  # a low obstacle: hop over it, no long hang
	_duration = (_time + _time_per_m * maxf(0.0, rise)) * (0.7 if _quick else 1.0) * time_factor
	var health := body.get_node_or_null("Health")
	if health != null:
		_duration /= float(health.arm_climb_factor())  # hurt arms (#766)
	_t = 0.0
	active = true

# Moves the body along the climb. Returns true on the tick it ends.
func step(body: CharacterBody3D, delta: float) -> bool:
	_t = minf(1.0, _t + delta / _duration)
	var split := 0.45 if _quick else 0.6  # first part: up the face; second: over the edge and stand up
	var hang := minf(_eye_crouch - 0.15, _eye0)
	var end_eye := _eye_stand if finished_stand else _eye_crouch
	var pos := _from
	if _t < split:
		var k := _smooth(_t / split)
		pos.y = lerpf(_feet0, _top, k)
		eye = lerpf(_eye0, hang, k)
		pos = pos.lerp(Vector3(_to.x, pos.y, _to.z), 0.08 * sin(PI * k))  # lean in a little towards the wall
	else:
		var k := _smooth((_t - split) / (1.0 - split))
		pos = Vector3(lerpf(_from.x, _to.x, k), _top, lerpf(_from.z, _to.z, k))
		eye = lerpf(hang, end_eye, k)
	body.global_position = pos
	if _t >= 1.0:
		body.global_position = Vector3(_to.x, _top + 0.003, _to.z)
		eye = end_eye
		active = false
		rest = _rest_time
		return true
	return false

func _smooth(k: float) -> float:
	return k * k * (3.0 - 2.0 * k)

func _ray(space: PhysicsDirectSpaceState3D, body: CharacterBody3D, from: Vector3, to: Vector3) -> Dictionary:
	return space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to, WORLD_MASK, [body.get_rid()]))

# Is there a flat surface at the top's height at `at` (xz)?
func _supported(space: PhysicsDirectSpaceState3D, body: CharacterBody3D, at: Vector3, top: float) -> bool:
	var sup := _ray(space, body, Vector3(at.x, top + 0.3, at.z), Vector3(at.x, top - 0.3, at.z))
	return not sup.is_empty() and (sup["position"] as Vector3).y >= top - 0.04

func _no_climb(hit: Dictionary) -> bool:
	var c := hit.get("collider") as Object
	return c != null and c.has_meta("no_climb")

func _is_trimesh(hit: Dictionary) -> bool:
	var c := hit.get("collider") as CollisionObject3D
	if c == null:
		return false
	var owner_id := c.shape_find_owner(int(hit["shape"]))
	return owner_id >= 0 and c.shape_owner_get_shape(owner_id, 0) is ConcavePolygonShape3D

# Would a body (eye height `eye_h`) with its feet at `feet` hit anything?
func _blocked(space: PhysicsDirectSpaceState3D, body: CharacterBody3D, feet: Vector3, eye_h: float, rad: float) -> bool:
	return _blocked_tall(space, body, feet, feet.y, feet.y + eye_h + _headroom, rad)

# A capsule from `y0` up to `y1` over the xz of `at` (the shaft you climb through is as tall as the climb).
func _blocked_tall(space: PhysicsDirectSpaceState3D, body: CharacterBody3D, at: Vector3, y0: float, y1: float,
		rad: float = -1.0) -> bool:
	_probe.radius = (_radius - SKIN) if rad < 0.0 else rad
	var h := maxf(_probe.radius * 2.0 + 0.01, y1 - y0 - SKIN)
	_probe.height = h
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = _probe
	q.transform = Transform3D(Basis.IDENTITY, Vector3(at.x, y0 + SKIN + h * 0.5, at.z))
	q.collision_mask = WORLD_MASK
	q.exclude = [body.get_rid()]
	return not body.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()
