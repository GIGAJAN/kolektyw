# Looking down into the open sack (#678): the picture that bag_window.gd shows while the bag is open. Its own small
# SubViewport with its own world, the same PS1 pixels as the game (pattern: title_stairwell.gd). The mouse is the torch; the
# thing in the beam is chosen by the nearest visible bit of it on the picture, no physics. Numbers: data/bag_view.json.
extends Control

const GameData := preload("res://scripts/game_data.gd")
const RetroPass := preload("res://scripts/retro_pass.gd")
const RETRO := preload("res://shaders/retro.gdshader")
const PixelFont := preload("res://scripts/pixel_font.gd")
const SackSet := preload("res://scripts/bag_sack_set.gd")

signal chosen(index: int)
signal thrown

var vp: SubViewport
var camera: Camera3D
var sack: Node3D
var mouse_on := true  # the picture tool switches it off, so the real mouse does not steer the torch

var _cfg: Dictionary
var _selected := -1
var _by_mouse := false  # the mouse holds the beam itself; keys and tests send it to the chosen thing
var _texts := {"name": "", "about": "", "load": "", "full": false}
var _dither: ColorRect
var _name: Label
var _about: Label
var _load: Label
var _torch: SpotLight3D
var _aim := Vector3.ZERO
var _goal := Vector3.ZERO
var _t := 0.0

func _ready() -> void:
	_cfg = GameData.load_data("bag_view")["BAG_VIEW"]
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	vp = SubViewport.new()
	vp.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF  # this small scene is moved per drawn frame (#701)
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.positional_shadow_atlas_size = 2048
	vp.size = Vector2i(768, 432)
	add_child(vp)
	sack = SackSet.new()
	sack.setup(_cfg)
	vp.add_child(sack)
	_add_camera()
	_dither = ColorRect.new()
	_dither.set_anchors_preset(Control.PRESET_FULL_RECT)
	var m := ShaderMaterial.new()
	m.shader = RETRO
	_dither.material = m
	vp.add_child(_dither)
	_name = _caption(PixelFont.heading(), HORIZONTAL_ALIGNMENT_LEFT)
	_about = _caption(PixelFont.body(), HORIZONTAL_ALIGNMENT_LEFT)
	_load = _caption(PixelFont.body(), HORIZONTAL_ALIGNMENT_RIGHT)
	var pic := TextureRect.new()
	pic.texture = vp.get_texture()
	pic.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	pic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	pic.stretch_mode = TextureRect.STRETCH_SCALE
	pic.set_anchors_preset(Control.PRESET_FULL_RECT)
	pic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(pic)
	get_window().size_changed.connect(_fit)
	_goal = _v(_cfg["camera"]["look"])
	_aim = _goal
	_fit()

static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

func _add_camera() -> void:
	var c: Dictionary = _cfg["camera"]
	camera = Camera3D.new()
	camera.near = 0.05
	camera.far = 8.0
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Palette.NEAR_BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Palette.DAYLIGHT_COLD.lerp(Palette.CONCRETE, 0.5)
	env.ambient_light_energy = float(_cfg["ambient"])
	camera.environment = env
	vp.add_child(camera)
	camera.look_at_from_position(_v(c["pos"]), _v(c["look"]))
	camera.current = true
	var t: Dictionary = _cfg["torch"]
	_torch = SpotLight3D.new()
	_torch.light_color = Palette.TORCH_BULB
	_torch.spot_range = float(t["range"])
	_torch.spot_angle = float(t["angle"])
	_torch.spot_attenuation = float(t["attenuation"])
	_torch.spot_angle_attenuation = 0.35
	_torch.light_projector = load("res://materials/title/beam_spot.png")  # the same cheap hand torch as on the title screen
	_torch.light_specular = 0.0
	_torch.light_energy = float(t["energy"])
	_torch.shadow_enabled = true
	_torch.shadow_bias = 0.01
	_torch.shadow_blur = 0.4
	_torch.position = camera.position + _v(t["offset"])
	vp.add_child(_torch)
	var spill := OmniLight3D.new()  # what the beam throws around it: keeps the rest of the pile guessable
	spill.light_color = Palette.TORCH_BULB
	spill.light_energy = float(_cfg["spill"])
	spill.omni_range = 2.4
	spill.light_specular = 0.0
	spill.position = _torch.position
	vp.add_child(spill)

func _caption(f: FontFile, side: HorizontalAlignment) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", f)
	l.add_theme_color_override("font_outline_color", Palette.NEAR_BLACK)
	l.add_theme_constant_override("outline_size", 1)
	l.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = side
	vp.add_child(l)
	return l

func _fit() -> void:
	var win := Vector2(get_window().size)
	if win.y < 2.0:
		return
	var r := GameData.load_data("retro")["RETRO"] as Dictionary
	var on := bool(Engine.get_meta("retro_on", true))
	var h := RetroPass.small_height(win.y, r) if on else int(win.y)
	vp.size = Vector2i(int(roundf(win.x * h / win.y)), h)
	var half := tan(deg_to_rad(float(_cfg["camera"]["fov"])) * 0.5)
	camera.fov = rad_to_deg(2.0 * atan(half * maxf(1.0, 4.0 / 3.0 * win.y / win.x)))
	_dither.visible = on
	var m := _dither.material as ShaderMaterial
	m.set_shader_parameter("levels", float(r["levels"]))
	m.set_shader_parameter("strength", float(r["dither"]))
	m.set_shader_parameter("res", Vector2(vp.size))
	_write()

# ---- what bag_window.gd tells it ----

func show_bag(bag: Array, f: float, kg: float) -> void:
	sack.fill(bag, f, kg)

# The chosen thing (-1 = none) and the captions: its name, its weight and contents, the load of the sack.
func show_choice(index: int, title: String, about: String, load_text: String, full: bool) -> void:
	if index != _selected and index >= 0 and not _by_mouse:
		_goal = centre(index)
	_selected = index
	_texts = {"name": title, "about": about, "load": load_text, "full": full}
	_write()

func take_out(index: int) -> void:
	sack.take_out(index)

func _write() -> void:
	var c: Dictionary = _cfg["caption"]
	var k := maxi(1, roundi(vp.size.y / float(c["pixelEvery"])))
	var side := floorf(vp.size.x * float(c["side"]))
	var wide := vp.size.x - side * 2.0
	_name.text = _texts["name"]
	_about.text = _texts["about"]
	_load.text = _texts["load"]
	_name.add_theme_color_override("font_color", Palette.TEXT_PAPER)
	_about.add_theme_color_override("font_color", Palette.PAPER)
	_load.add_theme_color_override("font_color", Palette.WARNING_RED if _texts["full"] else Palette.PAPER)
	var y := floorf(vp.size.y * (1.0 - float(c["bottom"])))
	var load_w := PixelFont.ADVANCE * k * (_load.text.length() + 1)
	var low := y
	for l: Label in [_load, _about, _name]:
		var fs := PixelFont.size_of(l.get_theme_font("font"), k)
		l.add_theme_font_size_override("font_size", fs)
		l.size.x = load_w if l == _load else (wide - load_w - side if l == _about else wide)
		l.size.y = l.get_line_count() * l.get_theme_font("font").get_height(fs)
		if l == _name:
			y = low - _about.size.y - 2 * k
		l.position = Vector2(vp.size.x - side - load_w if l == _load else side, floorf(y - l.size.y))

# ---- pointing ----

func centre(index: int) -> Vector3:
	var n := Vector3.ZERO
	var many := 0
	for c: Array in sack.cells:
		if c[1] == index:
			n += c[0]
			many += 1
	var t: Transform3D = sack.things[index]["rest"]
	return n / many if many > 0 else t.origin + Vector3(0, 0.05, 0)

func on_picture(index: int) -> Vector2:
	return camera.unproject_position(centre(index))

func pick_at(p: Vector2) -> int:
	var best := -1
	var d := float(_cfg["pickRadius"]) * vp.size.y
	for c: Array in sack.cells:
		var e := camera.unproject_position(c[0]).distance_to(p)
		if e < d:
			d = e
			best = c[1]
	return best

func _input(event: InputEvent) -> void:
	if not is_visible_in_tree():
		return
	var click: bool = event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT
	if mouse_on and (event is InputEventMouseMotion or click):
		var p := (make_input_local(event) as InputEventMouse).position / size * Vector2(vp.size)
		var i := pick_at(p)
		var from := camera.project_ray_origin(p)
		var ray := camera.project_ray_normal(p)
		var under := from + ray * ((from.y - 0.18) / maxf(0.05, -ray.y))  # where the beam meets the pile
		_goal = under if i < 0 else under.lerp(centre(i), float(_cfg["torch"]["magnet"]))
		if i != _selected:
			_by_mouse = true
			chosen.emit(i)
			_by_mouse = false
		if click:
			get_viewport().set_input_as_handled()
			if i >= 0:
				thrown.emit()
		return
	var step := 0
	if event.is_action_pressed("ui_right", true) or event.is_action_pressed("ui_down", true):
		step = 1
	elif event.is_action_pressed("ui_left", true) or event.is_action_pressed("ui_up", true):
		step = -1
	if step != 0:
		get_viewport().set_input_as_handled()
		var n: int = sack.things.size()
		if n > 0:
			chosen.emit((0 if step > 0 else n - 1) if _selected < 0 else posmod(_selected + step, n))
	elif event.is_action_pressed("ui_accept") or event.is_action_pressed("interact"):
		get_viewport().set_input_as_handled()
		if _selected >= 0:
			thrown.emit()

func _process(delta: float) -> void:
	_t += delta
	var c: Dictionary = _cfg["camera"]
	var t: Dictionary = _cfg["torch"]
	# Opening: the head goes down to the sack
	var u := 1.0 - ease(minf(_t / float(c["openSeconds"]), 1.0), 0.4)
	camera.look_at_from_position(_v(c["pos"]) * sack.size, _v(c["look"]) * sack.size)
	_torch.position = camera.position + _v(t["offset"])
	camera.rotate_object_local(Vector3.RIGHT, deg_to_rad(float(c["openFromPitch"])) * u)
	_aim = _aim.lerp(_goal, 1.0 - exp(-float(t["ease"]) * delta))
	var shake := Vector3(sin(_t * 1.3) + sin(_t * 3.1) * 0.4, 0.0, sin(_t * 1.7 + 1.0)) * float(t["sway"])
	_torch.look_at(_aim + shake)
	_torch.light_energy = lerpf(_torch.light_energy, float(t["focusEnergy"] if _selected >= 0 else t["energy"]), 1.0 - exp(-8.0 * delta))
	sack.animate(delta, _selected)
