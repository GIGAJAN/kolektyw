# The picture of the cable-stripping minigame (#684): the bench top in its own small world, under one hard lamp, drawn with the same
# PS1 pixels as the game (same way as the title stairwell). It only shows what strip_minigame.gd decides and turns the mouse into
# the minigame's board coordinates. How deep the blade is can be read from the blade and the cable: see strip_cable.gd.
extends Control

const GameData := preload("res://scripts/game_data.gd")
const RetroPass := preload("res://scripts/retro_pass.gd")
const RETRO := preload("res://shaders/retro.gdshader")
const BenchSet := preload("res://scripts/strip_bench_set.gd")
const PixelFont := preload("res://scripts/pixel_font.gd")
const Cable := preload("res://scripts/strip_cable.gd")

var vp: SubViewport
var camera: Camera3D
var bench: Node3D
var cable: Node3D
var outcome := ""      # "" while cutting, then "clean" | "stuck" (sheath left on) | "ruined"

var _g: Node
var _cfg: Dictionary
var _dither: ColorRect
var _hint: Label
var _lamp: SpotLight3D
var _shade: ColorRect
var _t := 0.0
var _intro := 0.0
var _press := 0.0      # 0 = blade held off the cable, 1 = in it
var _depth := 0.3      # what the blade shows (follows the real depth quickly)
var _curl_from := 0.0  # where along the cable the present paring began
var _curl_zone := ""
var _touched := false
var _away := 0.0
var _track: Array[Vector2] = []

func setup(game: Node, item: String, intro := true) -> void:
	_g = game
	_cfg = GameData.load_data("strip_bench")
	_intro = 0.0 if intro else 1.0
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	vp = SubViewport.new()
	vp.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF  # this small scene is moved per drawn frame (#701)
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.positional_shadow_atlas_size = 2048
	vp.size = Vector2i(768, 432)
	add_child(vp)
	cable = Cable.new()
	cable.setup(game, item, _cfg["cable"])
	vp.add_child(cable)
	bench = BenchSet.new()
	bench.build(_cfg, cable._mats[0], cable._mats[1])
	bench.strap(cable.axis(-0.06), cable.radius)
	vp.add_child(bench)
	_add_camera()
	_shade = ColorRect.new()
	_shade.color = Palette.NEAR_BLACK
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	vp.add_child(_shade)
	_hint = _hint_label()
	_dither = ColorRect.new()
	_dither.set_anchors_preset(Control.PRESET_FULL_RECT)
	var m := ShaderMaterial.new()
	m.shader = RETRO
	_dither.material = m
	vp.add_child(_dither)
	var view := TextureRect.new()
	view.texture = vp.get_texture()
	view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.stretch_mode = TextureRect.STRETCH_SCALE
	view.set_anchors_preset(Control.PRESET_FULL_RECT)
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(view)
	sync(0.0)

func _ready() -> void:
	get_window().size_changed.connect(_fit)
	_fit()

static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

func _add_camera() -> void:
	var c: Dictionary = _cfg["camera"]
	camera = Camera3D.new()
	camera.fov = float(c["fov"])
	camera.near = 0.02
	camera.far = 5.0
	var env := Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = Palette.NEAR_BLACK
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Palette.DAYLIGHT_COLD.lerp(Palette.CONCRETE, 0.5)
	env.ambient_light_energy = float(_cfg["ambient"])
	camera.environment = env
	vp.add_child(camera)
	camera.current = true
	_place_camera()
	var l: Dictionary = _cfg["lamp"]
	_lamp = SpotLight3D.new()
	_lamp.light_color = Palette.FLASHLIGHT
	_lamp.spot_range = float(l["range"])
	_lamp.spot_angle = float(l["angle"])
	_lamp.spot_attenuation = float(l["attenuation"])
	_lamp.spot_angle_attenuation = 0.7
	_lamp.light_specular = 0.0
	_lamp.shadow_enabled = true
	_lamp.shadow_bias = 0.01
	_lamp.shadow_normal_bias = 0.4
	_lamp.shadow_blur = 0.3
	_lamp.look_at_from_position(_v(l["pos"]), _v(l["target"]))
	vp.add_child(_lamp)

func _place_camera() -> void:
	var c: Dictionary = _cfg["camera"]
	var target := _v(c["target"])
	var pos := _v(c["pos"])
	pos = target + (pos - target) * lerpf(1.0, float(c["resultFrom"]), smoothstep(0.0, 1.0, _away))  # lean in to look at the result
	pos = _v(c["introFrom"]).lerp(pos, smoothstep(0.0, 1.0, _intro))
	camera.look_at_from_position(pos, target)
	camera.rotate_object_local(Vector3.BACK, deg_to_rad(float(c["roll"])))

func _hint_label() -> Label:  # the game's own letters (#670), in the small picture like the rest of it
	var f := PixelFont.body()
	var l := Label.new()
	l.text = String(_cfg["hint"]["text"])
	l.add_theme_font_override("font", f)
	l.add_theme_color_override("font_color", Palette.TEXT_PAPER)
	l.add_theme_color_override("font_outline_color", Palette.NEAR_BLACK)
	l.add_theme_constant_override("outline_size", 1)  # the font brings its own drawn outline
	l.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vp.add_child(l)
	return l

# Same small-picture rule as the title stairwell; with "Styl retro" off it is drawn sharp.
func _fit() -> void:
	var win := Vector2(get_window().size)
	if win.y < 2.0:
		return
	var r := GameData.load_data("retro")["RETRO"] as Dictionary
	var on := bool(Engine.get_meta("retro_on", true))
	var h := RetroPass.small_height(win.y, r) if on else int(win.y)
	vp.size = Vector2i(int(roundf(win.x * h / win.y)), h)
	var half := tan(deg_to_rad(float(_cfg["camera"]["fov"])) * 0.5)
	camera.fov = rad_to_deg(2.0 * atan(half * maxf(1.0, 16.0 / 9.0 * win.y / win.x)))  # a squarer window still sees the whole cable
	_dither.visible = on
	var m := _dither.material as ShaderMaterial
	m.set_shader_parameter("levels", float(r["levels"]))
	m.set_shader_parameter("strength", float(r["dither"]))
	m.set_shader_parameter("res", Vector2(vp.size))
	var t: Dictionary = _cfg["hint"]
	var f := PixelFont.body()
	var one_line := int(0.95 * vp.size.x / (_hint.text.length() * PixelFont.ADVANCE))  # one line, also on a squarer window
	var k := mini(roundi(float(t["size"]) * h / f.fixed_size), one_line)  # whole steps only; size_of() keeps it at 1 or more
	_hint.add_theme_font_size_override("font_size", PixelFont.size_of(f, k))
	_hint.reset_size()
	_hint.size.x = vp.size.x
	_hint.position = Vector2(0.0, roundf(h * (1.0 - float(t["bottom"])) - _hint.size.y))
	_measure()

# ---- the mouse ----

# Where the cut starts and ends on the picture, in its pixels, with the camera at rest (not while it comes down or leans in).
func _measure() -> void:
	var was := Vector2(_intro, _away)
	_intro = 1.0
	_away = 0.0
	_place_camera()
	var y: float = cable.edge_height(0.5)
	_track = [camera.unproject_position(Vector3(cable.x_at(0.0), y, 0.02)), camera.unproject_position(Vector3(cable.x_at(1.0), y, 0.02))]
	_intro = was.x
	_away = was.y
	_place_camera()

# A point of the window (0..1 across and down) as the minigame's board coordinates: x along the cable, y = depth.
func to_board(at: Vector2) -> Vector2:
	var p := at * Vector2(vp.size)
	var ab := _track
	var along := ab[1] - ab[0]
	var t := (p - ab[0]).dot(along) / along.length_squared()
	var down := (p - ab[0]).dot(along.orthogonal().normalized() * -1.0)
	var d := 0.5 + absf(down) * signf(p.y - (ab[0].y + along.y * t)) / (float(_cfg["mouse"]["depthShare"]) * vp.size.y)
	return Vector2(lerpf(_g.X0, _g.X1, t), lerpf(_g.Y_MIN, _g.Y_MAX, d))

# Where to put the mouse when the knife is picked up: at the start of the cable, held high.
func start_point() -> Vector2:
	var up := (float(_cfg["mouse"]["startDepth"]) - 0.5) * float(_cfg["mouse"]["depthShare"])
	return _track[0] / Vector2(vp.size) + Vector2(0.0, up)

# ---- every frame ----

func sync(delta: float) -> void:
	_t += delta
	_intro = minf(1.0, _intro + delta / float(_cfg["camera"]["introSeconds"]))
	_shade.color.a = 1.0 - smoothstep(0.0, 0.6, _intro)
	var ease_k := 1.0 - exp(-float(_cfg["knife"]["settle"]) * delta) if delta > 0.0 else 1.0
	var biting: bool = _g.held and not _g.ended
	_touched = _touched or biting
	_hint.visible = not _touched and _intro >= 1.0
	_press = lerpf(_press, 1.0 if biting else 0.0, ease_k)
	_depth = lerpf(_depth, _g.depth, minf(1.0, ease_k * 2.0))
	if _g.ended:
		_away = minf(1.0, _away + delta * 2.2)
		outcome = "ruined" if _g.verdict["grade"] != "bright" else ("stuck" if float(_g.verdict["yieldMult"]) < 0.6 else "clean")
	_place_camera()
	var t := clampf((_g.knife_x - _g.X0) / (_g.X1 - _g.X0), 0.0, 1.0)
	cable.sync(_g.depth, biting)
	_move_knife(t, biting)
	_lamp.light_energy = float(_cfg["lamp"]["energy"]) * (1.0 - float(_cfg["lamp"]["flicker"]) * maxf(0.0, sin(_t * 7.0) * sin(_t * 23.0 + 1.0)))

func _move_knife(t: float, biting: bool) -> void:
	var k: Dictionary = _cfg["knife"]
	var zone: String = _g.zone_at(_depth, t)
	# A blade that does not bite cannot hang in the air while it is pressed down: it rides on the sheath
	var shown := lerpf(_depth, maxf(_depth, cable.surface_depth(t) + 0.012), _press)
	var at: Vector3 = cable.near_side(t, shown)
	at.y = cable.edge_height(shown)
	# Not pressed, the knife is held nearer to the eye on the same line of sight, so it already points at its depth
	at += (camera.position - at).normalized() * float(k["idlePull"]) * (1.0 - _press)
	if biting and zone == "deep":  # copper grabs the blade
		at += Vector3(sin(_t * 71.0), sin(_t * 97.0) * 0.6, 0.0) * float(k["judder"])
	at += Vector3(0.16, 0.1, 0.2) * smoothstep(0.0, 1.0, _away)
	var kn: Node3D = bench.knife
	kn.transform = Transform3D(Basis.from_euler(Vector3(deg_to_rad(-float(k["pitch"])), deg_to_rad(float(k["yaw"])), deg_to_rad(float(k["roll"])))), at)
	bench.glint.albedo_color = Palette.LEAD_GREY.lerp(Palette.TEXT_PAPER, 1.0 if zone == "good" and not _g.ended else 0.0) if zone != "deep" else Palette.RUST
	# The paring grows while the blade stays in the sheath; when it slips out or digs in, the piece breaks off
	if biting and zone != _curl_zone:
		_curl_zone = zone
		_curl_from = t
	var long: float = (t - _curl_from) * (float(_cfg["cable"]["x1"]) - float(_cfg["cable"]["x0"]))
	if _curl_zone == "shallow" or _curl_zone == "":
		long = 0.0
	elif _curl_zone == "deep":
		long = minf(long, 0.03)
	long = minf(long, float(_cfg["curl"]["maxLength"]))
	var axis: Vector3 = cable.axis(t)
	var h := clampf(cable.edge_height(shown) - axis.y, cable.core_r * 0.5, cable.radius * 0.95)
	var base := Vector3(axis.x + 0.001, cable.edge_height(shown) + 0.002, axis.z)
	if _g.ended:  # it has come off: rolls down behind the cable
		var f := smoothstep(0.0, 1.0, _away)
		base = base.lerp(Vector3(cable.x_at(0.8), 0.012, -0.075), f)
	bench.set_curl(long, 1.6 * sqrt(cable.radius * cable.radius - h * h), base, _curl_zone == "deep", -0.1)
