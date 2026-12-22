# Holds the arm with the watch up in front of your eyes (#675), over whatever the game shows: the pause (pause_watch.gd) and later
# the time left in a raid (raid_watch.gd, #676). A world of its own, so it never clips into a wall, throws no shadow on the place and costs
# nothing while it is down; its light copies the place: your torch from the right, the strongest lamp you stand under, the
# place's own dusk. Drawn as coarse as the game (retro_pass.gd), dithered by wrist_view.gdshader.
#   show_time(minutes since midnight), raise(), lower() (raise(true / false, at once) for both), k = 0 down .. 1 up,
#   on_screen(point of the watch) -> 0..1 of the picture
extends Control

const GameData := preload("res://scripts/game_data.gd")
const RetroPass := preload("res://scripts/retro_pass.gd")
const Wristwatch := preload("res://scripts/wristwatch.gd")
const SHADER := preload("res://shaders/wrist_view.gdshader")

var watch: Wristwatch
var k := 0.0
var cfg: Dictionary
var change := {}                # set before it enters the tree: entries of cfg that are different for this one
var shade := 1.0                # 0 = the corners of the screen stay as they are
var pointer := Vector2(0.5, 0.5)  # 0..1: the torch in the other hand leans after it a little

var vp: SubViewport
var _cam: Camera3D
var _view: TextureRect
var _mat: ShaderMaterial
var _torch: OmniLight3D
var _lamp: DirectionalLight3D   # the strongest light of the place
var _env: Environment
var _up := false
var _look_in := 0.0
var _lights: Array[Node] = []   # of the place, looked up once per raise: a raid goes on under it, a search of the whole place would stutter
var _t := 0.0

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # moved per drawn frame (#701)
	cfg = GameData.load_data("wristwatch")["WRISTWATCH"].duplicate(true)
	cfg.merge(change, true)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.transparent_bg = true
	vp.positional_shadow_atlas_size = 1024
	add_child(vp)
	_env = Environment.new()
	_env.background_mode = Environment.BG_COLOR
	_env.background_color = Palette.NEAR_BLACK
	_env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	_cam = Camera3D.new()
	_cam.near = 0.02
	_cam.far = 2.0
	_cam.environment = _env
	vp.add_child(_cam)
	_cam.make_current()
	watch = Wristwatch.new()
	vp.add_child(watch)
	watch.build(cfg)
	var t: Dictionary = cfg["torch"]
	_torch = OmniLight3D.new()
	_torch.omni_range = float(t["range"])
	_torch.omni_attenuation = float(t["attenuation"])
	_torch.light_specular = 0.15
	_torch.shadow_enabled = true
	_torch.shadow_bias = 0.01
	_torch.shadow_normal_bias = 0.3
	vp.add_child(_torch)
	_lamp = DirectionalLight3D.new()
	_lamp.light_specular = 0.1
	_lamp.visible = false
	vp.add_child(_lamp)
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter("dark", Palette.NEAR_BLACK)
	_mat.set_shader_parameter("clear_to", float(cfg["shade"]["clearTo"]))
	_view = TextureRect.new()
	_view.texture = vp.get_texture()
	_view.material = _mat
	_view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_view.stretch_mode = TextureRect.STRETCH_SCALE
	_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_view)
	get_window().size_changed.connect(fit)
	fit()
	_place()

func fit(win := Vector2.ZERO) -> void:
	if win == Vector2.ZERO:
		win = Vector2(get_window().size)
	if win.y < 2.0:
		return
	var r: Dictionary = GameData.load_data("retro")["RETRO"]
	var on := bool(Engine.get_meta("retro_on", true))
	var h := RetroPass.small_height(win.y, r) if on else int(win.y)
	vp.size = Vector2i(maxi(2, roundi(win.x * h / win.y)), h)
	_mat.set_shader_parameter("res", Vector2(vp.size))
	_mat.set_shader_parameter("levels", float(r["levels"]) if on else 255.0)
	_mat.set_shader_parameter("strength", float(r["dither"]))
	# On a narrow window the arm stays as wide as it was framed for 4:3 and more
	var wide := 4.0 / 3.0
	var shape := float(vp.size.x) / vp.size.y
	var half := tan(deg_to_rad(float(cfg["fov"])) * 0.5) * maxf(1.0, wide / shape)
	_cam.fov = rad_to_deg(atan(half)) * 2.0

func show_time(minutes: float) -> void:
	watch.show_time(minutes)

func lower() -> void:
	raise(false)

func raise(up := true, now := false) -> void:
	if up and not _up:
		_look_in = 0.0
		_lights.clear()
	_up = up
	if now:
		k = 1.0 if up else 0.0
	_place()

func is_up() -> bool:
	return _up

func _process(delta: float) -> void:
	_t += delta
	k = move_toward(k, 1.0 if _up else 0.0, delta / float(cfg["raise"]["seconds"]))
	_look_in -= delta
	if k > 0.0 and _look_in <= 0.0:
		_look_in = float(cfg["scene"]["every"])
		_light_like_the_place()
	_place()

static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

func _place() -> void:
	if watch == null:
		return
	visible = k > 0.0
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS if visible else SubViewport.UPDATE_DISABLED
	var down := 1.0 - (1.0 - pow(1.0 - k, 3.0))
	var r: Dictionary = cfg["raise"]
	var at := _v(cfg["at"]) * Vector3(1, 1, -1) + _v(r["from"]) * down
	at += Vector3(sin(_t * 0.9) * 0.0004, sin(_t * 1.7) * 0.0006, 0.0)   # you breathe
	var turn := (_v(cfg["turn"]) + _v(r["turn"]) * down + Vector3(sin(_t * 1.1) * 0.25, 0.0, sin(_t * 0.7) * 0.3)) * PI / 180.0
	var b := Basis.from_euler(turn)
	watch.transform = Transform3D(b, at - b * watch.dial())
	var t: Dictionary = cfg["torch"]
	var lean := (pointer - Vector2(0.5, 0.5)) * float(t["follow"]) * 2.0
	_torch.position = _v(t["pos"]) + Vector3(lean.x, -lean.y, 0.0)
	_mat.set_shader_parameter("edge", float(cfg["shade"]["edge"]) * shade * smoothstep(0.0, 1.0, k))

# A point of the watch (its own space) on the picture, 0..1 both ways, where it will be once the arm is up and still, or
# where it is `now`.
func on_screen(p: Vector3, now := false) -> Vector2:
	var b := Basis.from_euler(_v(cfg["turn"]) * PI / 180.0)
	var q := _v(cfg["at"]) * Vector3(1, 1, -1) + b * (p - watch.dial())
	if now:
		q = watch.transform * p
	var half := tan(deg_to_rad(_cam.fov) * 0.5)
	return Vector2(0.5 + q.x / -q.z / half * 0.5 * vp.size.y / vp.size.x, 0.5 - q.y / -q.z / half * 0.5)

# ---- the light of the place ----

func _light_like_the_place() -> void:
	var eye := get_tree().root.get_camera_3d()
	var player := get_tree().get_first_node_in_group("player")
	var hand := player.get_node_or_null("Head/Camera3D/Flashlight") as Light3D if player != null else null
	var lit := hand == null or hand.visible
	_torch.light_color = Palette.TORCH_BULB if lit else Palette.DAYLIGHT_COLD
	_torch.light_energy = float(cfg["torch"]["energy" if lit else "offEnergy"])
	_env.ambient_light_color = Palette.DAYLIGHT_COLD if not lit else Palette.FOG_CELLAR.lerp(Palette.TORCH_BULB, 0.4)
	_env.ambient_light_energy = float(cfg["ambient"]["energy"])
	_lamp.visible = false
	if eye == null or not eye.is_inside_tree():
		return
	var best := 0.0
	var space := eye.get_world_3d().direct_space_state
	if _lights.is_empty():
		_lights = get_tree().root.find_children("*", "Light3D", true, false)
	for n: Variant in _lights:
		if not is_instance_valid(n) or not n.is_inside_tree():
			continue
		var l: Light3D = n
		if l == hand or not l.is_visible_in_tree() or l.get_viewport() != eye.get_viewport() or (player != null and player.is_ancestor_of(l)):
			continue
		var strong := l.light_energy
		var to := l.global_basis.z
		if not l is DirectionalLight3D:
			to = l.global_position - eye.global_position
			var far: float = l.get_param(Light3D.PARAM_RANGE)
			if to.length() >= far:
				continue
			strong *= pow(1.0 - to.length() / far, l.get_param(Light3D.PARAM_ATTENUATION))
			if l is SpotLight3D and (-l.global_basis.z).angle_to(-to) > deg_to_rad((l as SpotLight3D).spot_angle):
				continue
		if strong <= best:
			continue
		var end := eye.global_position + (to.normalized() * 30.0 if l is DirectionalLight3D else to * 0.92)
		if space != null and not space.intersect_ray(PhysicsRayQueryParameters3D.create(eye.global_position, end, 1)).is_empty():
			continue   # it is behind a wall
		best = strong
		_lamp.visible = true
		_lamp.light_color = l.light_color
		_lamp.light_energy = minf(float(cfg["scene"]["max"]), strong * float(cfg["scene"]["gain"]))
		var from := (eye.global_basis.orthonormalized().inverse() * to).normalized()
		from.z = maxf(from.z, 0.25)   # it always reaches the dial at least sideways
		from = from.normalized()
		_lamp.basis = Basis.looking_at(-from, Vector3.UP if absf(from.y) < 0.95 else Vector3.RIGHT)
