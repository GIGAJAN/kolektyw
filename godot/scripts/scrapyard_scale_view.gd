# The scrapyard screen as a place (#685, #655): the buyer's weighing spot seen over his counter. Same way of showing it as the
# title stairwell: a small SubViewport with its own world, PS1 pixels, the mouse is a hand torch, no physics.
# It only shows things and says what was picked; the selling itself is scrapyard_panel.gd. Numbers: data/scrapyard_scale.json.
# Things: a metal ("steel"), a line of the notebook ("row:steel"), the cart's bar ("all") and the slip on the wall ("elevator").
extends Control

const GameData := preload("res://scripts/game_data.gd")
const RetroPass := preload("res://scripts/retro_pass.gd")
const RETRO := preload("res://shaders/retro.gdshader")
const PixelFont := preload("res://scripts/pixel_font.gd")
const ScaleSet := preload("res://scripts/scrapyard_scale_set.gd")
const Art := preload("res://scripts/scrapyard_scale_art.gd")
const BEAM := preload("res://materials/title/beam_spot.png")

signal picked(id: String)       # clicked or Enter
signal focus_changed(id: String)

var focused := ""
var active := true
var camera: Camera3D
var vp: SubViewport
var heaps := {}                 # metal id -> Node3D on the cart
var on_plate: Array[Node3D] = []
var needle_target := 0.0        # radians, clockwise from the top
var needle_angle := 0.0

var _needle_speed := 0.0
var _needle_wait := 0.0
var _cfg: Dictionary
var _set: Node3D
var _lines: Array = []          # line of the page -> metal id, "" for a heading
var _view: TextureRect
var _dither: ColorRect
var _labels: Array[Label] = []  # heading, details, bottom line
var _torch: SpotLight3D
var _row_light: SpotLight3D
var _aim := Vector3.ZERO
var _goal := Vector3.ZERO
var _t := 0.0
var _tweens := {}  # name -> Tween, so a quick second sale stops the first one's movement
var _crowd := 1.0  # heaps are smaller on a full cart
var _money: Array[Node3D] = []
var _rng := RandomNumberGenerator.new()

func _ready() -> void:
	_cfg = GameData.load_data("scrapyard_scale")["SCRAPYARD_SCALE"]
	_rng.seed = 685
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	vp = SubViewport.new()
	vp.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF  # this small scene is moved per drawn frame (#701)
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.positional_shadow_atlas_size = 2048
	vp.size = Vector2i(768, 432)
	add_child(vp)
	_set = ScaleSet.new()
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
	# The edge of the beam that catches one line of the page
	_row_light = _beam(load(Art.DIR + "beam_row.png"), float(_cfg["rowLight"]["angle"]), 2.0, 0.2)
	_row_light.shadow_enabled = true  # Godot only projects a picture through a light with shadows
	_row_light.shadow_bias = 0.01
	_row_light.light_energy = 0.0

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

# ---- what the panel tells it ----

# `lines`: see scrapyard_scale_art.gd page(), each with its metal "id" ("" for a heading). `slip`: the lines on the wall slip.
func show_state(owned: Dictionary, lines: Array, day: int, slip: Array) -> void:
	_lines = lines.map(func(l: Dictionary) -> String: return l.get("id", ""))
	_set.set_page(Art.page(_picture("paper"), lines, day))
	_set.set_slip(Art.slip(_picture("slip"), slip))
	for id: String in heaps.keys():
		if not owned.has(id):
			heaps[id].queue_free()
			heaps.erase(id)
	var fresh := false
	for id: String in owned:
		if not heaps.has(id):
			heaps[id] = _set.heap(id)
			_set.cart.add_child(heaps[id])
			fresh = true
	if fresh:  # what is left after a sale stays where it lay
		_crowd = 1.0 if heaps.size() <= 4 else 0.82
		var order := Art.METALS.filter(func(id: String) -> bool: return heaps.has(id))
		for i in order.size():
			heaps[order[i]].position = ScaleSet.slot(i, order.size())
	for id: String in heaps:
		heaps[id].scale = Vector3.ONE * _heap_scale(float(owned[id])) * _crowd

static func _picture(n: String) -> Image:
	var img := (load(Art.DIR + n + ".png") as Texture2D).get_image()
	img.clear_mipmaps()
	if img.is_compressed():
		img.decompress()
	return img

func _heap_scale(kg: float) -> float:
	var h: Dictionary = _cfg["heap"]
	return lerpf(float(h["min"]), float(h["max"]), clampf(log(1.0 + kg) / log(1.0 + float(h["fullKg"])), 0.0, 1.0))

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

# How far the long hand turns for a weight: straight in proportion, one turn = turnKg.
func angle_for(kg: float) -> float:
	return kg / float(_cfg["needle"]["turnKg"]) * TAU

# The metals of a sale go from the cart onto the plate, the needle follows, the money lands on the counter.
func weigh(sold: Dictionary, pay: int) -> void:
	for t: Tween in _tweens.values():
		t.kill()
	for old in on_plate:
		old.queue_free()
	on_plate.clear()
	var kg := 0.0
	var i := 0
	var moving := sold.keys().filter(func(id: String) -> bool: return heaps.has(id))
	var tw := _move("heaps") if not moving.is_empty() else null
	var travel := float(_cfg["heap"]["travel"])
	for id: String in sold:
		kg += float(sold[id])
		if not moving.has(id):
			continue
		var h: Node3D = heaps[id]
		heaps.erase(id)
		var from := h.position  # on the cart, so a heap rises with the bed when it is tipped
		h.reparent(_set)
		var turn := i * 2.4
		var to := ScaleSet.PLATFORM + Vector3(0, 0, 0.03) + Vector3(cos(turn), 0, sin(turn) * 0.6) * (0.0 if sold.size() == 1 else 0.031 * sqrt(i + 0.6)) + Vector3.UP * 0.003 * i
		var arc := float(_cfg["heap"]["arc"])
		var wait := i * 0.03
		tw.tween_method(func(t: float) -> void:
			var k := pow(clampf((t - wait) / travel, 0.0, 1.0), 1.6)
			h.position = (_set.cart.transform * from).lerp(to, k) + Vector3.UP * sin(k * PI) * arc, 0.0, travel + wait, travel + wait)
		if sold.size() > 3:
			tw.tween_property(h, "scale", h.scale * 0.8, travel)
		on_plate.append(h)
		i += 1
	if sold.size() > 1:  # the whole cart is tipped
		var c := _move("cart").set_parallel(false)
		c.tween_property(_set.cart, "rotation:x", -deg_to_rad(float(_cfg["cart"]["tilt"])), float(_cfg["cart"]["tiltTime"]))
		c.tween_interval(0.25)
		c.tween_property(_set.cart, "rotation:x", 0.0, float(_cfg["cart"]["tiltTime"]) * 1.5)
	needle_target = angle_for(kg)
	_needle_wait = float(_cfg["needle"]["landAfter"])
	_drop_money(pay)
	focus("")
	_goal = ScaleSet.PLATFORM.lerp(ScaleSet.DIAL, 0.55)

func _move(what: String) -> Tween:
	_tweens[what] = create_tween().set_parallel()
	return _tweens[what]

func _drop_money(pay: int) -> void:
	for m in _money:
		m.queue_free()
	_money.clear()
	if pay <= 0:
		return
	var c: Dictionary = _cfg["money"]
	var notes := 0 if pay < int(c["noteFrom"]) else clampi(ceili(log(float(pay)) / log(10.0) * float(c["notesPerTenfold"])) - 2, 1, int(c["maxNotes"]))
	var tw := _move("money")
	for i in notes + clampi(pay % 50 / 8 + 1, 1, int(c["maxCoins"])):
		var note := i < notes
		var n: Node3D = _set.banknote() if note else _set.coin()
		var to := ScaleSet.MONEY_AT + (Vector3(_rng.randfn(0.0, 0.016), i * 0.0022, _rng.randfn(0.0, 0.01)) if note else Vector3(_rng.randf_range(-0.07, 0.07), 0.0, 0.05 + _rng.randf_range(-0.012, 0.012)))
		n.rotation.y = _rng.randf_range(-0.5, 0.5)
		n.position = to + Vector3(0.05, 0.25, 0.0)
		n.visible = false
		var at := 0.5 + i * 0.07
		tw.tween_callback(n.show).set_delay(at)
		tw.tween_property(n, "position", to, 0.22).set_delay(at).set_ease(Tween.EASE_IN).set_trans(Tween.TRANS_QUAD)
		_money.append(n)

# ---- pointing at things ----

static func metal_of(id: String) -> String:
	return id.trim_prefix("row:") if id.begins_with("row:") else ("" if id in ["all", "elevator"] else id)

func ids() -> Array:
	var out: Array = heaps.keys()
	if not heaps.is_empty():
		out.append("all")
	out.append("elevator")
	for id: String in _lines:
		if id != "":
			out.append("row:" + id)
	return out

func centre(id: String) -> Vector3:
	if id.begins_with("row:"):
		return _set.row_centre(_lines.find(metal_of(id)))
	if heaps.has(id):
		return heaps[id].global_position + Vector3.UP * 0.032 * heaps[id].scale.y
	return _v(_cfg["spots"][id])

func on_picture(id: String) -> Vector2:
	return camera.unproject_position(centre(id))

func pick_at(p: Vector2) -> String:
	var line: int = _set.row_under(camera.project_ray_origin(p), camera.project_ray_normal(p))
	if line >= 0:
		return "row:" + _lines[line] if line < _lines.size() and _lines[line] != "" else ""
	var best := ""
	var d := float(_cfg["pickRadius"]) * vp.size.y
	for id: String in ids():
		if id.begins_with("row:"):
			continue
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
		return heaps.keys()[0] if not heaps.is_empty() else "elevator"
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

# ---- movement ----

func step_needle(delta: float) -> void:
	# Between two sales the plate is empty for a moment: the hand starts to fall back before the new heap lands
	var target := needle_target if _needle_wait <= 0.0 else 0.0
	_needle_wait = maxf(0.0, _needle_wait - delta)
	var n: Dictionary = _cfg["needle"]
	var left := minf(delta, 0.25)
	while left > 0.0:  # small steps, or a slow frame would throw the hand off
		var dt := minf(left, 1.0 / 120.0)
		_needle_speed += ((target - needle_angle) * float(n["stiffness"]) - _needle_speed * float(n["damping"])) * dt
		needle_angle += _needle_speed * dt
		left -= dt

func _process(delta: float) -> void:
	_t += delta
	step_needle(delta)
	var n: Dictionary = _cfg["needle"]
	var shiver := sin(_t * 23.0) * 0.004
	_set.needle.rotation.z = -(needle_angle + shiver)
	_set.small_needle.rotation.z = -needle_angle * float(n["turnKg"]) / float(n["smallTurnKg"])
	_set.animate(_t, _cfg)
	var t: Dictionary = _cfg["torch"]
	_aim = _aim.lerp(_goal, 1.0 - exp(-float(t["ease"]) * delta))
	var shake := Vector3(sin(_t * 1.3) + sin(_t * 3.1) * 0.4, sin(_t * 1.7 + 1.0), 0.0) * float(_cfg["camera"]["sway"])
	_torch.look_at(_aim + shake)
	var k := 1.0 - exp(-8.0 * delta)
	_torch.light_energy = lerpf(_torch.light_energy, float(t["focusEnergy"] if focused != "" else t["energy"]), k)
	var line := _lines.find(metal_of(focused)) if metal_of(focused) != "" else -1
	if line >= 0:
		var c: Vector3 = _set.row_centre(line)
		var b: Basis = _set.page_node.basis
		_row_light.look_at_from_position(c + b.z * float(_cfg["rowLight"]["height"]), c, b.y)
	_row_light.light_energy = lerpf(_row_light.light_energy, float(_cfg["rowLight"]["energy"]) if line >= 0 else 0.0, k)
