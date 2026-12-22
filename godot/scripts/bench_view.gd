# Base of the "bench" screens (#686): a spot you look at instead of a window with rows. Made for the scrapyard's scale (#685),
# shared with the pawnshop's counter. A small SubViewport with its own world, PS1 pixels, the mouse is a hand torch, a caption
# in the game's font, no physics. A child calls start() with its set (bench_set.gd) and its numbers, and says which things can
# be pointed at: ids() and centre(). It only shows and says what was picked; the rules stay in the child's panel (bench_panel.gd).
# Numbers a child needs in its data file: camera, ambient, torch, caption, pickRadius, nav.
extends Control

const GameData := preload("res://scripts/game_data.gd")
const RetroPass := preload("res://scripts/retro_pass.gd")
const RETRO := preload("res://shaders/retro.gdshader")
const PixelFont := preload("res://scripts/pixel_font.gd")
const BEAM := preload("res://materials/title/beam_spot.png")

signal picked(id: String)       # clicked or Enter
signal focus_changed(id: String)

var focused := ""
var active := true
var camera: Camera3D
var vp: SubViewport

var _cfg: Dictionary
var _set: Node3D
var _view: TextureRect
var _dither: ColorRect
var _labels: Array[Label] = []  # heading, details, bottom line
var _torch: SpotLight3D
var _aim := Vector3.ZERO
var _goal := Vector3.ZERO
var _t := 0.0

# `set_node` builds itself from the numbers in `cfg`; both come from the child's _ready.
func start(set_node: Node3D, cfg: Dictionary) -> void:
	_cfg = cfg
	_set = set_node
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	vp = SubViewport.new()
	vp.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF  # this small scene is moved per drawn frame (#701)
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.positional_shadow_atlas_size = 2048
	vp.size = Vector2i(768, 432)
	add_child(vp)
	vp.add_child(_set)
	_set.build(_cfg)
	_add_camera()
	_dither = ColorRect.new()
	_dither.set_anchors_preset(Control.PRESET_FULL_RECT)
	var m := ShaderMaterial.new()
	m.shader = RETRO
	_dither.material = m
	vp.add_child(_dither)
	for f: FontFile in [PixelFont.heading(), PixelFont.body(), PixelFont.body()]:
		_labels.append(_caption_label(f))
	_view = TextureRect.new()
	_view.texture = vp.get_texture()
	_view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_view.stretch_mode = TextureRect.STRETCH_SCALE
	_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_view)
	get_window().size_changed.connect(_fit)
	_goal = _v(_cfg["torch"]["rest"])
	_aim = _goal
	_fit()

static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

func _add_camera() -> void:
	var c: Dictionary = _cfg["camera"]
	camera = Camera3D.new()
	camera.position = _v(c["pos"])
	camera.rotation_degrees = Vector3(c["pitch"], c["yaw"], 0.0)
	camera.fov = float(c["fov"])
	camera.near = 0.03
	camera.far = 8.0
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Palette.NEAR_BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Palette.DAYLIGHT_COLD.lerp(Palette.CONCRETE, 0.5)
	env.ambient_light_energy = float(_cfg["ambient"])
	camera.environment = env
	vp.add_child(camera)
	camera.current = true
	var t: Dictionary = _cfg["torch"]
	_torch = _beam(BEAM, float(t["angle"]), float(t["range"]), float(t["attenuation"]))
	_torch.shadow_enabled = true
	_torch.shadow_bias = 0.01
	_torch.shadow_blur = 0.3
	_torch.position = camera.position + _v(t["offset"])

func _beam(tex: Texture2D, angle: float, reach: float, fall: float) -> SpotLight3D:
	var l := SpotLight3D.new()
	l.light_color = Palette.TORCH_BULB
	l.light_projector = tex
	l.spot_angle = angle
	l.spot_range = reach
	l.spot_attenuation = fall
	l.spot_angle_attenuation = 0.2
	l.light_specular = 0.0
	vp.add_child(l)
	return l

func _caption_label(f: FontFile) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", f)
	l.add_theme_color_override("font_outline_color", Palette.NEAR_BLACK)
	l.add_theme_constant_override("outline_size", 1)  # the font brings its own drawn outline
	l.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vp.add_child(l)
	return l

# The small picture has the same height rule as the game's PS1 pass; with "Styl retro" off it is drawn sharp.
func _fit() -> void:
	var win := Vector2(get_window().size)
	if win.y < 2.0:
		return
	var r := GameData.load_data("retro")["RETRO"] as Dictionary
	var on := bool(Engine.get_meta("retro_on", true))
	var h := RetroPass.small_height(win.y, r) if on else int(win.y)
	vp.size = Vector2i(int(roundf(win.x * h / win.y)), h)
	var half := tan(deg_to_rad(float(_cfg["camera"]["fov"])) * 0.5)
	camera.fov = rad_to_deg(2.0 * atan(half * maxf(1.0, 16.0 / 9.0 * win.y / win.x)))
	_dither.visible = on
	var m := _dither.material as ShaderMaterial
	m.set_shader_parameter("levels", float(r["levels"]))
	m.set_shader_parameter("strength", float(r["dither"]))
	m.set_shader_parameter("res", Vector2(vp.size))
	for l in _labels:
		l.add_theme_font_size_override("font_size", PixelFont.size_of(l.get_theme_font("font"), maxi(1, roundi(h / float(_cfg["caption"]["pixelEvery"])))))
	_place_caption()

# A baked picture to write on.
static func picture(path: String) -> Image:
	var img := (load(path) as Texture2D).get_image()
	img.clear_mipmaps()
	if img.is_compressed():
		img.decompress()
	return img

func set_caption(head: String, body: String, foot: String) -> void:
	for i in 3:
		_labels[i].text = [head, body, foot][i]
	_labels[0].add_theme_color_override("font_color", Palette.TEXT_PAPER)
	_labels[1].add_theme_color_override("font_color", Palette.TEXT_PAPER)
	_labels[2].add_theme_color_override("font_color", Palette.PAPER)
	_place_caption()

func _place_caption() -> void:
	var y := vp.size.y * (1.0 - float(_cfg["caption"]["bottom"]))
	for i: int in [2, 1, 0]:
		var l := _labels[i]
		if l.text == "":
			continue
		l.size.x = floorf(vp.size.x * 0.94)
		l.size.y = l.get_line_count() * l.get_theme_font("font").get_height(l.get_theme_font_size("font_size"))
		y -= l.size.y
		l.position = Vector2(floorf((vp.size.x - l.size.x) * 0.5), floorf(y))  # whole pixels

# ---- pointing at things ----

# Children override: everything that can be selected, and where it is.
func ids() -> Array:
	return []

func centre(_id: String) -> Vector3:
	return Vector3.ZERO

# The things picked by being nearest to the pointer (all of them, unless a child finds some another way).
func _spots() -> Array:
	return ids()

# What the arrow keys select first.
func _first() -> String:
	return ids()[0] if not ids().is_empty() else ""

func on_picture(id: String) -> Vector2:
	return camera.unproject_position(centre(id))

func pick_at(p: Vector2) -> String:
	var best := ""
	var d := float(_cfg["pickRadius"]) * vp.size.y
	for id: String in _spots():
		var e := on_picture(id).distance_to(p)
		if e < d:
			d = e
			best = id
	return best

func focus(id: String) -> void:
	focused = id
	_goal = centre(id) if id != "" else _v(_cfg["torch"]["rest"])
	focus_changed.emit(id)

func neighbour(id: String, dir: Vector2) -> String:
	if id == "" or not ids().has(id):
		return _first()
	var best := id
	var score := INF
	for other: String in ids():
		var d := on_picture(other) - on_picture(id)
		var along := d.dot(dir)
		var side := absf(d.dot(dir.orthogonal()))
		if other == id or along < 4.0 or side > along * 3.0:
			continue
		var s := along + side * float(_cfg["nav"]["sideways"])
		if s < score:
			score = s
			best = other
	return best

func _input(event: InputEvent) -> void:
	if not active or not is_visible_in_tree():
		return
	if event is InputEventMouseMotion or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		var p := (make_input_local(event) as InputEventMouse).position / size * Vector2(vp.size)
		var id := pick_at(p)
		if id != focused:
			focus(id)
		_goal = camera.project_position(p, float(_cfg["torch"]["mouseDepth"]))
		if id != "":
			_goal = _goal.lerp(centre(id), float(_cfg["torch"]["magnet"]))
		if event is InputEventMouseButton:
			get_viewport().set_input_as_handled()
			if id != "":
				picked.emit(id)
		return
	for a: Array in [["ui_left", Vector2.LEFT], ["ui_right", Vector2.RIGHT], ["ui_up", Vector2.UP], ["ui_down", Vector2.DOWN]]:
		if event.is_action_pressed(a[0], true):
			get_viewport().set_input_as_handled()
			focus(neighbour(focused, a[1]))
			return
	if event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		if focused == "":
			focus(neighbour("", Vector2.ZERO))
		else:
			picked.emit(focused)

func _process(delta: float) -> void:
	_t += delta
	_set.animate(_t, _cfg)
	var t: Dictionary = _cfg["torch"]
	_aim = _aim.lerp(_goal, 1.0 - exp(-float(t["ease"]) * delta))
	var shake := Vector3(sin(_t * 1.3) + sin(_t * 3.1) * 0.4, sin(_t * 1.7 + 1.0), 0.0) * float(_cfg["camera"]["sway"])
	_torch.look_at(_aim + shake)
	var k := 1.0 - exp(-8.0 * delta)
	_torch.light_energy = lerpf(_torch.light_energy, float(t["focusEnergy"] if focused != "" else t["energy"]), k)
