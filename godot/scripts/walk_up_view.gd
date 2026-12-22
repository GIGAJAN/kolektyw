# Walking up to a thing in the live place and using it (#681): the view leaves your head, stops in front of the thing, the torch
# is the cursor, words stand at the bottom. The game may be paused meanwhile (the owner decides). The same walk as the wall
# map's (wall_map_view.gd), for any thing: put this node where the thing is, turned the way it faces (+z towards you).
# Picking and values: world_screen.gd (its header says what a control is). Numbers: the thing's block in data (walk, pose, arc, torch, caption).
extends Node3D

signal picked(id: String)
signal focus_changed(id: String)
signal arrived
signal left

const WorldScreen := preload("res://scripts/world_screen.gd")
const Caption := preload("res://scripts/world_caption.gd")
const BEAM := preload("res://materials/title/beam_spot.png")

var screen: WorldScreen     # null while you walk about
var caption: Caption
var _cfg: Dictionary
var _camera: Camera3D
var _torch: SpotLight3D
var _aim := Vector3.ZERO
var _t := 0.0
var _arc := 0.0
var _player: Node3D
var _eyes: Camera3D         # the player's own camera
var _was_lit := false
var _hidden: Array[CanvasLayer] = []

func setup(cfg: Dictionary) -> void:
	_cfg = cfg
	process_priority = 1    # after world_screen.gd, which puts the camera on a straight line
	_camera = Camera3D.new()
	_camera.near = 0.03
	add_child(_camera)
	var t: Dictionary = _cfg["torch"]
	_torch = SpotLight3D.new()
	_torch.light_color = Palette.TORCH_BULB
	_torch.light_projector = BEAM
	_torch.spot_angle = float(t["angle"])
	_torch.spot_range = float(t["range"])
	_torch.spot_attenuation = float(t["attenuation"])
	_torch.spot_angle_attenuation = 0.2
	_torch.light_specular = 0.0
	_torch.shadow_enabled = true
	_torch.shadow_bias = 0.01
	_torch.shadow_blur = 0.3
	_torch.visible = false
	add_child(_torch)

static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

func is_open() -> bool:
	return screen != null

func enter(player: Node3D, controls: Array, first: String, instant := false) -> void:
	_eyes = get_viewport().get_camera_3d()
	_player = player
	_camera.cull_mask = _eyes.cull_mask
	_camera.far = _eyes.far
	var from := global_transform.affine_inverse() * _eyes.global_transform
	_arc = float(_cfg["arc"]) if from.origin.z < 0.2 else 0.0   # from behind: over the thing, not through it
	var home := {"pos": from.origin, "rot": from.basis.orthonormalized().get_euler() * (180.0 / PI), "fov": _eyes.fov, "wide": 0.0}
	screen = WorldScreen.new()
	screen.setup(_camera, home, _cfg["walk"], self)
	add_child(screen)
	screen.focus_changed.connect(focus_changed.emit)
	screen.pressed.connect(picked.emit)
	screen.arrived.connect(_arrived)
	screen.left.connect(_home)
	_camera.make_current()
	var p: Dictionary = _cfg["pose"]
	var there := {"pos": _v(p["pos"]), "rot": _v(p["rot"]), "fov": float(p["fov"]), "wide": float(p["wide"]), "look": global_transform * _v(p["look"])}
	_leave_body()
	_aim = there["look"]
	caption = Caption.new()
	add_child(caption)
	caption.setup(_cfg["caption"])
	caption.visible = false
	screen.enter(there, controls, first, instant)

func leave(instant := false) -> void:
	if screen == null:
		return
	caption.visible = false
	screen.leave(instant)
	if screen != null and screen.k <= 0.0:   # turned back before the first step
		_home()

func _arrived() -> void:
	caption.visible = true
	arrived.emit()

# The hands and the torch in them stay behind, and so do the bars and tapes of the HUD.
func _leave_body() -> void:
	for l: CanvasLayer in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if l.visible and l.layer >= 2 and l.layer <= 4 and not is_ancestor_of(l):
			l.visible = false
			_hidden.append(l)
	_torch.visible = true
	_torch.light_energy = 0.0
	if _player == null:
		return
	if _player.has_method("show_arms"):
		_player.call("show_arms", false)
	var lamp := _player.get_node_or_null("Head/Camera3D/Flashlight") as Node3D
	_was_lit = lamp != null and lamp.visible
	if lamp != null:
		lamp.visible = false

func _home() -> void:
	if screen == null:
		return
	for l in _hidden:
		if is_instance_valid(l):
			l.visible = true
	_hidden.clear()
	_torch.visible = false
	if is_instance_valid(_eyes):
		_eyes.make_current()
	if is_instance_valid(_player):
		if _player.has_method("show_arms"):
			_player.call("show_arms", true)
		var lamp := _player.get_node_or_null("Head/Camera3D/Flashlight") as Node3D
		if lamp != null:
			lamp.visible = _was_lit
	screen.queue_free()
	screen = null
	caption.queue_free()
	caption = null
	left.emit()

func _process(delta: float) -> void:
	if screen == null:
		return
	_t += delta
	screen.place()
	_camera.position.y += _arc * sin(PI * smoothstep(0.0, 1.0, screen.k))
	var t: Dictionary = _cfg["torch"]
	_aim = _aim.lerp(screen.goal, 1.0 - exp(-float(t["ease"]) * delta))
	var shake := Vector3(sin(_t * 1.3) + sin(_t * 3.1) * 0.4, sin(_t * 1.7 + 1.0), 0.0) * float(t["sway"])
	_torch.position = _camera.position + _v(t["offset"]) * screen.k
	_torch.look_at(_aim + shake)
	var want := float(t["focusEnergy"] if screen.focused != "" else t["energy"])
	_torch.light_energy = lerpf(_torch.light_energy, want, 1.0 - exp(-8.0 * delta))

func _input(event: InputEvent) -> void:
	if screen == null or not screen.is_open():
		return
	if event is InputEventMouse:
		screen.point(event, (event as InputEventMouse).position)
		get_viewport().set_input_as_handled()
	elif screen.key(event):
		get_viewport().set_input_as_handled()
