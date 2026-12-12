# Stair and kerb stepping for the player (called from player.gd).
# Idea and constants (step height, camera lerp 2.5) from COGITO's step_check (MIT, Copyright (c) 2023 Phazorknight,
# see godot/THIRD_PARTY.md). Rewritten: a short ray finds the tread instead of a second capsule test, because a capsule
# touches a step edge with a tilted normal and COGITO's "flat normal" test then misses it. Stepping DOWN is Godot's own
# floor snap (floor_snap_length = stepHeight, set in player.gd); here we only smooth the camera over the drop.
extends RefCounted

const MIN_RISE := 0.05       # lower than this the capsule just rolls over it
const CAM_MAX := 0.3         # the camera never lags more than this behind the body
const FLAT_FLOOR := 0.98     # floor normal.y: we only step from flat ground (not from a ramp)
const WORLD_MASK := 1

var cam_offset := 0.0        # metres to add to the head height: a step up gives a negative value that eases back to 0

var _step_height: float
var _min_tread_y: float      # cos(max slope): the top must be at least this flat
var _cam_lerp: float
var _radius: float

func _init(cfg: Dictionary) -> void:
	_step_height = float(cfg["stepHeight"])
	_min_tread_y = cos(deg_to_rad(float(cfg["stepMaxSlopeDeg"])))
	_cam_lerp = float(cfg["stepCameraLerp"])
	_radius = float(cfg["radius"])

func is_flat_floor(body: CharacterBody3D) -> bool:
	return body.is_on_floor() and body.get_floor_normal().y >= FLAT_FLOOR

# Before move_and_slide: `motion` (horizontal, this tick) would run into something low: lift the body onto its top.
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
		var p := xf.origin + d * (_radius + 0.04)
		var q := PhysicsRayQueryParameters3D.create(
			Vector3(p.x, feet + _step_height + 0.02, p.z), Vector3(p.x, feet + MIN_RISE, p.z), WORLD_MASK, [body.get_rid()])
		var r := space.intersect_ray(q)
		if r.is_empty() or (r["normal"] as Vector3).y < _min_tread_y:
			continue
		var rise: float = (r["position"] as Vector3).y - feet
		if rise < MIN_RISE or rise > _step_height:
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
	cam_offset = clampf(cam_offset - (body.global_position.y - y_before), -CAM_MAX, CAM_MAX)
	return true

# After move_and_slide: if flat ground to flat ground dropped us a step, keep the camera where it was and ease it down.
func note_drop(body: CharacterBody3D, y_before: float, was_flat: bool) -> void:
	var dy := body.global_position.y - y_before
	if was_flat and dy < -0.03 and dy >= -(_step_height + 0.05) and is_flat_floor(body):
		cam_offset = clampf(cam_offset - dy, -CAM_MAX, CAM_MAX)

func update(delta: float) -> void:
	cam_offset = lerpf(cam_offset, 0.0, 1.0 - exp(-_cam_lerp * delta))
