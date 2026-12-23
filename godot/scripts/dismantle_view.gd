# The picture of the dismantling minigame (#1032): the bench top from your own eyes, in its own small world, with your hands,
# drawn with the game's PS1 pixels (as strip_bench_view.gd). It only shows what dismantle_minigame.gd decides and turns the
# mouse into its board coordinates (a ray onto the bench). Words are plain pixel lines, no panel. Numbers: data/electronics_bench.json.
extends Control

const GameData := preload("res://scripts/game_data.gd")
const RetroPass := preload("res://scripts/retro_pass.gd")
const RETRO := preload("res://shaders/retro.gdshader")
const PixelFont := preload("res://scripts/pixel_font.gd")
const Proc := preload("res://scripts/cellar_processing.gd")
const Model := preload("res://scripts/dismantle_model.gd")
const HandMesh := preload("res://scripts/cuff_hand_mesh.gd")
const Hands := preload("res://scripts/cuff_hands_view.gd")

const MM := 0.001      # one board unit of the rules on the bench
const WORK_Y := 0.024  # the height the mouse works at (the top of the board)

var vp: SubViewport
var camera: Camera3D

var _g: Node
var _cfg: Dictionary
var _dither: ColorRect
var _lamp: SpotLight3D
var _shade: ColorRect
var _lines := {}       # "title" | "msg" | "hint" | "result" -> Label
var _items: Node3D     # everything that depends on the phase's item
var _built := ""
var _chassis: Node3D
var _screws: Array = []  # {in, out} nodes per screw
var _chips: Array = []   # {on, off, dead} nodes per chip
var _parts: Array = []
var _tins: Node3D
var _needle: Node3D
var _station: Node3D
var _offers: Array = []
var _right: MeshInstance3D
var _left: MeshInstance3D
var _driver: Node3D
var _iron: Node3D
var _glow: OmniLight3D
var _smoke: Array = []
var _intro := 0.0
var _t := 0.0

func setup(game: Node, intro := true) -> void:
	_g = game
	_cfg = GameData.load_data("electronics_bench")
	_intro = 0.0 if intro else 1.0
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	vp = SubViewport.new()
	vp.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.positional_shadow_atlas_size = 2048
	vp.size = Vector2i(768, 432)
	add_child(vp)
	var set_root := Node3D.new()
	vp.add_child(set_root)
	Model.bench_top(set_root)
	_add_camera()
	_glow = OmniLight3D.new()
	_glow.light_color = Palette.FIRE
	_glow.omni_range = 0.16
	_glow.light_energy = 0.0
	set_root.add_child(_glow)
	_driver = Model.tool_of(set_root, "driver")
	_iron = Model.tool_of(set_root, "iron")
	var lean := _v(_cfg["hand"]["lean"]).normalized()
	for t: Node3D in [_driver, _iron]:
		t.basis = Basis(Quaternion(Vector3.UP, lean))
	_right = _hand(set_root, "R", GameData.load_data("cuff_hands")["PICK"]["rightHand"])
	_right.basis = Hands.turned(_v(_cfg["hand"]["fingers"]), _v(_cfg["hand"]["back"])).scaled(Vector3.ONE * float(_cfg["hand"]["scale"]))
	_left = _hand(set_root, "L", GameData.load_data("cuff_hands")["RUB"]["leftHand"])
	_left.basis = Hands.turned(_v(_cfg["leftHand"]["fingers"]), _v(_cfg["leftHand"]["back"]))
	_left.position = _v(_cfg["leftHand"]["at"])
	for i in 6:
		var puff := Model.box(set_root, Vector3.ONE * 0.008, Vector3.ZERO, Model.mat(Palette.CONCRETE_LIGHT, Palette.CONCRETE, 0.6))
		puff.visible = false
		_smoke.append(puff)
	_shade = ColorRect.new()
	_shade.color = Palette.NEAR_BLACK
	_shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	vp.add_child(_shade)
	for n: String in ["title", "msg", "hint", "result"]:
		_lines[n] = _label()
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

static func on_bench(at: Vector2, y := 0.0) -> Vector3:
	return Vector3((at.x - 320.0) * MM, y, (at.y - 190.0) * MM)

func _hand(parent: Node3D, side: String, pose: Dictionary) -> MeshInstance3D:
	var p := pose.duplicate()
	if p.has("thumbDeg"):
		var thumb: Array = []
		for t: Array in p["thumbDeg"]:
			thumb.append(_v(t))
		p["thumb"] = thumb
	var mi := MeshInstance3D.new()
	mi.mesh = HandMesh.mesh(side, p)
	mi.material_override = HandMesh.skin()
	parent.add_child(mi)
	return mi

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
	_place_camera(1.0)
	var l: Dictionary = _cfg["lamp"]
	_lamp = SpotLight3D.new()
	_lamp.light_color = Palette.FLASHLIGHT
	_lamp.spot_range = float(l["range"])
	_lamp.spot_angle = float(l["angle"])
	_lamp.spot_attenuation = float(l["attenuation"])
	_lamp.spot_angle_attenuation = 0.7
	_lamp.light_specular = 0.2
	_lamp.shadow_enabled = true
	_lamp.shadow_bias = 0.01
	_lamp.shadow_normal_bias = 0.4
	_lamp.look_at_from_position(_v(l["pos"]), _v(l["target"]))
	vp.add_child(_lamp)

func _place_camera(k: float) -> void:
	var c: Dictionary = _cfg["camera"]
	camera.look_at_from_position(_v(c["introFrom"]).lerp(_v(c["pos"]), smoothstep(0.0, 1.0, k)), _v(c["target"]))

func _label() -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", PixelFont.body())
	l.add_theme_color_override("font_color", Palette.TEXT_PAPER)
	l.add_theme_color_override("font_outline_color", Palette.NEAR_BLACK)
	l.add_theme_constant_override("outline_size", 1)
	l.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vp.add_child(l)
	return l

# The same small-picture rule as the strip bench.
func _fit() -> void:
	var win := Vector2(get_window().size)
	if win.y < 2.0:
		return
	var r := GameData.load_data("retro")["RETRO"] as Dictionary
	var on := bool(Engine.get_meta("retro_on", true))
	var h := RetroPass.small_height(win.y, r) if on else int(win.y)
	vp.size = Vector2i(int(roundf(win.x * h / win.y)), h)
	var half := tan(deg_to_rad(float(_cfg["camera"]["fov"])) * 0.5)
	camera.fov = rad_to_deg(2.0 * atan(half * maxf(1.0, 16.0 / 9.0 * win.y / win.x)))  # a squarer window still sees the whole bench
	_dither.visible = on
	var m := _dither.material as ShaderMaterial
	m.set_shader_parameter("levels", float(r["levels"]))
	m.set_shader_parameter("strength", float(r["dither"]))
	m.set_shader_parameter("res", Vector2(vp.size))
	sync(0.0)

# A point of the window (0..1 across and down) on the bench, in the rules' board coordinates (camera at rest).
func to_board(at: Vector2) -> Vector2:
	_place_camera(1.0)
	var p := at * Vector2(vp.size)
	var from := camera.project_ray_origin(p)
	var dir := camera.project_ray_normal(p)
	_place_camera(_intro)
	var hit := from + dir * ((WORK_Y - from.y) / dir.y)
	return Vector2(hit.x / MM + 320.0, hit.z / MM + 190.0)

# ---- what lies on the bench ----

func _rebuild() -> void:
	var key: String = "pick" if _g.phase == "pick" else String(_g.item)
	if key == _built:
		return
	_built = key
	if _items != null:
		_items.free()
	_items = Model.node(vp.get_child(0))
	_screws.clear()
	_chips.clear()
	_parts.clear()
	_offers.clear()
	_chassis = null
	_tins = null
	_station = null
	_needle = null
	if key == "pick":
		for i in _g.options.size():
			var o := Model.offered(_items, String(_g.options[i]["item"]))
			o.position = on_bench(_g.option_pos(i))
			_offers.append(o)
		return
	var board: Rect2 = _g.BOARD
	_chassis = Model.chassis(_items, key, board.size.x * MM, board.size.y * MM)
	_chassis.position = on_bench(board.get_center())
	for c: Dictionary in _g.chips:
		var r: Rect2 = c["rect"]
		var at := on_bench(r.get_center(), 0.016)
		var set_of := {"on": Model.chip(_items, r.size.x * MM, r.size.y * MM), "off": Model.pads(_items, r.size.x * MM, r.size.y * MM),
			"burnt": Model.chip(_items, r.size.x * MM, r.size.y * MM, true)}
		for n: Node3D in set_of.values():
			n.position = at
		_chips.append(set_of)
		# the copper tracks that run from it
		var mid := on_bench(board.get_center(), 0.0162)
		var track := Model.mat(Palette.COPPER_DARK, Palette.CIRCUIT_GREEN, 0.7)
		Model.box(_items, Vector3(absf(mid.x - at.x), 0.001, 0.003), Vector3((mid.x + at.x) * 0.5, 0.0165, at.z), track)
		Model.box(_items, Vector3(0.003, 0.001, absf(mid.z - at.z)), Vector3(mid.x, 0.0165, (mid.z + at.z) * 0.5), track)
	for s: Dictionary in _g.screws:
		var at := on_bench(s["pos"], 0.016)
		var set_of := {"in": Model.screw(_items), "out": Model.hole(_items, false), "stripped": Model.hole(_items, true)}
		for n: Node3D in set_of.values():
			n.position = at
		set_of["in"].rotation.y = float(s["order"]) * 1.9
		var chalk := _chalk(str(int(s["order"]) + 1), at + Vector3(0, 0.02, -0.024), 0.0018)
		set_of["chalk"] = chalk
		_screws.append(set_of)
	for p: Dictionary in _g.parts:
		var n := Model.part(_items, String(p["type"]))
		n.rotation.y = float(_parts.size()) * 2.3
		n.scale = Vector3.ONE * 1.25
		_parts.append(n)
	_tins = Model.node(_items)
	var names := {"gold": "ZŁOTO\npiny", "palladium": "PALLAD\nkondens.", "silver": "SREBRO\nstyki", "aluminium": "ALUM.\nradiatory", "trash": "ŚMIECI\nplastik"}
	for b in _g.BINS.size():
		var r: Rect2 = _g.bin_rect(b)
		var t := Model.tin(_tins, r.size.x * MM, r.size.y * MM)
		t.position = on_bench(r.get_center())
		Model.part(t, _g.BINS[b]).position = Vector3(0, 0.006, -0.022)
		_chalk(names[_g.BINS[b]], Vector3(0, 0.02, 0.064), 0.0012, t)
	var st := Model.station(_items, _g.zone)
	_station = st["node"]
	_needle = st["needle"]
	_station.position = on_bench(Vector2(555, 150))

# Words painted or chalked on a thing, in the game's own letters.
func _chalk(text: String, at: Vector3, px: float, parent: Node3D = null) -> Label3D:
	var l := Label3D.new()
	l.font = PixelFont.body()
	l.font_size = PixelFont.body().fixed_size
	l.pixel_size = px * 0.8
	l.text = text
	l.position = at
	l.rotation.x = -PI * 0.36
	l.modulate = Palette.TEXT_PAPER
	l.outline_modulate = Palette.NEAR_BLACK
	l.outline_size = 2
	l.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	(parent if parent != null else _items).add_child(l)
	return l

# ---- every frame ----

func sync(delta: float) -> void:
	_t += delta
	_intro = minf(1.0, _intro + delta / float(_cfg["camera"]["introSeconds"]))
	_shade.color.a = 1.0 - smoothstep(0.0, 0.6, _intro)
	_place_camera(_intro)
	_rebuild()
	var phase: String = _g.phase
	var board_work: bool = phase == "screws" or phase == "chips"
	if phase != "pick":
		_chassis.visible = board_work
		for c in _items.get_children():
			if c is MeshInstance3D:
				c.visible = board_work  # the tracks leave with the board
		for i in _screws.size():
			var s: String = _g.screws[i]["state"]
			for k: String in ["in", "out", "stripped"]:
				_screws[i][k].visible = board_work and s == k
			_screws[i]["chalk"].visible = phase == "screws" and s == "in"
		for i in _chips.size():
			for k: String in ["on", "off", "burnt"]:
				_chips[i][k].visible = board_work and _g.chips[i]["state"] == k
		for i in _parts.size():
			var p: Dictionary = _g.parts[i]
			var n: Node3D = _parts[i]
			n.visible = p["state"] == "tray" or p["state"] == "sorted"
			if p["state"] == "sorted":
				var r: Rect2 = _g.bin_rect(int(p["bin"]))
				n.position = on_bench(r.get_center() + Vector2(float(i % 4) * 16.0 - 24.0, float(i % 3) * 10.0 - 6.0), 0.006)
			elif i == _g.drag:
				n.position = on_bench(_g.pointer, 0.05)
			elif p["state"] == "tray":  # under the board until it is all off, then on the bare bench
				n.position = on_bench(p["pos"], 0.0 if phase != "chips" else WORK_Y)
		_tins.visible = phase == "sort" or phase == "done"
		_station.visible = board_work
		_needle.rotation.y = -lerpf(-1.25, 1.25, clampf(_g.heat, 0.0, 1.0))
	_move_hands(phase)
	_heat_show()
	_lamp.light_energy = float(_cfg["lamp"]["energy"]) * (1.0 - float(_cfg["lamp"]["flicker"]) * maxf(0.0, sin(_t * 7.0) * sin(_t * 23.0 + 1.0)))
	_words(phase)

func _move_hands(phase: String) -> void:
	var tip := on_bench(_g.pointer.clamp(Vector2.ZERO, _g.SIZE), WORK_Y + 0.012)
	var lean := _v(_cfg["hand"]["lean"]).normalized()
	if _g.heating >= 0:
		tip.y = WORK_Y
	_driver.visible = phase == "screws"
	_iron.visible = phase == "chips"
	var grip := tip + lean * (float(_cfg["hand"]["hold"]) if phase == "screws" or phase == "chips" else 0.02)
	_driver.position = tip
	_iron.position = tip
	_right.position = grip - _right.basis * _v(_cfg["hand"]["grip"])
	_right.visible = phase != "done"
	_left.visible = phase == "screws" or phase == "chips"

# The chip being soldered glows from under and smokes more the hotter it gets.
func _heat_show() -> void:
	var hot: bool = _g.heating >= 0
	_glow.light_energy = _g.heat * 1.4 if hot else 0.0
	for i in _smoke.size():
		var puff: MeshInstance3D = _smoke[i]
		puff.visible = hot and _g.heat * _smoke.size() > i * 0.7
		if hot:
			var r: Rect2 = _g.chips[_g.heating]["rect"]
			var rise := fmod(_t * 0.7 + i / 6.0, 1.0)
			_glow.position = on_bench(r.get_center(), 0.04)
			puff.position = on_bench(r.get_center(), 0.03 + rise * 0.12) + Vector3(sin(i * 2.4 + _t * 3.0) * 0.015 * rise, 0, 0)
			puff.scale = Vector3.ONE * (0.4 + rise)

func _words(phase: String) -> void:
	var title := ""
	var hint := "Esc: odłóż (nic się nie zużyje)."
	var result := ""
	var msg: String = _g.message
	match phase:
		"pick":
			title = "Co rozbieramy?"
			hint = "Lewy przycisk: weź na warsztat. Esc: odejdź."
			var i: int = _g.option_at(_g.pointer)
			if i >= 0:
				var o: Dictionary = _g.options[i]
				msg = "%s ×%d" % [GameData.load_data("items")["ITEMS"][o["item"]]["name"], int(o["count"])]
		"screws":
			title = "1/3 Śruby: klikaj po kolei 1, 2, 3..."
		"chips":
			title = "2/3 Przytrzymaj na układzie, puść, gdy wskazówka jest w zielonym."
		"sort":
			title = "3/3 Przeciągnij części do puszek."
		"done":
			hint = ""
			var q: float = _g.verdict["quality"]
			result = "%s\n\nJakość %d%%   Czas %d s\n\n" % ["Czysta robota!" if q > 0.8 else ("Całkiem nieźle." if q > 0.5 else "Popsute..."), int(roundf(q * 100.0)), int(roundf(_g.verdict["seconds"]))]
			result += Proc.yields_text(_g.verdict["yields"]).replace(", ", "\n")
	var h := float(vp.size.y)
	var f := PixelFont.body()
	var k := maxi(1, mini(roundi(float(_cfg["text"]["size"]) * h / f.fixed_size), int(0.96 * vp.size.x / (66.0 * PixelFont.ADVANCE))))
	var texts := {"title": title, "msg": msg, "hint": hint, "result": result}
	for n: String in texts:
		var l: Label = _lines[n]
		l.text = texts[n]
		l.add_theme_font_size_override("font_size", PixelFont.size_of(f, k))
		l.reset_size()
		l.size.x = vp.size.x
	var edge := roundf(h * float(_cfg["text"]["bottom"]))
	_lines["title"].position = Vector2(0, edge)
	_lines["hint"].position = Vector2(0, h - edge - _lines["hint"].size.y)
	_lines["msg"].position = Vector2(0, h - edge * 2.0 - _lines["hint"].size.y - _lines["msg"].size.y)
	_lines["result"].position = Vector2(0, roundf((h - _lines["result"].size.y) * 0.5))
