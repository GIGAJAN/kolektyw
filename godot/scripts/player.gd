# First-person player (port of src/raid/playerControls.js, phase 1b).
# Walk / run / crouch / jump / flashlight. All numbers from data/player.json (PLAYER) and data/flashlight.json.
# Also: stair stepping (player_stairs.gd), ledge climb (player_ledge.gd), lean (player_lean.gd), slide (player_slide.gd), coyote time and
# a jump buffer. ladders (player_ladder.gd), lying down and crawling (player_prone.gd). Later (not ported yet): window vault, load weight.
extends CharacterBody3D

const GameData := preload("res://scripts/game_data.gd")
const PaletteScript := preload("res://scripts/palette.gd")
const InteractorScript := preload("res://scripts/interactor.gd")
const InteractableScript := preload("res://scripts/interactable.gd")
const InteractHudScript := preload("res://scripts/interact_hud.gd")
const BagHudScript := preload("res://scripts/bag_hud.gd")
const BagWindowScript := preload("res://scripts/bag_window.gd")
const Sfx := preload("res://scripts/sfx.gd")
const StairsScript := preload("res://scripts/player_stairs.gd")
const LedgeScript := preload("res://scripts/player_ledge.gd")
const DogStepScript := preload("res://scripts/player_dog_step.gd")
const LeanScript := preload("res://scripts/player_lean.gd")
const SlideScript := preload("res://scripts/player_slide.gd")
const ProneScript := preload("res://scripts/player_prone.gd")
const LadderScript := preload("res://scripts/player_ladder.gd")
const MoveProfile := preload("res://scripts/move_profile.gd")
const FeelScript := preload("res://scripts/player_feel.gd")
const EdgeScript := preload("res://scripts/player_edge.gd")
const PlayerStealthScript := preload("res://scripts/player_stealth.gd")
const StealthEyeScript := preload("res://scripts/stealth_eye.gd")
const NoiseBarScript := preload("res://scripts/noise_bar.gd")
const VisibilityBarScript := preload("res://scripts/visibility_bar.gd")
const ThrowingScript := preload("res://scripts/throwing.gd")
const CuffsScript := preload("res://scripts/cuffs.gd")
const HealthScript := preload("res://scripts/player_health.gd")
const LimpScript := preload("res://scripts/player_limp.gd")

# Same as the JS game (0.004 rad per pixel, times the sensitivity setting).
const PITCH_LIMIT := deg_to_rad(89.0)
# Feel values that are not in the JS data: metres per head-bob cycle, and Godot light energy per Three.js intensity.
const STRIDE_LENGTH := 1.6
const LIGHT_ENERGY_SCALE := 2.5
const BOB_FOLLOW := 30.0   # per second: hides the jump of the step length when you start or stop running
const HOVER_PRESS := 0.4  # m/s downwards while hovering over a step edge (see _hover)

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
var _land_dip_full_speed: float  # 0 = the dip grows with the height fallen; else with the landing speed
var _sprint_seconds: float
var _refill_walking: float
var _refill_still: float
var _sprint_again_at: float
var _mouse_sens: float
var _mouse_rad: float  # radians of turn per mouse count at sensitivity 1 (mouseRadPerCount)
var _coyote_time: float
var _jump_buffer_time: float

var _eye: float          # current eye height (eased)
var _crouched := false   # the capsule is the short one
var _crouch_toggle := false  # C toggles, Ctrl is hold
var _jump_buf := 0.0     # seconds a Space press is still "wanted" (jump buffer)
var _coyote := 0.0       # seconds left in which a jump still works after walking off an edge
var _hover := 0.0        # seconds after a step-up lift: the feet are just above the tread, count as standing (no gravity)
var _launch_y := 0.0    # feet height where we last stood on something (a ledge's reach counts from there)
var _stairs: StairsScript
var _ledge: LedgeScript
var _dog_step := DogStepScript.new()
var _dog_up := 0.0       # standing on a guard's dog: feet this far above its ground; a jump or a climb gets nothing from it
var _lean: LeanScript
var _slide: SlideScript
var _prone: ProneScript   # lying: _crouched stays true too, so all that reads it works as crouched
var _ladder: LadderScript
var _blend_from := Vector3.ZERO  # world: where the view was minus where the ladder put it
var _blend_t := 0.0
var _blend_len := 0.0
var _feel: FeelScript
var _edge: EdgeScript
var _load_factor := 1.0   # what a heavy bag leaves of walk and run speed (#1084)
var _fall_speed := 0.0   # m/s downwards in the last tick of a fall
var ladder_active: bool:  # read by Ladder to hide its prompt while climbing
	get: return _ladder != null and _ladder.active
var cart: Node = null    # the scrap cart in my hands (#850, scrap_cart.gd): it drives, both hands are on it
var bike: Node = null    # the bike I sit on (#1178, ride_bike.gd): it drives, both hands are on the bar
var _slide_roll := 0.0   # eased camera tilt of the slide
var _lean_want := Vector2.ZERO  # x: -1 left .. 1 right, y: 0..1 forward (Alt + A / D / W)
var _stamina := 1.0
var _winded := false
var _running := false
var _air_run := false  # we left the ground running: the sprint speed is kept until we land
var _bob_phase := 0.0
var _bob_amt := 0.0
var _bob_wave := 0.0   # -1..1, the bob's place in the present step
var _dip := 0.0
var _peak_y := 0.0
var _was_on_floor := true
var _walked := 0.0  # metres walked since the last footstep sound
var _base_fov := 59.0  # the camera's HEIGHT angle from player.tscn (59 = 90 degrees wide on 16:9)

# "Look at it and press E" (scripts/interactor.gd); `aimed` is the Interactable under the crosshair, or null.
var interactor: Node
var aimed: InteractableScript:
	get:
		return interactor.aimed if interactor != null else null

# Handcuffs (#241, scripts/cuffs.gd): cuffed hands can walk the body but use almost nothing.
var cuffs: Node
var hands_free: bool:
	get: return cart == null and bike == null and (cuffs == null or bool(cuffs.hands_free))

func may_use(it: InteractableScript) -> bool:
	return (cart == null or cart.may_use(it)) and (bike == null or it == bike.seat) and (cuffs == null or bool(cuffs.may_use(it)))

# A guard has grabbed you: off the ladder.
func on_hands_bound() -> void:
	_ladder.stop()
	if _prone.active:
		_rise([true, false])
	if cart != null:
		cart.release()
	if bike != null:
		bike.dismount(true)

# The arms rig (and the torch model in it) gives way to the cuffed hands, or comes back (cuffs.gd).
func show_arms(on: bool) -> void:
	if _hands != null:
		_hands.visible = on

# Legs and arms (#762, scripts/player_health.gd): hurt legs slow you down.
var health: HealthScript
var _limp := LimpScript.new()   # #763: the uneven step and view of hurt legs

# Stealth (#526): scripts/player_stealth.gd keeps `visibility`, `noise` and `light` (0..1) up to date; stealth_eye.gd shows them.
var stealth: Node
var stealth_visibility: float:
	get: return stealth.visibility if stealth != null else 0.0
var stealth_noise: float:
	get: return stealth.noise if stealth != null else 0.0
var stealth_light: float:
	get: return stealth.light if stealth != null else 0.0

@onready var _shape: CollisionShape3D = $CollisionShape3D
@onready var _head: Node3D = $Head
@onready var _camera: Camera3D = $Head/Camera3D
@onready var _flashlight: SpotLight3D = $Head/Camera3D/Flashlight

func _ready() -> void:
	_load_numbers()
	collision_mask |= WorldLayers.MESH
	collision_mask |= 1 << 2   # physics layer 3 "dog": you cannot walk through a guard's dog (nothing else looks at that layer)
	_stairs = StairsScript.new(_cfg)
	_ledge = LedgeScript.new(_cfg)
	_lean = LeanScript.new(_cfg)
	_slide = SlideScript.new(_cfg)
	_prone = ProneScript.new(_cfg)
	_ladder = LadderScript.new(_cfg)
	_feel = FeelScript.new(_cfg)
	_edge = EdgeScript.new(_cfg)
	_eye = _eye_stand
	_base_fov = _camera.fov
	_apply_capsule(false)
	floor_snap_length = float(_cfg["stepHeight"])  # walking down a small step keeps you on the ground
	wall_min_slide_angle = 0.0  # Godot's 15 deg default stops you dead when walking almost straight into a wall (#1241)
	_setup_flashlight()
	_setup_hands()
	add_to_group("player")
	_setup_view()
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
	var bag_window := BagWindowScript.new()
	bag_window.name = "BagWindow"
	add_child(bag_window)
	stealth = PlayerStealthScript.new()
	stealth.name = "Stealth"
	add_child(stealth)
	var eye := StealthEyeScript.new()
	eye.name = "StealthEye"
	add_child(eye)
	eye.setup(stealth)
	var noise_bar := NoiseBarScript.new()   # top-left, always on: your noise, the guard's and the dog's hearing ticks, the dog's nose (#545)
	noise_bar.name = "NoiseBar"
	add_child(noise_bar)
	noise_bar.setup(stealth)
	var vis_bar := VisibilityBarScript.new()   # top-left under the noise bar: your visibility and the guard's eyes tick
	vis_bar.name = "VisibilityBar"
	add_child(vis_bar)
	vis_bar.setup(stealth)
	var throwing := ThrowingScript.new()   # hold G: the chosen thing in the hand, let go: it flies (#323, #754)
	throwing.name = "Throwing"
	throwing.setup(self, _camera)
	add_child(throwing)
	cuffs = CuffsScript.new()
	cuffs.name = "Cuffs"
	cuffs.setup(self, _camera)
	add_child(cuffs)
	health = HealthScript.new()
	health.name = "Health"
	add_child(health)

func _load_numbers() -> void:
	_cfg = MoveProfile.numbers()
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
	_land_dip_full_speed = float(_cfg["landDipFullSpeed"])
	_sprint_seconds = float(_cfg["sprintSeconds"])
	_refill_walking = float(_cfg["refillWalking"])
	_refill_still = float(_cfg["refillStill"])
	_sprint_again_at = float(_cfg["sprintAgainAt"])
	_mouse_sens = float(_cfg["mouseSensitivity"])
	_mouse_rad = float(_cfg["mouseRadPerCount"])
	_coyote_time = float(_cfg["coyoteTime"])
	_jump_buffer_time = float(_cfg["jumpBuffer"])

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
	if Night.on():
		_flashlight.add_child(TorchGround.new())  # the ground a few steps ahead (#1216)

# First-person hands: scripts/fp_hand.gd builds our own low-poly hands from code (right hand holding the torch, left hand pushing
# doors). How they are drawn: they sit on their own render layer and a second camera (56 degrees, inside a SubViewport that shares
# our world, so the room's lights and fog still light them) draws only them. The picture goes on a CanvasLayer below the retro
# pass (layer 1), so it gets the same hard pixels and dither. Side effect we want: the arms never poke into walls (own depth buffer).
# USE_PACK_ARMS: the CC0 "PSX First Person Arms" rig with our texture (fp_arms.gd, built for a wide lens: same 75 degrees as our camera).
# false: our own built-from-code hands (fp_hand.gd, modelled for 56 degrees), kept as a fallback.
const USE_PACK_ARMS := true
const TorchGround := preload("res://scripts/torch_ground.gd")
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
	fill.light_color = Palette.TORCH_BULB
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

# Smooth view (#701). The engine's physics interpolation is off for the player (the mouse must turn the view in the very next
# frame); the camera is blended here instead. Physics ticks always see the plain tick values, only the drawn frames are blended.
var _tick_head := Vector3.ZERO
var _tick_roll := 0.0
var _tick_fov := 0.0
var _tick_body := Vector3.ZERO   # where the body stood at the end of my last tick
var _prev_head := Vector3.ZERO
var _prev_roll := 0.0
var _prev_fov := 0.0
var _prev_body := Vector3.ZERO
var _view_blended := false   # true between a drawn frame and the next tick

func _setup_view() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # inherited by head, camera, arms
	_store_view()
	_snap_view()
	get_tree().physics_frame.connect(_restore_view)   # fires before every node's _physics_process

func _store_view() -> void:
	_tick_head = _head.position
	_tick_roll = _head.rotation.z
	_tick_fov = _camera.fov
	_tick_body = global_position

# No blending from before a jump (ladder ends).
func _snap_view() -> void:
	_prev_head = _tick_head
	_prev_roll = _tick_roll
	_prev_fov = _tick_fov
	_prev_body = _tick_body

func _restore_view() -> void:
	if not is_inside_tree():   # the signal also fires while I am taken out of the scene (map view, place change)
		return
	if _view_blended:
		_head.position = _tick_head
		_head.rotation.z = _tick_roll
		_camera.fov = _tick_fov
		_view_blended = false
	_snap_view()
	_prev_body = global_position

func _place_view() -> void:
	var f := Engine.get_physics_interpolation_fraction()
	var behind := Vector3.ZERO
	if global_position == _tick_body:   # otherwise someone teleported me since my tick: draw me where I am
		behind = _prev_body.lerp(_tick_body, f) - _tick_body
	_head.position = _prev_head.lerp(_tick_head, f) + global_basis.inverse() * behind
	_head.rotation.z = lerpf(_prev_roll, _tick_roll, f)
	_camera.fov = lerpf(_prev_fov, _tick_fov, f)
	_view_blended = true

func _process(_delta: float) -> void:
	_place_view()   # first: the hands camera and the torch below follow the drawn camera
	if _hands_cam != null:
		_hands_cam.global_transform = _camera.global_transform
		# The beam starts at the lens of the torch (sideways and down only: straight ahead it could sit inside a near wall).
		if _flashlight.visible:
			if cuffs != null and cuffs.cuffed:
				_flashlight.position = Vector3(0.0, -0.18, 0.0)  # the torch is held in the joined hands
			else:
				var p := _camera.to_local(_hands.call("lens_position") as Vector3)
				_flashlight.position = Vector3(p.x, p.y, 0.0)
		var win := get_window().size
		if _hands_view.size != win:
			_hands_view.size = win

# Hands are solid: a sphere is cast ahead of the eyes; when a wall or object is closer than the arms reach, the arms are pulled back
# and down (smoothly) so the hand and the torch never look like they are inside it. The held torch itself collides with nothing.
var ARM_REACH := 0.7  # armsWallDist in player.json (HANDS)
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
	var hd: Dictionary = GameData.load_data("player")["HANDS"]
	ARM_REACH = float(hd.get("armsWallDist", 0.7))
	_pull_target = 1.0 - safe
	_pull = lerpf(_pull, _pull_target, 1.0 - exp(-float(hd.get("armsWallLerp", 10.0)) * delta))
	_hands.call("set_pullback", _pull)

# Door hook (place_door.gd): the left hand pushes. Returns true if there are hands to show (the caller waits a moment).
func hand_door_push() -> bool:
	if _hands == null or not hands_free:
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
	_prone.active = false

# Prone key (#1243): down from standing or crouched on the ground; lying, up again (crouched if that is all there is room for).
func _toggle_prone() -> void:
	if not is_physics_processing():
		return  # someone else holds the body (under a car with the saw, catalytic_car.gd)
	if _prone.active:
		_rise([true, false])
		return
	if cart != null or bike != null or _ladder.active or _ledge.active or _slide.active or not is_grounded() or (cuffs != null and cuffs.rubbing != null):
		return
	var cap := CapsuleShape3D.new()
	cap.radius = _prone.radius
	cap.height = _prone.height
	_shape.shape = cap
	_shape.position.y = _prone.height * 0.5
	_prone.active = true
	_crouched = true
	_crouch_toggle = false

# Up from lying, into the first of `heights` there is room for (true = standing, false = crouched). False: you stay lying.
func _rise(heights: Array, stay_crouched := true) -> bool:
	for stand: bool in heights:
		var at: Variant = _prone.room_for(self, (_eye_stand if stand else _eye_crouch) + _headroom, _radius)
		if at == null:
			continue
		var seen := head_world_position()
		var moved: bool = at != global_position
		global_position = at
		if moved:
			_blend_view_from(seen)  # a small step off the wall: the view glides there
		_apply_capsule(not stand)
		_crouch_toggle = not stand and stay_crouched
		return true
	return false

# Standing: on Godot's floor, or held by step edges on stairs (player_stairs.gd).
func is_grounded() -> bool:
	return is_on_floor() or _stairs.active

# Would the tall capsule fit? Sweep the short one up by the height difference.
func _room_to_stand() -> bool:
	if not _crouched:
		return true
	return not test_move(global_transform, Vector3.UP * (_eye_stand - _eye_crouch))

# Turns the view by a mouse movement, at once (no smoothing). Separate from _input so a headless test can call it.
func look(counts: Vector2) -> void:
	var sens := _mouse_rad * _mouse_sens * float(Engine.get_meta("mouse_mult", 1.0))  # menu setting
	if bike != null:
		bike.turn_head(counts * sens)  # the head only: the bar steers the bike
		return
	if cart != null:
		cart.turn(-counts.x * sens)
	else:
		rotate_y(-counts.x * sens)
	_head.rotation.x = clampf(_head.rotation.x - counts.y * sens * (-1.0 if bool(Engine.get_meta("invert_y", false)) else 1.0), -PITCH_LIMIT, PITCH_LIMIT)

func _input(event: InputEvent) -> void:
	if event is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		if cuffs != null and cuffs.picking != null:
			return  # the mouse is working the wire, not turning your head
		look((event as InputEventMouseMotion).relative)
	elif event is InputEventMouseButton and (event as InputEventMouseButton).pressed:
		if Input.mouse_mode != Input.MOUSE_MODE_CAPTURED and DisplayServer.get_name() != "headless":
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED  # click gets the mouse back after Esc
	elif event is InputEventKey:
		var k := event as InputEventKey
		if not k.pressed or k.echo:
			return
		if k.physical_keycode == KEY_ESCAPE:
			Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
		elif k.is_action_pressed("jump"):
			_jump_buf = _jump_buffer_time
		elif k.is_action_pressed("prone"):
			_toggle_prone()
		elif k.is_action_pressed("crouch_hold"):
			if _prone.active:
				_rise([false], false)  # held: let go and you stand up
			else:
				_try_slide(true)  # crouch-hold is polled; pressed while sprinting it is a slide
		elif k.is_action_pressed("crouch_toggle"):
			if _prone.active:
				_rise([false])
				return
			if _try_slide(false):
				return
			if _crouched and not _room_to_stand():
				return  # no room to stand
			_crouch_toggle = not _crouch_toggle
		elif k.is_action_pressed("quick_heal"):
			health.quick_heal()
		elif cuffs != null and not cuffs.hands_free and k.is_action_pressed("torch_toggle"):
			return  # cuffed: the torch stays as it was
		elif k.is_action_pressed("torch_toggle"):
			_flashlight.visible = not _flashlight.visible
			Sfx.play("click", _sfx_volume("click"))
			if _hands != null:
				_hands.call("set_torch", _flashlight.visible)  # the torch hand slides up or down

# Comfort setting "head bob": 0..1, scales the camera bob and the hands' walk sway.
func _bob_scale() -> float:
	return float(Engine.get_meta("bob_scale", 1.0))

func _axis(negative: StringName, positive: StringName) -> float:
	return (1.0 if Input.is_action_pressed(positive) else 0.0) - (1.0 if Input.is_action_pressed(negative) else 0.0)

func _physics_process(delta: float) -> void:
	var hovering := _hover > 0.0
	_hover = 0.0 if is_on_floor() else maxf(0.0, _hover - delta)
	var on_floor := is_on_floor() or hovering or _stairs.active
	var start_floor := on_floor
	if global_position != _tick_body:
		_stairs.stop()
		_peak_y = global_position.y  # moved by someone else (spawn, a place change, a raid scene): that is not a fall
		_launch_y = global_position.y
		_air_run = false
	_ledge.tick_rest(delta)
	if _ledge.active or _ladder.active:
		_air_run = false  # a climb ends any run-up
	if _ledge.active:
		_climb_tick(delta)
		return
	if _ladder.active:
		_ladder_tick(delta)
		return
	if cart != null:
		_cart_tick(delta)
		return
	if bike != null:
		_bike_tick(delta)
		return
	_jump_buf = maxf(0.0, _jump_buf - delta)
	if on_floor:
		_coyote = _coyote_time
		_dog_up = _dog_step.height(self, _shape.shape as CapsuleShape3D)
		_launch_y = global_position.y - _dog_up
	else:
		_coyote = maxf(0.0, _coyote - delta)
		if _slide.active:
			_slide.stop()  # slid off an edge

	# Lying: Space gets you up on your feet, if there is room. Never a jump.
	if _prone.active and _jump_buf > 0.0:
		_jump_buf = 0.0
		_prone.space_held = _rise([true])
	elif not Input.is_action_pressed("jump"):
		_prone.space_held = false

	# Crouch: Ctrl held or C toggled (a slide keeps you low). Standing up needs headroom. Lying, only a key press gets you up.
	var want_crouch := _crouch_toggle or Input.is_action_pressed("crouch_hold") or _slide.active
	if _prone.active:
		pass
	elif want_crouch and not _crouched:
		_apply_capsule(true)
	elif not want_crouch and _crouched and _room_to_stand():
		_apply_capsule(false)

	# Rubbing the cuffs on an edge (#241): you stay where you are, A / D are the strokes.
	var rubbing: bool = cuffs != null and cuffs.rubbing != null
	if rubbing:
		_jump_buf = 0.0

	# Space facing a ledge (pressed, or held while jumping up to it): climb instead of jumping.
	if not rubbing and not _prone.active and not _prone.space_held and (_jump_buf > 0.0 or Input.is_action_pressed("jump")) and _try_ledge():
		_climb_tick(delta)
		return

	# Jump (Space, buffered a moment): the ground or just-left ground (coyote time) and room above; it also gets you out of a crouch.
	if _jump_buf > 0.0 and (on_floor or _coyote > 0.0) and _room_to_stand():
		velocity.y = DogStepScript.jump_speed(_jump_speed * health.jump_speed_factor(), _dog_up, _gravity)
		_slide.stop()
		_crouch_toggle = false
		_air_run = _running and Input.is_action_pressed("sprint")  # asked again at every take-off: a chain of hops ends with Shift
		if _crouched:
			_apply_capsule(false)
		on_floor = false
		_coyote = 0.0
		_jump_buf = 0.0

	# Wanted direction in the body's own frame (-Z is forward). Alt held: the keys lean the head instead of walking.
	var alt := Input.is_action_pressed("lean") and not _slide.active and not _prone.active
	var input := Vector2(_axis("move_left", "move_right"), _axis("move_forward", "move_back"))
	_lean_want = Vector2(input.x, maxf(0.0, -input.y)) if alt else Vector2.ZERO
	if alt or rubbing:
		input = Vector2.ZERO
	if rubbing:
		_lean_want = Vector2.ZERO
	if input.length_squared() > 1.0:
		input = input.normalized()
	var moving := input.length_squared() > 0.0

	# Sprint with stamina: runs dry -> winded until it refills a bit.
	var was_running := _running
	if _winded and _stamina >= _sprint_again_at:
		_winded = false
	# In the air a run that was on at take-off goes on while a move key is held: a sprint jump does not brake (#824).
	var carried := _air_run and not on_floor and moving
	_running = (carried or (on_floor and Input.is_action_pressed("sprint"))) and moving and not _crouched and not _winded and not _slide.active and health.can_sprint()
	if _running:
		_stamina = maxf(0.0, _stamina - delta / _sprint_seconds)
		if _stamina <= 0.0:
			_winded = true
			_running = false
	else:
		var refill := (_refill_walking if moving else _refill_still) * health.breath_time_factor()  # a hangover (#786)
		_stamina = minf(1.0, _stamina + delta / refill)
	if on_floor:
		_air_run = _running
		if was_running and not moving:
			_feel.stopped_running()

	var speed := _crouch_speed if _crouched else (_run_speed if _running or carried else _walk_speed)  # out of breath mid-air still lands at speed
	if _prone.active:
		speed = _prone.speed
	speed *= health.speed_factor()
	_load_factor = 1.0 if _crouched else _bag_factor()
	speed *= _load_factor
	var wish := Vector3(input.x, 0.0, input.y)
	wish = (global_transform.basis * wish) * speed
	var target := Vector2(wish.x, wish.z)
	var horizontal := Vector2(velocity.x, velocity.z)
	var ramp := _speed_up_time if moving else _slow_down_time
	var accel := _run_speed / maxf(ramp, 0.001)
	var slide_speed := 0.0
	if _slide.active:
		slide_speed = _slide.tick(delta) * health.speed_factor()  # locked direction: momentum, no steering
		horizontal = Vector2(_slide.dir.x, _slide.dir.z) * slide_speed
	elif on_floor:
		horizontal = horizontal.move_toward(target, accel * delta)
	elif moving:
		horizontal = horizontal.move_toward(target, accel * _air_control * delta)  # little steering in the air
	velocity.x = horizontal.x
	velocity.z = horizontal.y
	# Crouched at a drop: stop or slide along it, unless you mean to go down (player_edge.gd).
	var careful: bool = _crouched and on_floor and not _slide.active and not Input.is_action_pressed("sprint") and (cuffs == null or not cuffs.cuffed)
	_edge.hold_back(self, delta, wish, careful)

	if hovering and not is_on_floor():
		velocity.y = -HOVER_PRESS  # just above the tread: a gentle press, so the body settles onto it as it walks over the edge
	elif not on_floor:
		velocity.y -= _gravity * delta
	elif velocity.y < 0.0:
		velocity.y = 0.0

	# Stairs and kerbs: walk up onto a low step (the camera eases up), and down again (floor snap does the drop).
	var snapped := false
	_fall_speed = maxf(0.0, -velocity.y)
	if start_floor and on_floor and velocity.y <= 0.01 and _stairs.walk(self, delta):
		_hover = 0.0  # over steps: walk() has moved the body along their edges
	else:
		_stairs.stop()
		var flat_before: bool = _stairs.is_flat_floor(self)
		if start_floor and on_floor and velocity.y <= 0.01 and _stairs.step_up(self, Vector3(velocity.x, 0.0, velocity.z) * delta) > 0.0:
			_hover = 0.25  # lifted onto the tread: hold there until the body has walked over the edge
			hovering = true
		var y_before := global_position.y
		var stood_at := global_position
		var wanted := velocity * delta
		move_and_slide()
		_stairs.out_of_floor(self, y_before)  # Godot's floor snap beside a wall can drop the feet through the floor (#1248)
		if start_floor and on_floor:
			_stairs.unstick(self, stood_at, wanted)
			if not hovering and not is_on_floor() and velocity.y <= 0.0 and _stairs.snap_down(self, y_before):
				snapped = true
			else:
				_stairs.note_drop(self, y_before, flat_before)
	if slide_speed > 0.0 and Vector2(get_real_velocity().x, get_real_velocity().z).length() < slide_speed * 0.4:
		_slide.stop()  # ran into something: the slide just stops

	# Landing dip: how far the feet fell from their highest point.
	on_floor = is_grounded() or snapped or _hover > 0.0
	if on_floor and not _was_on_floor:
		health.fell(_launch_y - global_position.y)  # from the ground you left: a jump's own height does not count
		var drop := _peak_y - global_position.y
		if drop >= _land_dip_min_fall:
			var hard := _fall_speed / _land_dip_full_speed if _land_dip_full_speed > 0.0 else drop / 1.5
			_dip = minf(_land_dip, _land_dip * hard)
			var ps := _raid_sounds("player")  # the landing is the loudest step (placeSounds.js footstep)
			_step_sound(float(ps["landVolume"]) * minf(1.6, 0.6 + drop * 0.35))
			health.landed(drop)
			stealth.report_landing()  # a landing is the loudest thing you do
	if on_floor or global_position.y > _peak_y:
		_peak_y = global_position.y  # highest point of this jump or fall
	_was_on_floor = on_floor
	if not _slide.active:
		_footsteps(delta, on_floor and not _prone.active)  # a slide scrapes, it has no steps; crawling neither

	_update_camera(delta, on_floor)
	_update_arm_pullback(delta)
	if _hands != null:
		_hands.call("set_walk", _bob_amt * _bob_scale(), _bob_phase)

# 1 with an empty bag, 1 - loadSlow with bagCapacityKg (or more) in it; linear between (as the browser game).
func _bag_factor() -> float:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return 1.0
	return 1.0 - float(_cfg["loadSlow"]) * clampf(gs.bag_weight() / float(_cfg["bagCapacityKg"]), 0.0, 1.0)

# Pushing the cart: no running, jumping, crouching or leaning; the cart moves me (scrap_cart.gd push_tick).
func _cart_tick(delta: float) -> void:
	_stairs.stop()
	_jump_buf = 0.0
	_slide.stop()
	_crouch_toggle = false
	_running = false
	_air_run = false
	_load_factor = 1.0   # the cart has its own rules
	_lean_want = Vector2.ZERO
	if _prone.active:
		_rise([true, false])
	elif _crouched and _room_to_stand():
		_apply_capsule(false)
	_stamina = minf(1.0, _stamina + delta / _refill_walking)
	cart.push_tick(self, delta, health.speed_factor(), _gravity)
	_peak_y = global_position.y
	_was_on_floor = true
	_footsteps(delta, true)
	_update_camera(delta, true)
	_update_arm_pullback(delta)
	if _hands != null:
		_hands.call("set_walk", _bob_amt * _bob_scale(), _bob_phase)

# In the saddle: no walking, jumping, crouching or leaning; the bike moves me and sets the view (ride_bike.gd ride_tick).
func _bike_tick(delta: float) -> void:
	_stairs.stop()
	_jump_buf = 0.0
	_slide.stop()
	_crouch_toggle = false
	_running = false
	_air_run = false
	_load_factor = 1.0
	_lean_want = Vector2.ZERO
	if _prone.active:
		_rise([true, false])
	elif _crouched and _room_to_stand():
		_apply_capsule(false)
	if _winded and _stamina >= _sprint_again_at:
		_winded = false
	var ridden := bike
	# Pedalling hard costs the same breath as running.
	if ridden.ride_tick(self, delta, health.speed_factor(), not _winded and health.can_sprint(), _gravity):
		_stamina = maxf(0.0, _stamina - delta / _sprint_seconds)
		_winded = _stamina <= 0.0
	else:
		_stamina = minf(1.0, _stamina + delta / (_refill_walking * health.breath_time_factor()))
	_peak_y = global_position.y
	_was_on_floor = true
	_eye = ridden.eye  # getting off, the view rises from the saddle's height
	_update_camera(delta, bike == null)  # no head bob in the saddle
	ridden.pose_view(delta)
	_store_view()
	_update_arm_pullback(delta)
	if _hands != null:
		_hands.call("set_walk", _bob_amt * _bob_scale(), _bob_phase)

# Space at a ledge (see player_ledge.gd). True = the climb started (input is off until it ends; the mouse still looks).
func _try_ledge() -> bool:
	if not hands_free:
		return false  # cuffed (#241): no hands to pull up with; Space is a plain jump
	if _ledge.rest > 0.0:
		return false
	var found: Dictionary = _ledge.find(self, -global_transform.basis.z, _launch_y)
	if found.is_empty():
		return false
	_slide.stop()
	_jump_buf = 0.0
	velocity = Vector3.ZERO
	_ledge.start(self, found, _eye, health.climb_time_factor())
	_step_sound(float(_raid_sounds("player")["walkVolume"]))  # hands on the edge
	return true

func _climb_tick(delta: float) -> void:
	_stairs.stop()
	var done: bool = _ledge.step(self, delta)
	_eye = _ledge.eye
	velocity = Vector3.ZERO
	_lean_want = Vector2.ZERO
	if done:  # standing on top (or crouched, if there is no room to stand)
		var stand: bool = _ledge.finished_stand
		_crouch_toggle = not stand
		_apply_capsule(not stand)
		_peak_y = global_position.y
		_launch_y = global_position.y
		_was_on_floor = true
		_coyote = _coyote_time
		_dip = _land_dip * 0.75  # the camera dips as you get your weight over the edge
		_step_sound(float(_raid_sounds("player")["walkVolume"]))
	_update_camera(delta, false)
	_update_arm_pullback(delta)
	if _hands != null:
		_hands.call("set_walk", _bob_amt * _bob_scale(), _bob_phase)

# Grab a ladder (called by Ladder's Interactable). From the ground you start at the bottom, from the walkway at the top.
func start_climb(ladder: Node3D) -> void:
	if _ladder.active or _ledge.active:
		return
	_crouch_toggle = false
	_slide.stop()
	if _crouched:
		_apply_capsule(false)
	_lean_want = Vector2.ZERO
	var seen := head_world_position()
	_ladder.start(self, ladder)
	_ladder_tick(0.0)
	_blend_view_from(seen)

# On a ladder: W up, S down, E lets go; nothing else moves you (the mouse still looks).
func _ladder_tick(delta: float) -> void:
	_stairs.stop()
	var dir := _axis("move_back", "move_forward")
	var seen := head_world_position()
	var res: int = _ladder.tick(self, delta, dir, Input.is_action_pressed("interact"), 0.0, health.climb_time_factor())
	_lean_want = Vector2.ZERO
	_hover = 0.0
	_peak_y = global_position.y
	_launch_y = global_position.y
	_was_on_floor = res != LadderScript.Result.LET_GO
	_coyote = 0.0
	if res == LadderScript.Result.TOP or res == LadderScript.Result.BOTTOM:
		_coyote = _coyote_time
	if _ladder.active and _ladder.stepped >= 0.5:  # a rung sound every ~0.5 m, quieter than walking
		_ladder.stepped = 0.0
		_step_sound(float(_raid_sounds("player")["walkVolume"]) * 0.6)
	_update_camera(delta, false)
	if res == LadderScript.Result.TOP or res == LadderScript.Result.BOTTOM:
		_blend_view_from(seen)
	_update_arm_pullback(delta)
	if _hands != null:
		_hands.call("set_walk", 0.0, _bob_phase)

# The ladder puts the body somewhere else at once; the view glides there instead (#1084). Position only: the mouse keeps
# the view. The time comes from the way to go, for any ladder, so that no tick moves it more than ladderBlendStep.
func _blend_view_from(seen: Vector3) -> void:
	var off := seen - head_world_position()
	_blend_len = clampf(1.0 / (1.0 - BLEND_RAMP) * off.length() / (float(_cfg["ladderBlendStep"]) * 60.0), float(_cfg["ladderBlendMin"]), float(_cfg["ladderBlendMax"]))
	_blend_from = off
	_blend_t = 0.0
	_head.position += global_basis.inverse() * off
	_store_view()
	_snap_view()

func _view_offset(delta: float) -> Vector3:
	if _blend_t >= _blend_len:
		return Vector3.ZERO
	_blend_t += delta
	return global_basis.inverse() * _blend_from * (1.0 - _ease_ramps(minf(1.0, _blend_t / _blend_len)))

# 0..1 -> 0..1: speeds up over the first BLEND_RAMP of the time, steady, slows over the last; the top speed is only
# 1 / (1 - BLEND_RAMP) of the mean (smoothstep's is 1.5 of it), so a long way does not need a long time.
const BLEND_RAMP := 1.0 / 6.0
static func _ease_ramps(t: float) -> float:
	var top := 1.0 / (1.0 - BLEND_RAMP)
	if t < BLEND_RAMP:
		return top * t * t / (2.0 * BLEND_RAMP)
	if t > 1.0 - BLEND_RAMP:
		return 1.0 - top * (1.0 - t) * (1.0 - t) / (2.0 * BLEND_RAMP)
	return top * (t - BLEND_RAMP * 0.5)

# Slide: C or Ctrl while sprinting (see player_slide.gd). Returns true if a slide started.
func _try_slide(by_ctrl: bool) -> bool:
	if _slide.active or _ledge.active or _crouched or not _running or _winded or not is_grounded():
		return false
	if not health.can_slide():
		return false
	if _stamina < _slide.stamina_cost():
		return false
	var h := Vector3(velocity.x, 0.0, velocity.z)
	if h.length_squared() <= 1.0:
		return false
	_slide.start(h, by_ctrl)
	_stamina -= _slide.stamina_cost()
	_apply_capsule(true)
	if not by_ctrl:
		_crouch_toggle = true  # afterwards you stay crouched (C is a toggle)
	return true

# What the stealth numbers need to know about you right now (read by player_stealth.gd every frame).
func stealth_state() -> Dictionary:
	var climbing: bool = ladder_active
	return {
		"crouched": _crouched or _crouch_toggle,
		"prone": _prone.active,
		"slide": _slide.active,
		"limp": health.noise_factor(),
		"torch": _flashlight.visible,
		"speed": Vector2(velocity.x, velocity.z).length() / _load_factor,  # noise follows what you do, not the bag's slowing
		"run_speed": _run_speed,
		"on_floor": is_grounded(),
		"ledge": _ledge.active,
		"climbing": climbing,
		"climb_moving": climbing and absf(_axis("move_back", "move_forward")) > 0.0,
		"panting": 1.0 - _stamina if _winded else 0.0,  # out of breath after a sprint: loud even standing still
	}

# 0..1: how far into the present step you are, 0 at the footfall you hear (fp_sway.gd moves the hands by it).
func step_progress() -> float: return _walked / _limp.stride(float(_raid_sounds("player")["runStride" if _running else "walkStride"]), health.level("legs"))

# Where the camera is in the world (the leaned head, bob and step easing included): guards will look at this.
func head_world_position() -> Vector3:
	if _view_blended:   # asked between ticks: the tick value, not the drawn one
		return to_global(_tick_head + _head.basis * _camera.position)
	return _camera.global_position

# RAID_SOUNDS.<section> from data/raidSounds.json (volumes and strides, the same as the JS game).
func _raid_sounds(section: String) -> Dictionary:
	return (GameData.load_data("raidSounds")["RAID_SOUNDS"] as Dictionary)[section] as Dictionary

func _sfx_volume(key: String) -> float:
	return float(_raid_sounds("ui")[key + "Volume"])

# The sfx.json key for a step on `surface` (a stealth.json SURFACES key, #1242); a floor without its own files yet sounds as concrete ("step").
static func step_sound_name(surface: String) -> String:
	var row: Variant = (GameData.load_data("stealth")["SURFACES"] as Dictionary).get(surface)
	var sound := String((row as Dictionary)["sound"]) if row is Dictionary else ""
	return sound if (GameData.load_data("sfx")["SFX"]["sounds"] as Dictionary).has(sound) else "step"

# The floor under your feet, for the step sound and for how loud the step is to guards and dogs (player_stealth.gd, #1254):
# as a thrown stone finds it (the collider's "surface" tag, else the place's surface map: depot 6's yard is one untagged slab).
func step_surface() -> String:
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.2, global_position + Vector3.DOWN * 0.6, 1, [get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return "concrete" if hit.is_empty() else ThrowingScript.surface_of_hit(hit, self)

# One step sound of the floor under you (3 variants, pitch jitter as placeSounds.js). `bad`: the hurt leg's foot, heavy and dragged (#763).
func _step_sound(volume: float, bad := false) -> void:
	var cfg: Dictionary = GameData.load_data("health")["LIMP"]
	if bad:
		volume *= float((cfg["heavyStep"] as Array)[health.level("legs")])
		health.drag_step()
	var p := Sfx.play(step_sound_name(step_surface()), volume, float(_raid_sounds("player")["pitchJitter"]))
	if bad and p != null:
		p.pitch_scale *= float(cfg["heavyPitch"])

# Footsteps by distance walked, not time (as placeSounds.js): slow creeping is slow and quiet, running is louder.
# Which sound a step makes depends on the floor (_step_sound).
# (Counted in --headless too, where nothing is heard: the limping view follows these steps.)
func _footsteps(_delta: float, on_floor: bool) -> void:
	var ps := _raid_sounds("player")
	var walk_stride := float(ps["walkStride"])
	var dist := Vector2(velocity.x, velocity.z).length() * _delta
	if not on_floor or dist < 0.001:
		_walked = minf(_walked, walk_stride * 0.5) if on_floor else _walked  # standing still: silence
		return
	_walked += dist
	var legs: int = health.level("legs")
	if _walked >= _limp.stride(float(ps["runStride"]) if _running else walk_stride, legs):
		_walked = 0.0
		var vol := float(ps["runVolume"]) if _running else float(ps["walkVolume"]) * (float(ps["crouchVolume"]) if _crouched else 1.0)
		_step_sound(vol, _limp.footfall(legs))

func _update_camera(delta: float, on_floor: bool) -> void:
	var target_eye := _eye_crouch if (_crouched or _crouch_toggle) else _eye_stand
	if _prone.active:
		target_eye = _prone.eye
	var ease_rate := _crouch_ease
	if _slide.active:
		target_eye = _slide.eye_height()
		ease_rate *= 2.5  # drop fast into a slide
	if not _ledge.active:  # (while climbing the ledge sets the eye itself)
		_eye = lerpf(_eye, target_eye, 1.0 - exp(-ease_rate * delta))

	# Head bob while walking on the ground.
	var hspeed := Vector2(velocity.x, velocity.z).length()
	var bob_target := minf(hspeed / _walk_speed, 1.2) if on_floor else 0.0
	_bob_amt = lerpf(_bob_amt, bob_target, 1.0 - exp(-10.0 * delta))
	_bob_phase += hspeed * delta / STRIDE_LENGTH * TAU
	# One dip for each footstep you hear, lowest as the foot lands. Faster than that reads as a shaking picture (#1076).
	_bob_wave = lerpf(_bob_wave, -cos(TAU * step_progress()), 1.0 - exp(-BOB_FOLLOW * delta))
	var bob := _bob_wave * _bob_amount * _bob_amt * _bob_scale()
	_feel.update(delta, velocity.dot(global_basis.x) if on_floor else 0.0, _bob_scale())

	_dip -= _dip * minf(1.0, delta * _land_dip_recover)
	_stairs.update(delta)
	_lean.update(self, delta, _lean_want.x, _lean_want.y, _eye, _crouched)
	var ps := _raid_sounds("player")
	var legs: int = health.level("legs")
	var step_len: float = _limp.stride(float(ps["runStride"] if _running else ps["walkStride"]), legs)
	_limp.update(delta, legs, on_floor and hspeed > 0.3 and not _slide.active, _walked / step_len, _bob_scale(), bool(Engine.get_meta("tilt_on", true)), health.sway_deg(), health.sway_dip_m())
	_head.position = Vector3(_lean.offset.x, _eye + _limp.cam_y + bob - (_dip + _feel.nod if bool(Engine.get_meta("dip_on", true)) else 0.0) + _stairs.cam_offset + _lean.offset.y, _lean.offset.z - (_feel.nod if bool(Engine.get_meta("dip_on", true)) else 0.0)) + _view_offset(delta)
	# Camera roll: the lean tilts it, a slide tilts it a little the other way round.
	_slide_roll = lerpf(_slide_roll, _slide.tilt() if _slide.active else 0.0, 1.0 - exp(-10.0 * delta))
	_head.rotation.z = (_lean.roll + _slide_roll + _limp.cam_roll + _feel.roll) if bool(Engine.get_meta("tilt_on", true)) else 0.0  # comfort: no roll

	# A little wider field of view while sprinting (and sliding).
	var boost_on := bool(Engine.get_meta("sprint_fov_on", true))
	var fov_target := float(Engine.get_meta("fov", _base_fov)) + (_fov_boost if boost_on and (_running or _slide.active) else 0.0)
	_camera.fov = lerpf(_camera.fov, fov_target, 1.0 - exp(-_fov_ease * delta))
	_store_view()
