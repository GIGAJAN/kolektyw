# First-person player (port of src/raid/playerControls.js, phase 1b).
# Walk / run / crouch / jump / flashlight. All numbers from data/player.json (PLAYER) and data/flashlight.json.
# Later (not ported yet): slide, prone, mantle, vault, ladders, leaning, load weight, step-up.
extends CharacterBody3D

const GameData := preload("res://scripts/game_data.gd")
const PaletteScript := preload("res://scripts/palette.gd")

# Same as the JS game (0.004 rad per pixel, times the sensitivity setting).
const MOUSE_RAD_PER_PX := 0.004
const PITCH_LIMIT := deg_to_rad(89.0)
# Feel values that are not in the JS data: metres per head-bob cycle, and Godot light energy per Three.js intensity.
const STRIDE_LENGTH := 1.6
const LIGHT_ENERGY_SCALE := 2.5

var _cfg: Dictionary
var _walk_speed: float
var _run_speed: float
var _crouch_speed: float
var _eye_stand: float
var _eye_crouch: float
var _crouch_ease: float
var _radius: float
var _headroom: float
var _jump_speed: float
var _gravity: float
var _speed_up_time: float
var _slow_down_time: float
var _air_control: float
var _bob_amount: float
var _fov_boost: float
var _fov_ease: float
var _land_dip: float
var _land_dip_min_fall: float
var _land_dip_recover: float
var _sprint_seconds: float
var _refill_walking: float
var _refill_still: float
var _sprint_again_at: float
var _mouse_sens: float

var _eye: float          # current eye height (eased)
var _crouched := false   # the capsule is the short one
var _crouch_toggle := false  # C toggles, Ctrl is hold
var _want_jump := false
var _stamina := 1.0
var _winded := false
var _running := false
var _bob_phase := 0.0
var _bob_amt := 0.0
var _dip := 0.0
var _peak_y := 0.0
var _was_on_floor := true
var _base_fov := 75.0
var _hands: Node3D = null  # LESED survivor hands, only if the licensed files are on this machine (see _setup_hands)

@onready var _shape: CollisionShape3D = $CollisionShape3D
@onready var _head: Node3D = $Head
@onready var _camera: Camera3D = $Head/Camera3D
@onready var _flashlight: SpotLight3D = $Head/Camera3D/Flashlight

func _ready() -> void:
	_load_numbers()
	_eye = _eye_stand
	_base_fov = _camera.fov
	_apply_capsule(false)
	floor_snap_length = float(_cfg["stepHeight"])  # walking down a small step keeps you on the ground
	_setup_flashlight()
	_setup_hands()
	add_to_group("player")
	_camera.make_current()
	_peak_y = global_position.y
	# Headless (CI smoke test) has no real mouse to capture.
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _load_numbers() -> void:
	_cfg = GameData.load_data("player")["PLAYER"] as Dictionary
	_walk_speed = float(_cfg["walkSpeed"])
	_run_speed = float(_cfg["runSpeed"])
	_crouch_speed = float(_cfg["crouchSpeed"])
	_eye_stand = float(_cfg["eyeHeight"])
	_eye_crouch = float(_cfg["crouchEyeHeight"])
	_crouch_ease = float(_cfg["crouchEase"])
	_radius = float(_cfg["radius"])
	_headroom = float(_cfg["headroom"])
	_jump_speed = float(_cfg["jumpSpeed"])
	_gravity = float(_cfg["gravity"])
	_speed_up_time = float(_cfg["speedUpTime"])
	_slow_down_time = float(_cfg["slowDownTime"])
	_air_control = float(_cfg["airControl"])
	_bob_amount = float(_cfg["bobAmount"])
	_fov_boost = float(_cfg["sprintFovBoost"])
	_fov_ease = float(_cfg["fovEase"])
	_land_dip = float(_cfg["landDip"])
	_land_dip_min_fall = float(_cfg["landDipMinFall"])
	_land_dip_recover = float(_cfg["landDipRecover"])
	_sprint_seconds = float(_cfg["sprintSeconds"])
	_refill_walking = float(_cfg["refillWalking"])
	_refill_still = float(_cfg["refillStill"])
	_sprint_again_at = float(_cfg["sprintAgainAt"])
	_mouse_sens = float(_cfg["mouseSensitivity"])

func _setup_flashlight() -> void:
	var lamp: Dictionary = (GameData.load_data("flashlight")["LAMPS"] as Dictionary)["hand"] as Dictionary
	var penumbra := float(lamp["penumbra"])
	_flashlight.light_color = PaletteScript.TORCH_BULB  # the old-bulb yellow hand torch
	_flashlight.light_energy = float(lamp["intensity"]) * LIGHT_ENERGY_SCALE
	_flashlight.spot_range = float(lamp["distance"])
	_flashlight.spot_angle = float(lamp["angleDeg"])
	_flashlight.spot_angle_attenuation = lerpf(3.0, 0.6, penumbra)  # soft edge for a big penumbra
	_flashlight.spot_attenuation = float(GameData.load_data("flashlight")["TORCH_DECAY"])
	_flashlight.shadow_enabled = false  # perf: no shadow by default

# First-person hands: "Hands by LESED" (PSX Survivor Hands, itch.io). LICENCE: no redistribution, so the model and its script
# live in godot/licensed/ (git-excluded, NOT committed). If the folder is missing (CI, a fresh clone) we silently run without
# hands: nothing here may break without them.
# How they are drawn: the arms were modelled for a 56 degree lens, ours is 75. So they sit on their own render layer and a
# second camera (56 degrees, inside a SubViewport that shares our world, so the room's lights and fog still light them) draws
# only them. The picture goes on a CanvasLayer below the retro pass (layer 1), so it gets the same hard pixels and dither.
# Side effect we want: the arms never poke into walls (own depth buffer).
const HANDS_SCRIPT := "res://licensed/hands/survivor_hands.gd"
const HANDS_FOV := 56.1          # glb camera yfov 0.979 rad
const HANDS_CULL := BaseMaterial3D.CULL_BACK
const HANDS_LAYER := 1 << 19     # render layer 20: only the hands camera sees it
# Measured on the model (flashlight pose, eye = origin): wrist 0.39 m ahead and only 7 cm below the eye, forearm 0.27 m, hand about
# 0.15 m; upper arm 16 cm BEHIND the eye. That is why it looked huge. scripts/hands_fit.gd makes the sleeve thinner and the hand
# 18 cm long; the offset drops the hand into the bottom third and pushes it to about 45 cm from the eyes.
const HANDS_SCALE := 1.0
const HANDS_OFFSET := Vector3(0.15, -0.12, -0.08)  # a little to the right: the arm comes in from the bottom right corner
var _fit: SkeletonModifier3D = null  # proportions + our own torch grip (hands_fit.gd)
var _grip_weight := 1.0
var _hands_cam: Camera3D = null
var _hands_view: SubViewport = null

func _setup_hands() -> void:
	if not ResourceLoader.exists(HANDS_SCRIPT):
		return
	var script := load(HANDS_SCRIPT) as Script
	if script == null:
		return
	var hands := Node3D.new()
	hands.set_script(script)
	hands.set("make_camera_current", false)  # their glb camera is not used
	hands.set("flashlight_energy", 0.0)      # the beam is OUR SpotLight; the hand only holds the torch
	hands.set("hand_fill_energy", 0.08)      # almost only the room light; a whisper of fill so the dark sleeve is not pure black
	hands.set("start_left", "flashlight_idle" if _flashlight.visible else "L_hidden")
	hands.set("start_right", "R_hidden")     # the right hand stays down, out of view, until it pushes a door
	hands.set("skin", "grimy")               # our dirtier skin, made by tools/make_grimy_hands.gd (also in licensed/)
	hands.position = HANDS_OFFSET
	hands.scale = Vector3(-HANDS_SCALE, HANDS_SCALE, HANDS_SCALE)  # mirrored: the torch clip is a left-hand one, we want it in the right
	_head.add_child(hands)
	_hands = hands
	var sk := hands.get("skeleton") as Skeleton3D
	if sk != null:
		_fit = SkeletonModifier3D.new()
		_fit.set_script(load("res://scripts/hands_fit.gd"))
		sk.add_child(_fit)
	for mi in hands.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).layers = HANDS_LAYER
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		# The node is mirrored (negative x scale). Their materials are double-sided, and a mirrored double-sided mesh gets its
		# normals flipped (the arm goes black); one-sided shading is right.
		for i in (mi as MeshInstance3D).get_surface_override_material_count():
			var m := (mi as MeshInstance3D).get_surface_override_material(i)
			if m is BaseMaterial3D:
				(m as BaseMaterial3D).cull_mode = HANDS_CULL
	_camera.cull_mask &= ~HANDS_LAYER
	_flashlight.light_cull_mask &= ~HANDS_LAYER  # the torch must not light its own hand (it would glow); the room does
	_hands_view = SubViewport.new()
	_hands_view.transparent_bg = true
	_hands_view.size = get_window().size
	add_child(_hands_view)
	_hands_cam = Camera3D.new()
	_hands_cam.fov = HANDS_FOV
	_hands_cam.near = 0.02
	_hands_cam.far = 5.0
	_hands_cam.cull_mask = HANDS_LAYER
	_hands_view.add_child(_hands_cam)
	_hands_cam.make_current()  # current inside its own viewport only
	var layer := CanvasLayer.new()
	layer.layer = 0  # below the retro pass
	add_child(layer)
	var rect := TextureRect.new()
	rect.texture = _hands_view.get_texture()
	rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	rect.stretch_mode = TextureRect.STRETCH_SCALE
	rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer.add_child(rect)
	call_deferred("_light_the_hands")

# A camera only sees the lights that are on one of its render layers, so every light of the place also goes on the hands layer
# (the lights live in sibling nodes that may be built after the player: hence deferred).
func _light_the_hands() -> void:
	for l in get_tree().root.find_children("*", "Light3D", true, false):
		(l as Light3D).layers |= HANDS_LAYER

func _process(_delta: float) -> void:
	if _hands_cam != null:
		_hands_cam.global_transform = _camera.global_transform
		if _fit != null:
			_grip_weight = move_toward(_grip_weight, 1.0 if _flashlight.visible else 0.0, _delta * 5.0)
			_fit.set("weight", _grip_weight)
		# The beam starts at the torch in the left hand (sideways and down only: straight ahead it could sit inside a near wall).
		var lens := _hands.get("flash_light") as Light3D
		if lens != null and _flashlight.visible:
			var p := _camera.to_local(lens.global_position)
			_flashlight.position = Vector3(p.x, p.y, 0.0)
		var win := get_window().size
		if _hands_view.size != win:
			_hands_view.size = win

# Door hook (place_door.gd): the right hand pushes. Returns true if there are hands to show (the caller waits a moment).
func hand_door_push() -> bool:
	if _hands == null:
		return false
	_hands.call("right", "door_push")
	return true

# Capsule from the feet up: height = eyes + headroom. Origin of the body is at the feet.
func _apply_capsule(crouched: bool) -> void:
	var h := (_eye_crouch if crouched else _eye_stand) + _headroom
	var cap := CapsuleShape3D.new()
	cap.radius = _radius
	cap.height = h
	_shape.shape = cap
	_shape.position.y = h * 0.5
	_crouched = crouched

# Would the tall capsule fit? Sweep the short one up by the height difference.
func _room_to_stand() -> bool:
	if not _crouched:
		return true
	return not test_move(global_transform, Vector3.UP * (_eye_stand - _eye_crouch))

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var m := event as InputEventMouseMotion
		rotate_y(-m.relative.x * MOUSE_RAD_PER_PX * _mouse_sens)
		_head.rotation.x = clampf(_head.rotation.x - m.relative.y * MOUSE_RAD_PER_PX * _mouse_sens, -PITCH_LIMIT, PITCH_LIMIT)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and DisplayServer.get_name() != "headless":
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED  # click gets the mouse back after Esc
	elif event is InputEventKey:
		var k := event as InputEventKey
		if not k.pressed or k.echo:
			return
		match k.physical_keycode:
			KEY_ESCAPE:
				Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
			KEY_SPACE:
				_want_jump = true
			KEY_C:
				if _crouched and not _room_to_stand():
					return  # no room to stand
				_crouch_toggle = not _crouch_toggle
			KEY_F:
				_flashlight.visible = not _flashlight.visible
				if _hands != null:
					# Our own grip replaces their draw / put-away clips: the hand just eases in or out of the pose.
					_hands.call("left", "flashlight_idle" if _flashlight.visible else "L_hidden")

func _axis(negative: Key, positive: Key) -> float:
	return (1.0 if Input.is_physical_key_pressed(positive) else 0.0) - (1.0 if Input.is_physical_key_pressed(negative) else 0.0)

func _physics_process(delta: float) -> void:
	var on_floor := is_on_floor()

	# Crouch: Ctrl held or C toggled. Standing up needs headroom.
	var want_crouch := _crouch_toggle or Input.is_physical_key_pressed(KEY_CTRL)
	if want_crouch and not _crouched:
		_apply_capsule(true)
	elif not want_crouch and _crouched and _room_to_stand():
		_apply_capsule(false)

	# Jump (Space): needs the ground and room above you; it also gets you out of a crouch.
	if _want_jump and on_floor and _room_to_stand():
		velocity.y = _jump_speed
		_crouch_toggle = false
		if _crouched:
			_apply_capsule(false)
		on_floor = false
	_want_jump = false

	# Wanted direction in the body's own frame (-Z is forward).
	var input := Vector2(_axis(KEY_A, KEY_D), _axis(KEY_W, KEY_S))
	if input.length_squared() > 1.0:
		input = input.normalized()
	var moving := input.length_squared() > 0.0

	# Sprint with stamina: runs dry -> winded until it refills a bit.
	if _winded and _stamina >= _sprint_again_at:
		_winded = false
	_running = Input.is_physical_key_pressed(KEY_SHIFT) and moving and not _crouched and not _winded and on_floor
	if _running:
		_stamina = maxf(0.0, _stamina - delta / _sprint_seconds)
		if _stamina <= 0.0:
			_winded = true
			_running = false
	else:
		var refill := _refill_walking if moving else _refill_still
		_stamina = minf(1.0, _stamina + delta / refill)

	var speed := _crouch_speed if _crouched else (_run_speed if _running else _walk_speed)
	var wish := Vector3(input.x, 0.0, input.y)
	wish = (global_transform.basis * wish) * speed
	var target := Vector2(wish.x, wish.z)
	var horizontal := Vector2(velocity.x, velocity.z)
	var ramp := _speed_up_time if moving else _slow_down_time
	var accel := _run_speed / maxf(ramp, 0.001)
	if on_floor:
		horizontal = horizontal.move_toward(target, accel * delta)
	elif moving:
		horizontal = horizontal.move_toward(target, accel * _air_control * delta)  # little steering in the air
	velocity.x = horizontal.x
	velocity.z = horizontal.y

	if not on_floor:
		velocity.y -= _gravity * delta
	elif velocity.y < 0.0:
		velocity.y = 0.0

	move_and_slide()

	# Landing dip: how far the feet fell from their highest point.
	on_floor = is_on_floor()
	if on_floor and not _was_on_floor:
		var drop := _peak_y - global_position.y
		if drop >= _land_dip_min_fall:
			_dip = minf(_land_dip, _land_dip * drop / 1.5)
	if on_floor or global_position.y > _peak_y:
		_peak_y = global_position.y  # highest point of this jump or fall
	_was_on_floor = on_floor

	_update_camera(delta, on_floor)

func _update_camera(delta: float, on_floor: bool) -> void:
	var target_eye := _eye_crouch if (_crouched or _crouch_toggle) else _eye_stand
	_eye = lerpf(_eye, target_eye, 1.0 - exp(-_crouch_ease * delta))

	# Head bob while walking on the ground.
	var hspeed := Vector2(velocity.x, velocity.z).length()
	var bob_target := minf(hspeed / _walk_speed, 1.2) if on_floor else 0.0
	_bob_amt = lerpf(_bob_amt, bob_target, 1.0 - exp(-10.0 * delta))
	_bob_phase += hspeed * delta / STRIDE_LENGTH * TAU
	var bob := sin(_bob_phase * 2.0) * _bob_amount * _bob_amt

	_dip -= _dip * minf(1.0, delta * _land_dip_recover)
	_head.position.y = _eye + bob - _dip

	# A little wider field of view while sprinting.
	var fov_target := _base_fov + (_fov_boost if _running else 0.0)
	_camera.fov = lerpf(_camera.fov, fov_target, 1.0 - exp(-_fov_ease * delta))
