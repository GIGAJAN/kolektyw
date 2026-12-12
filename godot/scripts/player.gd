# First-person player (port of src/raid/playerControls.js, phase 1b).
# Walk / run / crouch / jump / flashlight. All numbers from data/player.json (PLAYER) and data/flashlight.json.
# Later (not ported yet): slide, prone, mantle, vault, ladders, leaning, load weight, step-up.
extends CharacterBody3D

const GameData := preload("res://scripts/game_data.gd")
const PaletteScript := preload("res://scripts/palette.gd")
const InteractorScript := preload("res://scripts/interactor.gd")
const InteractableScript := preload("res://scripts/interactable.gd")
const InteractHudScript := preload("res://scripts/interact_hud.gd")
const BagHudScript := preload("res://scripts/bag_hud.gd")
const BagWindowScript := preload("res://scripts/bag_window.gd")
const PickupSpawnerScript := preload("res://scripts/pickup_spawner.gd")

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

# "Look at it and press E" (scripts/interactor.gd); `aimed` is the Interactable under the crosshair, or null.
var interactor: Node
var bag_window: Node  # Tab / I (scripts/bag_window.gd)
var aimed: InteractableScript:
	get:
		return interactor.aimed if interactor != null else null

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
	_setup_interaction()
	_peak_y = global_position.y
	# Headless (CI smoke test) has no real mouse to capture.
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _setup_interaction() -> void:
	interactor = InteractorScript.new()
	interactor.name = "Interactor"
	add_child(interactor)
	interactor.setup(_camera, self)
	var hud := InteractHudScript.new()
	hud.name = "InteractHud"
	add_child(hud)
	hud.setup(interactor)
	var bag_hud := BagHudScript.new()
	bag_hud.name = "BagHud"
	add_child(bag_hud)
	bag_window = BagWindowScript.new()
	bag_window.name = "BagWindow"
	add_child(bag_window)
	bag_window.setup(self)

# Throws bag piece `index` on the floor about 1 m ahead (a normal pickup: E takes it back) and saves it for this place.
func drop_bag_item(index: int) -> bool:
	var gs := get_node("/root/GameState")
	var item := String(gs.bag_remove_at(index))
	if item == "":
		return false
	var fwd := -global_transform.basis.z
	fwd.y = 0.0
	var from := global_position + fwd.normalized() * 1.0 + Vector3(0.0, 1.0, 0.0)
	var q := PhysicsRayQueryParameters3D.create(from, from + Vector3(0.0, -4.0, 0.0), 1, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	var at: Vector3 = hit["position"] if not hit.is_empty() else Vector3(from.x, global_position.y, from.z)
	var places := get_node_or_null("/root/Places")
	var place_id := String(places.current) if places != null else ""
	var spot := String(gs.add_dropped(place_id, item, at))
	var scene := get_tree().current_scene
	var spawner := scene.get_node_or_null("Pickups")
	if spawner == null:  # place without floor items yet: make the spawner now (it also spawns the new piece from the save)
		spawner = PickupSpawnerScript.new()
		spawner.name = "Pickups"
		spawner.place_id = place_id
		scene.add_child(spawner)
	else:
		spawner.spawn(item, spot, at, true)
	return true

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

# First-person hands: scripts/fp_hand.gd builds our own low-poly hands from code (right hand holding the torch, left hand pushing
# doors). How they are drawn: they sit on their own render layer and a second camera (56 degrees, inside a SubViewport that shares
# our world, so the room's lights and fog still light them) draws only them. The picture goes on a CanvasLayer below the retro
# pass (layer 1), so it gets the same hard pixels and dither. Side effect we want: the arms never poke into walls (own depth buffer).
# USE_PACK_ARMS: the CC0 "PSX First Person Arms" rig with our texture (fp_arms.gd, built for a wide lens: same 75 degrees as our camera).
# false: our own built-from-code hands (fp_hand.gd, modelled for 56 degrees), kept as a fallback.
const USE_PACK_ARMS := true
const FpHand := preload("res://scripts/fp_hand.gd")
const FpArms := preload("res://scripts/fp_arms.gd")
const HANDS_FOV := 75.0 if USE_PACK_ARMS else 56.1
const HANDS_LAYER := 1 << 19     # render layer 20: only the hands camera sees it
var _hands: Node3D = null
var _hands_cam: Camera3D = null
var _hands_view: SubViewport = null

func _setup_hands() -> void:
	var hands: Node3D = FpArms.new() if USE_PACK_ARMS else FpHand.new()
	_head.add_child(hands)
	_hands = hands
	_hands.call("set_torch", _flashlight.visible)
	for mi in hands.find_children("*", "MeshInstance3D", true, false):
		(mi as MeshInstance3D).layers = HANDS_LAYER
		(mi as MeshInstance3D).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# A weak warm light that touches only the hands (the room is dark): readable hands, still darker than lit furniture.
	var fill := OmniLight3D.new()
	fill.omni_range = 1.1
	fill.light_energy = 0.25
	fill.light_color = Color("#ffd98a")
	fill.light_specular = 0.0
	fill.light_cull_mask = HANDS_LAYER
	fill.layers = HANDS_LAYER
	fill.position = Vector3(0.05, 0.1, 0.25)
	_camera.add_child(fill)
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
		# The beam starts at the lens of the torch (sideways and down only: straight ahead it could sit inside a near wall).
		if _flashlight.visible:
			var p := _camera.to_local(_hands.call("lens_position") as Vector3)
			_flashlight.position = Vector3(p.x, p.y, 0.0)
		var win := get_window().size
		if _hands_view.size != win:
			_hands_view.size = win

# Hands are solid: a sphere is cast ahead of the eyes; when a wall or object is closer than the arms reach, the arms are pulled back
# and down (smoothly) so the hand and the torch never look like they are inside it. The held torch itself collides with nothing.
const ARM_REACH := 0.8
const ARM_PROBE_RADIUS := 0.12
var _pull := 0.0
var _pull_target := 0.0

func _update_arm_pullback(delta: float) -> void:
	if _hands == null or not _hands.has_method("set_pullback"):
		return
	var forward := -_camera.global_transform.basis.z
	var sphere := SphereShape3D.new()
	sphere.radius = ARM_PROBE_RADIUS
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = sphere
	q.transform = Transform3D(Basis.IDENTITY, _camera.global_position)
	q.motion = forward * ARM_REACH
	q.collision_mask = 1
	q.exclude = [get_rid()]
	var hit := get_world_3d().direct_space_state.cast_motion(q)
	var safe := float(hit[0]) if hit.size() > 0 else 1.0
	_pull_target = (1.0 - safe) * ARM_REACH
	_pull = lerpf(_pull, _pull_target, 1.0 - exp(-14.0 * delta))
	_hands.call("set_pullback", _pull)

# G: let go of the torch (it is its own object, scenes/torch.tscn): it falls in front of you and keeps its own beam. E: pick it up again.
func _drop_torch() -> void:
	if _hands == null or not _hands.has_method("holding") or not bool(_hands.call("holding")):
		return
	var b := Basis(Vector3.UP, rotation.y)  # level, lens forward: it lands flat
	var at := Transform3D(b, _camera.global_position - _camera.global_transform.basis.z * 0.7 + Vector3(0.0, -0.15, 0.0))
	_hands.call("drop_torch", get_parent(), at)
	_flashlight.visible = false  # the held beam is gone; the dropped torch has its own

func _take_torch() -> void:
	if _hands == null or not _hands.has_method("holding") or bool(_hands.call("holding")):
		return
	var forward := -_camera.global_transform.basis.z
	for t in get_tree().get_nodes_in_group("torch_item"):
		var to := (t as Node3D).global_position - _camera.global_position
		if to.length() <= 2.2 and forward.angle_to(to) <= deg_to_rad(35.0):
			_hands.call("take_torch", t)
			_flashlight.visible = true
			_hands.call("set_torch", true)
			return

# Door hook (place_door.gd): the left hand pushes. Returns true if there are hands to show (the caller waits a moment).
func hand_door_push() -> bool:
	if _hands == null:
		return false
	_hands.call("push_door")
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
	if bag_window != null and (bag_window.is_open or bag_window.closed_frame == Engine.get_process_frames()):
		return  # the bag window has the keys and the mouse (and a just-closing Esc must not free the mouse)
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var m := event as InputEventMouseMotion
		var sens := _mouse_sens * float(Engine.get_meta("mouse_mult", 1.0))  # menu setting
		rotate_y(-m.relative.x * MOUSE_RAD_PER_PX * sens)
		_head.rotation.x = clampf(_head.rotation.x - m.relative.y * MOUSE_RAD_PER_PX * sens, -PITCH_LIMIT, PITCH_LIMIT)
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
			KEY_G:
				_drop_torch()
			KEY_E:
				_take_torch()  # (doors also use E: place_door.gd; a torch is only taken when you look at it from close by)
			KEY_F:
				if _hands != null and _hands.has_method("holding") and not _hands.call("holding"):
					return  # no torch in the hand
				_flashlight.visible = not _flashlight.visible
				if _hands != null:
					_hands.call("set_torch", _flashlight.visible)  # the torch hand slides up or down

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
	if bag_window != null and bag_window.is_open:
		input = Vector2.ZERO  # standing still while the bag is open
	interactor.enabled = not (bag_window != null and bag_window.is_open)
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
	_update_arm_pullback(delta)
	if _hands != null:
		_hands.call("set_walk", _bob_amt, _bob_phase)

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
