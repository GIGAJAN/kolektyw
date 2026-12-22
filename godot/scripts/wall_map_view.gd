# Standing in front of the travel map (#680): your view leaves your head, walks up to the wall and comes back. In the live
# cellar, with its own light; the camera is a second one so that nothing in player.gd can pull it away on the walk.
# Picking and the walk: world_screen.gd. What a place is and what "go" does: location_map.gd.
extends Node3D

signal picked(id: String)
signal focus_changed(id: String)
signal left

const GameData := preload("res://scripts/game_data.gd")
const WorldScreen := preload("res://scripts/world_screen.gd")
const Caption := preload("res://scripts/world_caption.gd")
const BEAM := preload("res://materials/title/beam_spot.png")

var screen: WorldScreen     # null while you walk about the cellar
var caption: Caption
var _cfg: Dictionary
var _camera: Camera3D
var _torch: SpotLight3D
var _aim := Vector3.ZERO
var _t := 0.0
var _player: Node3D
var _eyes: Camera3D         # the player's own camera
var _was_lit := false
var _hidden: Array[CanvasLayer] = []

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF  # the map and its camera are moved per drawn frame (#701)
	_cfg = GameData.load_data("wall_map")["WALL_MAP"]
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

func enter(player: Node3D, controls: Array, instant := false) -> void:
	_eyes = get_viewport().get_camera_3d()
	_player = player
	_camera.cull_mask = _eyes.cull_mask
	_camera.far = _eyes.far
	var from := global_transform.affine_inverse() * _eyes.global_transform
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
	screen.enter(there, controls, "", instant)

func leave(instant := false) -> void:
	if screen == null:
		return
	caption.visible = false
	screen.leave(instant)

func _arrived() -> void:
	caption.visible = true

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
