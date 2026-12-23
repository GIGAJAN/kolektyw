# The picture of working scrap (#1033): the anvil from your own eyes in its own small world, with your hands, in the game's PS1
# pixels (as dismantle_view.gd). It only shows what scrap_minigame.gd decides. The flame and sparks are the brightest things.
# Words are plain pixel lines, no panel. Numbers: data/scrap_station.json.
extends Control

const GameData := preload("res://scripts/game_data.gd")
const RetroPass := preload("res://scripts/retro_pass.gd")
const RETRO := preload("res://shaders/retro.gdshader")
const PixelFont := preload("res://scripts/pixel_font.gd")
const Proc := preload("res://scripts/cellar_processing.gd")
const Model := preload("res://scripts/scrap_model.gd")
const ModelCat := preload("res://scripts/scrap_model_converter.gd")
const M := preload("res://scripts/dismantle_model.gd")
const HandMesh := preload("res://scripts/cuff_hand_mesh.gd")
const Hands := preload("res://scripts/cuff_hands_view.gd")

const SPARKS := 24

var vp: SubViewport
var camera: Camera3D

var _g: Node
var _cfg: Dictionary
var _set: Node3D
var _dither: ColorRect
var _shade: ColorRect
var _lamp: SpotLight3D
var _lines := {}
var _heaps: Array = []  # offered things, one per option
var _shown := ""  # what _heaps / _piece were built for
var _piece: Node3D  # on the anvil
var _opened: Node3D  # the converter once the hammer has had it, null for scrap
var _right: MeshInstance3D
var _left: MeshInstance3D
var _torch: Node3D
var _hammer: Node3D
var _flame: Node3D
var _glow: OmniLight3D
var _sparks: Array = []  # {node, v, life}
var _intro := 0.0
var _t := 0.0

func setup(game: Node) -> void:
	_g = game
	_cfg = game.cfg
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	vp = SubViewport.new()
	vp.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.positional_shadow_atlas_size = 2048
	vp.size = Vector2i(768, 432)
	add_child(vp)
	_set = Node3D.new()
	vp.add_child(_set)
	_room()
	_add_camera()
	_torch = Model.torch(_set)
	_hammer = Model.hammer(_set)
	_flame = Model.flame(_set)
	_glow = OmniLight3D.new()
	_glow.light_color = Palette.FIRE
	_glow.omni_range = 0.9
	_set.add_child(_glow)
	_right = _hand("R", GameData.load_data("cuff_hands")["PICK"]["rightHand"])
	_right.basis = Hands.turned(_v(_cfg["hand"]["fingers"]), _v(_cfg["hand"]["back"])).scaled(Vector3.ONE * float(_cfg["hand"]["scale"]))
	_left = _hand("L", GameData.load_data("cuff_hands")["RUB"]["leftHand"])
	_left.basis = Hands.turned(_v(_cfg["leftHand"]["fingers"]), _v(_cfg["leftHand"]["back"]))
	_left.position = _v(_cfg["leftHand"]["at"])
	for i in SPARKS:
		var s := Model.spark(_set)
		s.visible = false
		_sparks.append({"node": s, "v": Vector3.ZERO, "life": 0.0})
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

# The corner by the left wall: concrete floor, brick wall, the two bottles, the anvil on its stump.
func _room() -> void:
	var floor_y := float(_cfg["floorY"])
	var floor_mesh := PlaneMesh.new()
	floor_mesh.size = Vector2(3.0, 2.6)
	var floor_node := MeshInstance3D.new()
	floor_node.mesh = floor_mesh
	floor_node.material_override = _floor_skin()
	floor_node.position.y = floor_y
	_set.add_child(floor_node)
	M.box(_set, Vector3(3.0, 1.6, 0.1), Vector3(0, floor_y + 0.8, -0.95), M.mat(Palette.BRICK_SOOT, Palette.SOOT, 0.8))
	for row in 14:  # mortar courses, so the wall reads as brick
		M.box(_set, Vector3(3.0, 0.008, 0.004), Vector3(0, floor_y + 0.07 + row * 0.085, -0.898), M.mat(Palette.CONCRETE_DARK, Palette.BRICK_SOOT, 0.7))
		for i in 14:
			M.box(_set, Vector3(0.008, 0.085, 0.004), Vector3(-1.4 + i * 0.21 + (0.105 if row % 2 == 1 else 0.0), floor_y + 0.11 + row * 0.085, -0.897), M.mat(Palette.CONCRETE_DARK, Palette.BRICK_SOOT, 0.7))
	Model.anvil(_set)
	Model.bottles(_set).position = Vector3(-0.92, floor_y, -0.72)

# One picture over the whole floor (no repeat): blotches of soot and damp on grey concrete, grit and one crack.
static func _floor_skin() -> StandardMaterial3D:
	var noise := FastNoiseLite.new()
	noise.seed = 1033
	noise.frequency = 0.025
	noise.fractal_octaves = 4
	var rng := RandomNumberGenerator.new()
	rng.seed = 1033
	var img := Image.create(192, 168, false, Image.FORMAT_RGB8)
	for y in 168:
		for x in 192:
			var k := clampf(0.45 + noise.get_noise_2d(x, y) * 1.2 + rng.randf_range(-0.12, 0.12), 0.0, 1.0)
			img.set_pixel(x, y, Palette.CONCRETE_DARK.lerp(Palette.SOOT, k))
	var at := Vector2(20, 130)
	for i in 110:  # the crack
		at += Vector2(1.0, rng.randf_range(-1.6, 0.9))
		img.set_pixel(clampi(int(at.x), 0, 191), clampi(int(at.y), 0, 167), Palette.SOOT)
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.roughness = 0.95
	m.metallic_specular = 0.0
	return m

static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

func _hand(side: String, pose: Dictionary) -> MeshInstance3D:
	var p := pose.duplicate()
	if p.has("thumbDeg"):
		var thumb: Array = []
		for d: Array in p["thumbDeg"]:
			thumb.append(_v(d))
		p["thumb"] = thumb
	var mi := MeshInstance3D.new()
	mi.mesh = HandMesh.mesh(side, p)
	mi.material_override = HandMesh.skin()
	_set.add_child(mi)
	return mi

func _add_camera() -> void:
	var c: Dictionary = _cfg["camera"]
	camera = Camera3D.new()
	camera.fov = float(c["fov"])
	camera.near = 0.02
	camera.far = 6.0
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
	_lamp.shadow_bias = 0.02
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

func _ready() -> void:
	get_window().size_changed.connect(_fit)
	_fit()

# The same small-picture rule as the other benches.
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
	sync(0.0)

# Where heap i lies.
func option_pos(i: int) -> Vector3:
	var s: Array = _cfg["slots"][i % (_cfg["slots"] as Array).size()]
	if i < _g.options.size() and Proc.is_converter(String(_g.options[i]["item"])):
		s = _cfg["converter"]["slot"]  # its own place in front, apart from the scrap
	return Vector3(s[0], float(_cfg["floorY"]), s[1])

# The heap under a point of the window (0..1 across and down), or -1.
func option_at(at: Vector2) -> int:
	if _g.phase != "pick" or not camera.is_inside_tree():
		return -1
	var p := at * Vector2(vp.size)
	var best := -1
	var near := float(vp.size.y) * 0.11
	for i in _g.options.size():
		var d := camera.unproject_position(option_pos(i) + Vector3(0, 0.08, 0)).distance_to(p)
		if d < near:
			near = d
			best = i
	return best

func _rebuild() -> void:
	var on_anvil := "" if _g.phase == "pick" else str(_g.batch)
	var key := str(_g.options) if _g.phase == "pick" else on_anvil
	if key == _shown:
		return
	_shown = key
	for h: Node3D in _heaps:
		h.free()
	_heaps.clear()
	if _piece != null:
		_piece.free()
		_piece = null
	if _opened != null:
		_opened.free()
		_opened = null
	if _g.phase == "pick":
		for i in _g.options.size():
			var item := String(_g.options[i]["item"])
			var h := ModelCat.heap(_set, int(_g.options[i]["count"])) if Proc.is_converter(item) else Model.scrap(_set, item)
			h.position = option_pos(i)
			h.rotation.y = 0.35 - 0.23 * (i % 4)
			_heaps.append(h)
	elif not _g.batch.is_empty() and Proc.is_converter(String(_g.batch[0]["item"])):
		_piece = ModelCat.whole(_set)
		_opened = ModelCat.opened(_set)
	elif not _g.batch.is_empty():
		_piece = Model.scrap(_set, String(_g.batch[0]["item"]))
		_piece.scale = Vector3.ONE * 0.9

func sync(delta: float) -> void:
	_t += delta
	_intro = minf(1.0, _intro + delta / float(_cfg["camera"]["introSeconds"]))
	_shade.color.a = 1.0 - smoothstep(0.0, 0.6, _intro)
	_place_camera(_intro)
	_rebuild()
	_move()
	_fly(delta)
	_lamp.light_energy = float(_cfg["lamp"]["energy"]) * (1.0 - float(_cfg["lamp"]["flicker"]) * maxf(0.0, sin(_t * 7.0) * sin(_t * 23.0 + 1.0)))
	_words()

# The torch runs along the piece, then the hammer beats it; the piece sinks into what is left of it.
func _move() -> void:
	var working: bool = _g.phase == "work"
	var k: float = clampf(_g.t / _g.total, 0.0, 1.0) if working else 0.0
	var cutting := working and k < float(_g.cfg["hammerFrom"])
	var hammering := working and not cutting
	var lean := _v(_cfg["hand"]["lean"]).normalized()
	var lift := 0.05 if _opened != null else 0.0  # the can stands higher on the face than flat scrap
	var cut := Vector3(lerpf(-0.14, 0.12, k / float(_g.cfg["hammerFrom"])), 0.05 + lift, 0.03 + sin(_t * 6.0) * 0.008)
	var beat := absf(sin(_g.t * PI / float(_g.cfg["hammerEvery"]))) if hammering else 0.0
	_torch.visible = cutting
	_flame.visible = cutting
	_hammer.visible = hammering
	_right.visible = working
	_left.visible = working
	if cutting:
		var nozzle := cut + lean * 0.075
		_torch.position = nozzle
		_torch.basis = Basis(Quaternion(Vector3.UP, lean))
		_flame.position = nozzle
		_flame.basis = Basis(Quaternion(Vector3.DOWN, -lean)).scaled(Vector3.ONE * (1.0 + 0.12 * sin(_t * 41.0)))
		_right.position = nozzle + lean * 0.24 - _right.basis * _v(_cfg["hand"]["grip"])
	elif hammering:
		var face := Vector3(0.02, 0.06 + lift + beat * 0.09, 0.05)
		_hammer.position = face
		_hammer.rotation.z = beat * 0.35
		_right.position = face + _hammer.basis * Vector3(0.27, 0.055, 0) - _right.basis * _v(_cfg["hand"]["grip"])
	_glow.position = cut + Vector3(0, 0.05, 0.04)
	_glow.light_energy = (1.1 + 0.3 * sin(_t * 37.0)) if cutting else 0.0
	if _opened != null:  # whole under the torch, open with the core out from the first blow on (and while the result shows)
		var open: bool = _g.phase == "done" or (working and not cutting)
		_piece.visible = not open
		_opened.visible = open
	elif _piece != null:
		_piece.visible = _g.phase != "done"
		_piece.scale = Vector3(0.9, lerpf(0.9, 0.4, clampf((k - float(_g.cfg["hammerFrom"])) / (1.0 - float(_g.cfg["hammerFrom"])), 0.0, 1.0)), 0.9)

func _fly(delta: float) -> void:
	var working: bool = _g.phase == "work"
	var cutting: bool = working and _g.t / _g.total < float(_g.cfg["hammerFrom"])
	var hit: bool = working and not cutting and absf(sin(_g.t * PI / float(_g.cfg["hammerEvery"]))) < 0.25
	for s: Dictionary in _sparks:
		var n: MeshInstance3D = s["node"]
		if float(s["life"]) > 0.0:
			s["life"] = float(s["life"]) - delta
			s["v"] = (s["v"] as Vector3) + Vector3.DOWN * 3.0 * delta
			n.position += (s["v"] as Vector3) * delta
			if float(s["life"]) <= 0.0 or not working:
				s["life"] = 0.0
				n.visible = false
		elif (cutting or hit) and randf() < delta * (14.0 if cutting else 30.0):
			var x := _flame.position.x - 0.05 if cutting else 0.0
			n.position = Vector3(x, 0.06, 0.02)
			s["v"] = Vector3(randf_range(-0.6, 0.6), randf_range(0.2, 1.1), randf_range(-0.2, 0.7))
			s["life"] = randf_range(0.25, 0.6)
			n.visible = true

func _words() -> void:
	var title := ""
	var msg := ""
	var hint := ""
	var result := ""
	var items: Dictionary = GameData.load_data("items")["ITEMS"]
	match String(_g.phase):
		"pick":
			title = "Co tniemy na kowadle?"
			hint = "Przytrzymaj lewy przycisk na złomie. Esc: odejdź."
			var i: int = _g.choice if _g.choice >= 0 else option_at(_g.pointer)
			var cans: Array = _g.options.filter(func(o): return Proc.is_converter(String(o["item"])))
			if i >= 0 and Proc.is_converter(String(_g.options[i]["item"])):
				msg = "Katalizatory: %d (rozbijasz po jednym)" % int(_g.options[i]["count"])
				if _g.choice >= 0:
					msg += "  %d%%" % int(clampf(_g.held / float(_g.cfg["holdSeconds"]), 0.0, 1.0) * 100.0)
			elif i >= 0:
				var kg := Proc.scrap_kg(_g.batch_of(i))
				var label := "Wszystko naraz" if String(_g.options[i]["item"]) == "" else String(items[_g.options[i]["item"]]["name"])
				msg = "%s ×%d (%s kg)" % [label, int(_g.options[i]["count"]), Proc.kg_text(kg, 0.1)]
				if _g.choice >= 0:
					msg += "  %d%%" % int(clampf(_g.held / float(_g.cfg["holdSeconds"]), 0.0, 1.0) * 100.0)
			elif not cans.is_empty():
				msg = "Katalizatory: %d (rozbijasz po jednym)" % int(cans[0]["count"])
		"work":
			title = ("Otwierasz katalizator… %d%%" if _opened != null else "Cięcie i przetop złomu… %d%%") % int(clampf(_g.t / _g.total, 0.0, 1.0) * 100.0)
			hint = "Esc: przerwij (nic się nie zużyje)."
		"done":
			if not _g.result.is_empty():
				var head := "Rozbity katalizator" if _opened != null else "Przerobiono %s kg złomu" % Proc.kg_text(float(_g.result["kg"]), 0.1)
				result = "%s\n\n%s" % [head, Proc.metals_text(_g.result["metals"]).replace(", ", "\n")]
				result += "\n\n+%d Heat" % int(roundf(float(_g.result["heat"])))
	var h := float(vp.size.y)
	var f := PixelFont.body()
	var size := maxi(1, mini(roundi(float(_cfg["text"]["size"]) * h / f.fixed_size), int(0.96 * vp.size.x / (56.0 * PixelFont.ADVANCE))))
	var texts := {"title": title, "msg": msg, "hint": hint, "result": result}
	for n: String in texts:
		var l: Label = _lines[n]
		l.text = texts[n]
		l.add_theme_font_size_override("font_size", PixelFont.size_of(f, size))
		l.reset_size()
		l.size.x = vp.size.x
	var edge := roundf(h * float(_cfg["text"]["bottom"]))
	_lines["title"].position = Vector2(0, edge)
	_lines["hint"].position = Vector2(0, h - edge - _lines["hint"].size.y)
	_lines["msg"].position = Vector2(0, h - edge * 2.0 - _lines["hint"].size.y - _lines["msg"].size.y)
	_lines["result"].position = Vector2(0, roundf((h - _lines["result"].size.y) * (0.08 if _opened != null else 0.3) + (edge * 3.0 if _opened != null else 0.0)))  # above the open can
