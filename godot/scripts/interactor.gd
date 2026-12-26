# The player's "look at it and press E": every physics tick one ray from the camera finds the Interactable
# under the crosshair (walls block it), and E uses it. Hold-type ones fill `progress` (0..1) while E is held.
# Created by player.gd; the HUD (interact_hud.gd) only reads `aimed` and `progress`.
extends Node

const GameData := preload("res://scripts/game_data.gd")
const InteractableScript := preload("res://scripts/interactable.gd")
const MoveProfile := preload("res://scripts/move_profile.gd")

const RAY_LENGTH := 5.0
const WORLD_LAYER := 1
const MAX_SKIPS := 4  # trigger zones in the way are skipped this many times

var aimed: InteractableScript = null
var progress := 0.0  # 0..1 of the hold in progress (0 when idle)

var _camera: Camera3D
var _body: CollisionObject3D
var _reach := 2.2
var _buffer_s := 0.0
var _buffer := -1.0       # seconds an E press with nothing to use is still waiting
var _cool := 0.0          # just used something: a second tap must not grab whatever comes up next
var _was_climbing := false
var _was_pressed := false
var _holding: InteractableScript = null
var _hold_time := 0.0
var _query := PhysicsRayQueryParameters3D.new()
var _exclude: Array[RID] = []

func setup(camera: Camera3D, body: CollisionObject3D) -> void:
	_camera = camera
	_body = body
	_reach = float(((GameData.load_data("godot_tuning")).get("interact", {}) as Dictionary).get("reachM", 2.2))
	var cfg := MoveProfile.numbers()
	_buffer_s = float(cfg["eBuffer"])
	_query.collide_with_areas = true
	_query.collide_with_bodies = true
	_query.collision_mask = WORLD_LAYER | WorldLayers.MESH | InteractableScript.INTERACT_LAYER
	# A key held from before (walking through a door with E down) must not use the next thing at once.
	_was_pressed = Input.is_action_pressed("interact")

func _physics_process(delta: float) -> void:
	if _camera == null:
		return
	# A guard's open hand has E (#1117, npc/bribe_hud.gd): nothing under the crosshair is used meanwhile.
	if _body.has_meta(&"bribe_offer"):
		_drop_aimed()
		_buffer = -1.0
		_was_pressed = Input.is_action_pressed("interact")
		return
	_set_aimed(_find_target())
	var pressed := Input.is_action_pressed("interact")
	var just := pressed and not _was_pressed
	_was_pressed = pressed
	# E a moment before the prompt shows still counts, once, for the first thing that comes up (#1084).
	_buffer -= delta
	_cool -= delta
	var climbing: bool = _body.get("ladder_active") == true
	if climbing or _was_climbing:
		_buffer = -1.0  # that press was for the ladder (let go: it must not grab it again)
	elif just:
		_buffer = _buffer_s if aimed == null and _cool <= 0.0 else -1.0
		if aimed != null:
			_cool = _buffer_s * 2.0
	elif aimed != null and _buffer > -0.001:
		_buffer = -1.0
		just = true
		_cool = _buffer_s * 2.0
		if aimed.hold_seconds <= 0.0:
			aimed.used.emit()
			_was_climbing = climbing
			return
	_was_climbing = climbing
	if aimed == null or not pressed:
		_holding = null
		_hold_time = 0.0
		progress = 0.0
		return
	if aimed.hold_seconds <= 0.0:
		if just:
			aimed.used.emit()
		return
	if just:
		_holding = aimed
		_hold_time = 0.0
	if _holding != aimed:
		progress = 0.0
		return
	_hold_time += delta
	progress = clampf(_hold_time / aimed.hold_seconds, 0.0, 1.0)
	if progress >= 1.0:
		var done := aimed
		_holding = null
		_hold_time = 0.0
		progress = 0.0
		# E is still down: _holding stays null, so it takes a new press to hold again.
		done.used.emit()

func _set_aimed(target: InteractableScript) -> void:
	if target == aimed:
		return
	if aimed != null:
		aimed.is_aimed = false
		aimed.tree_exiting.disconnect(_drop_aimed)
	aimed = target
	if aimed != null:
		aimed.is_aimed = true
		aimed.tree_exiting.connect(_drop_aimed)

# The aimed thing is leaving the tree (picked up, taken by a friend, gone with its place): let go now, while it
# still exists. A freed one compares equal to null, so the next ray would never clear it (#1029).
func _drop_aimed() -> void:
	_set_aimed(null)
	_holding = null
	_hold_time = 0.0
	progress = 0.0

# One ray straight ahead; non-interactable areas (trigger zones) are skipped, walls stop it.
func _find_target() -> InteractableScript:
	var origin := _camera.global_position
	_query.from = origin
	_query.to = origin - _camera.global_transform.basis.z * RAY_LENGTH
	_exclude.clear()
	_exclude.append(_body.get_rid())
	var space := _camera.get_world_3d().direct_space_state
	for i in MAX_SKIPS + 1:
		_query.exclude = _exclude
		var hit := space.intersect_ray(_query)
		if hit.is_empty():
			return null
		var collider: Object = hit["collider"]
		if collider is InteractableScript:
			var it := collider as InteractableScript
			var reach := it.max_distance if it.max_distance > 0.0 else _reach
			if it.enabled and origin.distance_to(hit["position"]) <= reach:
				# The one gate for cuffed hands (cuffs.gd): everything is refused unless the thing says otherwise.
				if _body.has_method("may_use") and not _body.call("may_use", it):
					return null
				return it
			return null
		if collider is Area3D:
			_exclude.append(hit["rid"])
			continue
		return null  # a wall or a prop
	return null
