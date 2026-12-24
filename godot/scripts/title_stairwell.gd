# The title screen as a place (#655): a night stairwell of a panel block; the menu options are things in it and the mouse
# is a hand torch. Drawn in its own small SubViewport (own world, so the loaded place and the paused game never touch it),
# with the same PS1 pixels and dither as the game. No physics: a thing is picked by the distance of its centre on the picture.
# The settings are the inside of its fuse cabinet: the camera walks up to it (world_screen.gd, title_cabinet.gd, #671);
# the comfort settings and the list of keys are two more parts of it (#672). In the same way you walk up to the notice board to
# read the credits (title_board.gd) and to the cellar key when a new game would wipe a save (title_key.gd, #673), and to the
# mailboxes to play with friends (title_mailboxes.gd, #674).
# Pictures: title_stairwell_art.gd (baked to materials/title/). The set itself: title_stairwell_set.gd. Numbers: data/menu.json.
extends Control

const GameData := preload("res://scripts/game_data.gd")
const RetroPass := preload("res://scripts/retro_pass.gd")
const RETRO := preload("res://shaders/retro.gdshader")
const PixelFont := preload("res://scripts/pixel_font.gd")
const WorldScreen := preload("res://scripts/world_screen.gd")
const StairwellSet := preload("res://scripts/title_stairwell_set.gd")
const MenuSounds := preload("res://scripts/menu_sounds.gd")

signal picked(id: String)

var focused := ""
var active := false
var camera: Camera3D
var vp: SubViewport
var screen: Node  # world_screen.gd: the walk up to the cabinet and its controls
var sounds: Node  # menu_sounds.gd; a child, so it falls silent with the stairwell

var _cfg: Dictionary
var _page := ""       # what you look at: "cabinet", "comfort", "keys", "board", "newGame", "mail"
var _before := ""     # and which one before it
var _words := {}      # the words of the settings: on, off, and the names of its buttons
var _names := {}      # id -> name shown under the picture
var _off := {}        # id -> reason, for things that can't be used now
var _says := {}       # id -> a second line under its name, while the key asks
var _credits := []
var _status := {}     # what the room of the mailboxes says now: {text, bad}
var _thing := "settings"  # the thing you walked up to: you turn back to it
var _set: Node3D
var _view: TextureRect
var _dither: ColorRect
var _cap: Label
var _why: Label
var _torch: SpotLight3D
var _aim := Vector3.ZERO     # where the beam points now
var _goal := Vector3.ZERO    # where it should point
var _t := 0.0
var _by_keys := false        # the last thing touched was the keyboard, so focus must be shown at once

func setup(cfg: Dictionary, names: Dictionary, disabled: Dictionary, credits: Array) -> void:
	_credits = credits
	_cfg = cfg
	_names = names
	_off = disabled

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF  # the set, torch and camera are moved per drawn frame (#701)
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	vp = SubViewport.new()
	vp.own_world_3d = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	vp.positional_shadow_atlas_size = 2048
	vp.size = Vector2i(768, 432)
	add_child(vp)
	_build_set()
	_add_camera()
	sounds = MenuSounds.new()
	add_child(sounds)
	sounds.setup(_cfg["sounds"])
	sounds.start_loops()
	_dither = ColorRect.new()
	_dither.set_anchors_preset(Control.PRESET_FULL_RECT)
	var m := ShaderMaterial.new()
	m.shader = RETRO
	_dither.material = m
	vp.add_child(_dither)
	_cap = _caption_label(PixelFont.heading())
	_why = _caption_label(PixelFont.body())
	_view = TextureRect.new()
	_view.texture = vp.get_texture()
	_view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_view.stretch_mode = TextureRect.STRETCH_SCALE
	_view.set_anchors_preset(Control.PRESET_FULL_RECT)
	_view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_view)
	screen = WorldScreen.new()
	add_child(screen)
	var c: Dictionary = _cfg["camera"]
	screen.setup(camera, {"pos": _v(c["pos"]), "rot": Vector3(c["pitch"], c["yaw"], 0.0), "fov": float(c["fov"]), "wide": 16.0 / 9.0}, _cfg["cabinet"], vp)
	screen.focus_changed.connect(func(id: String) -> void:
		_set.cabinet.sheet.point_to(id)
		_set.key.lean_to(id)
		_show_caption())
	screen.changed.connect(_on_value)
	screen.pressed.connect(func(id: String) -> void:
		if id == "confirmYes":
			_set.key.unlock()  # it says "unlocked" when the padlock is off
			sounds.play("door")  # the cellar door gives
			for what: String in ["question", "confirmYes", "hangBack"]:
				screen.say(what, {"text": ""})
			_show_caption()
		else:
			picked.emit(id))
	screen.left.connect(func() -> void: focus(_thing if _by_keys else ""))
	get_window().size_changed.connect(_fit)
	_fit()
	_goal = _v(_cfg["torch"]["rest"])
	_aim = _goal
	_show_caption()

func _build_set() -> void:
	_set = (load(_cfg["set"]) as GDScript).new() if _cfg.has("set") else StairwellSet.new()  # "set": another view with the same things in it (title_gate.gd, #1049)
	vp.add_child(_set)
	_set.build(_cfg, not _off.has("continue"))
	_set.board.write(_credits)
	_set.key.unlocked.connect(func() -> void: picked.emit("confirmYes"))
	if camera != null:
		_dress()

func _dress() -> void:  # a view under the open sky brings its own air
	if _set.has_method("dress"):
		_set.dress(camera, _torch)

static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

func _add_camera() -> void:
	var c: Dictionary = _cfg["camera"]
	camera = Camera3D.new()
	camera.position = _v(c["pos"])
	camera.near = 0.05
	camera.far = 20.0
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
	_torch = SpotLight3D.new()
	_torch.light_color = Palette.TORCH_BULB
	_torch.spot_range = float(t["range"])
	_torch.spot_angle = float(t["angle"])
	_torch.spot_attenuation = float(t["attenuation"])
	_torch.spot_angle_attenuation = 0.2
	_torch.light_projector = load(StairwellSet.DIR + "beam_spot.png")
	_torch.light_specular = 0.0
	_torch.light_cull_mask &= ~StairwellSet.Key.HOLD
	_torch.shadow_enabled = true
	_torch.shadow_bias = 0.02
	_torch.shadow_blur = 0.4
	_torch.position = camera.position + _v(t["offset"])
	vp.add_child(_torch)
	_dress()

func _caption_label(f: FontFile) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", f)
	l.add_theme_color_override("font_outline_color", Palette.NEAR_BLACK)
	l.add_theme_constant_override("outline_size", 1)  # the font brings its own drawn outline
	l.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART  # a long reason goes to a second line, never off the picture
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
	screen.place()
	_dither.visible = on
	var m := _dither.material as ShaderMaterial
	m.set_shader_parameter("levels", float(r["levels"]))
	m.set_shader_parameter("strength", float(r["dither"]))
	m.set_shader_parameter("res", Vector2(vp.size))
	for l: Label in [_cap, _why]:
		l.add_theme_font_size_override("font_size", PixelFont.size_of(l.get_theme_font("font"), caption_scale(h)))
	_show_caption()

# The letters only grow by whole steps, so their pixels stay square: 1 at the lowest picture, 2 and more on taller ones.
func caption_scale(h: int) -> int:
	return maxi(1, roundi(h / float(_cfg["caption"]["pixelEvery"])))

# While a sheet is open the stairwell stays behind it, dark and deaf.
func set_active(on: bool) -> void:
	active = on
	_view.modulate = Color.WHITE if on else Color.WHITE.darkened(1.0 - float(_cfg["dim"]))
	_cap.visible = on
	_why.visible = on
	_fit()  # "Styl retro" may have been switched meanwhile
	if on:
		sounds.start_loops()
	else:
		sounds.stop_all()
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN if on else Input.MOUSE_MODE_VISIBLE

# ---- the settings, inside the fuse cabinet ----

# defs: id -> {label, min, max, step} (data/menu.json SETTINGS); read(id) and write(id, value) are the only way to the values.
# page: "cabinet" or "comfort" (the box under it).
func open_cabinet(defs: Dictionary, read: Callable, write: Callable, words: Dictionary, instant := false, page := "cabinet") -> void:
	_words = words
	_names.merge(words)
	var list: Array = _part_of(page).controls()
	for c: Dictionary in list:
		var id: String = c["id"]
		if c["kind"] != "button":
			_names[id] = defs[id]["label"]
			c.merge(defs[id])
			c["get"] = read.bind(id)
			c["set"] = func(v: Variant) -> void: write.call(id, v)
		c["plate"]["text"] = _names[id]
	var shut: bool = not screen.is_open()
	_look_at(page, list, instant)
	if shut and not instant:
		sounds.play("door")  # the tin door of the cabinet; turning to its other parts is silent
	for c: Dictionary in list:
		if c["kind"] != "button":
			_show_value(c["id"])

# The list of keys glued inside the door; what stands on it: menu_keys.gd.
func open_keys(lines: Array, title: String, reset: String, back: String, instant := false) -> void:
	var paper: Dictionary = _set.cabinet.keys_page(lines, title, reset)
	_names["back"] = back
	paper["controls"][-1]["plate"]["text"] = back
	_look_at("keys", paper["controls"], instant, paper["notes"])

# The credits, on the notice board.
func open_board(back: String) -> void:
	_names["back"] = back
	_look_at("board", _set.board.controls(back), false, _set.board.notes(), _set.board.pose(_near("board")))

# "Start again?": the key in front of your eyes. `says`: id of an answer -> what it does.
func open_key(question: String, yes: String, no: String, says: Dictionary) -> void:
	_names.merge({"confirmYes": yes, "hangBack": no}, true)
	_says = says
	_look_at("newGame", _set.key.controls(yes, no), false, [_set.key.question(question)], _set.key.pose())
	screen.focus("hangBack")  # the harmless answer first

# Playing with friends, at the mailboxes. `room`: what stands there (title_mailboxes.gd); called again whenever it changes.
func open_mail(room: Dictionary, names: Dictionary, instant := false) -> void:
	_names.merge(names, true)
	_status = {"text": room["status"], "bad": room["bad"]}
	var paper: Dictionary = _set.mail.show_room(room)
	var arriving := not at_mail()  # this is called again for every change in the room
	_look_at("mail", paper["controls"], instant, paper["notes"], _set.mail.pose(_near("mail")))
	if arriving and not instant:
		sounds.play("door")

func at_mail() -> bool:
	return _page == "mail" and screen.is_open()

func uncross() -> void:
	_status["bad"] = false
	_set.mail.uncross()
	_show_caption()

func _part_of(page: String) -> Node3D:
	return _set.cabinet.comfort if page == "comfort" else _set.cabinet

func _near(page: String) -> Dictionary:  # the numbers of one part; what it does not say is as for the whole cabinet
	return (_cfg["cabinet"] as Dictionary).merged(_cfg["cabinet"].get(page, _cfg.get(page, {})), true)

func _look_at(page: String, list: Array, instant: bool, notes: Array = [], pose := {}) -> void:
	_thing = {"board": "credits", "newGame": "newGame", "mail": "friends"}.get(page, "settings")
	var was := _page if screen.is_open() else ""
	_before = was if was != "" else page
	_page = page
	var ids := list.map(func(c: Dictionary) -> String: return c["id"])
	var first := ""
	if was == page:
		first = screen.focused if screen.focused in ids or ids.is_empty() else ids[0]  # what you were on may be gone
	elif was in ids:  # back from a part to the thing that led there
		first = was
	elif _by_keys:
		first = ids[0]
	var p := _near(page)
	if pose.is_empty():
		pose = {"pos": _v(p["pos"]), "rot": Vector3(0.0, float(p.get("yaw", 0.0)), 0.0), "fov": float(p["fov"]), "wide": float(p["wide"]), "look": _v(p["look"])}
	screen.enter(pose, list, first, instant, notes)
	set_active(true)
	if instant:
		_aim = screen.goal
		_set.cabinet.sheet.point_to(first, true)

func walk_back(instant := false) -> void:
	if screen.is_open() and not instant:
		sounds.play("step")
	screen.leave(instant)
	_show_caption()

func _on_value(id: String) -> void:
	if screen.control(id).get("kind", "text") != "text":  # typing is not a switch
		sounds.play("click")
	_show_value(id)
	_fit()  # "Styl retro" changes the very picture you are looking at
	_show_caption()

func _show_value(id: String) -> void:
	var c: Dictionary = screen.control(id)
	if not c.has("get") or c["kind"] == "text":  # words show themselves
		return
	var v: Variant = c["get"].call()
	_part_of(_page).show_value(id, inverse_lerp(c["min"], c["max"], v) if c["kind"] == "dial" else float(v))

# "Czułość myszy: 1.2", "Styl retro (PS1): tak"; a button has only its name.
func value_line(id: String) -> String:
	var c: Dictionary = screen.control(id)
	if c.is_empty() or not c.has("get") or c["kind"] == "text":  # what you write is read where you write it
		return String(_names.get(id, ""))
	var v: Variant = c["get"].call()
	if id == "fov":  # kept as the camera's height angle, shown as the width angle on a 16:9 screen, as games name it
		v = roundf(rad_to_deg(2.0 * atan(tan(deg_to_rad(float(v)) * 0.5) * 16.0 / 9.0)))
	return "%s: %s" % [_names[id], _number(v) if c["kind"] == "dial" else _words["on" if v else "off"]]

static func _number(v: float) -> String:  # 60, 0.35, 1.2
	return str(int(v)) if v == floorf(v) else String.num(v, 2)

# Which things can't be used now (id -> reason); the cellar door gets its padlock or its warm light.
func set_off(disabled: Dictionary) -> void:
	var changed: bool = _off.has("continue") != disabled.has("continue")
	_off = disabled
	if changed:
		_set.queue_free()
		_build_set()
	_show_caption()

func ids() -> Array:
	return (_cfg["hotspots"] as Dictionary).keys()

func is_off(id: String) -> bool:
	return _off.has(id)

func centre(id: String) -> Vector3:
	return _v(_cfg["hotspots"][id])

# Where a thing is on the small picture, in its pixels.
func on_picture(id: String) -> Vector2:
	return camera.unproject_position(centre(id))

func pick_radius() -> float:
	return float(_cfg["pickRadius"]) * vp.size.y

func pick_at(p: Vector2) -> String:
	var best := ""
	var d := pick_radius()
	for id: String in ids():
		var e := on_picture(id).distance_to(p)
		if e < d:
			d = e
			best = id
	return best

func focus(id: String) -> void:
	focused = id
	_goal = centre(id) if id != "" else _v(_cfg["torch"]["rest"])
	_show_caption()

# The nearest thing in the pressed direction; things off to the side count as further away.
func neighbour(id: String, dir: Vector2) -> String:
	if id == "":
		return "newGame" if is_off("continue") else "continue"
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

func activate() -> void:
	if focused == "":
		focus(neighbour("", Vector2.ZERO))
	elif not is_off(focused):
		picked.emit(focused)

func _show_caption() -> void:
	var c: Dictionary = _cfg["caption"]
	var walk: bool = screen != null and (screen.is_open() or screen.is_moving())
	var off := not walk and _off.has(focused)
	# The list of keys and the notices say everything on their own paper
	_cap.text = (value_line(screen.focused) if not _page in ["keys", "board"] else "") if walk and screen.is_open() else ("" if walk else String(_names.get(focused, "")))
	_why.text = String(_off[focused]) if off else (String(_says.get(screen.focused, "")) if walk and screen.is_open() and _page == "newGame" else "")
	if at_mail():
		_why.text = _status["text"]
	if _set.key.opening >= 0.0:  # answered
		_cap.text = ""
		_why.text = ""
	_cap.add_theme_color_override("font_color", Palette.CONCRETE if off else Palette.TEXT_PAPER)
	_why.add_theme_color_override("font_color", Palette.WARNING_RED if walk and (screen.focused == "confirmYes" or (_page == "mail" and _status["bad"])) else Palette.PAPER)
	var y := vp.size.y * (1.0 - float(c["bottom"]))
	for l: Label in [_why, _cap]:
		if l.text == "":
			continue
		# Height counted from the lines: a wrapping label only learns its own height a frame later
		l.size.x = floorf(vp.size.x * 0.92)
		l.size.y = l.get_line_count() * l.get_theme_font("font").get_height(l.get_theme_font_size("font_size"))
		y -= l.size.y
		l.position = Vector2(floorf((vp.size.x - l.size.x) * 0.5), floorf(y))  # whole pixels

func _input(event: InputEvent) -> void:
	if not active or not is_visible_in_tree():
		return
	if event is InputEventKey or event is InputEventMouse:
		_by_keys = event is InputEventKey
	if _set.key.opening >= 0.0:  # the key is in the lock: too late to change your mind
		get_viewport().set_input_as_handled()
		return
	if screen.is_open() or screen.is_moving():
		if event is InputEventMouse:
			screen.point(event, (make_input_local(event) as InputEventMouse).position / size * Vector2(vp.size))
			if event is InputEventMouseButton:
				get_viewport().set_input_as_handled()
		elif screen.key(event):
			get_viewport().set_input_as_handled()
		return
	if event is InputEventMouseMotion or (event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_LEFT):
		var p := (make_input_local(event) as InputEventMouse).position / size * Vector2(vp.size)
		focused = pick_at(p)
		_goal = camera.project_position(p, float(_cfg["torch"]["mouseDepth"]))
		if focused != "":
			_goal = _beam_blend(_goal, centre(focused), float(_cfg["torch"]["magnet"]))
		_show_caption()
		if event is InputEventMouseButton:
			get_viewport().set_input_as_handled()
			if focused != "":
				activate()
		return
	for a: Array in [["ui_left", Vector2.LEFT], ["ui_right", Vector2.RIGHT], ["ui_up", Vector2.UP], ["ui_down", Vector2.DOWN]]:
		if event.is_action_pressed(a[0], true):
			get_viewport().set_input_as_handled()
			focus(neighbour(focused, a[1]))
			return
	if event.is_action_pressed("ui_accept"):
		get_viewport().set_input_as_handled()
		activate()

# Between two aims at different distances: turn, don't cut through the air.
func _beam_blend(a: Vector3, b: Vector3, k: float) -> Vector3:
	var o := camera.position
	return o + (a - o).normalized().slerp((b - o).normalized(), k) * lerpf(a.distance_to(o), b.distance_to(o), k)

func _process(delta: float) -> void:
	_t += delta
	var t: Dictionary = _cfg["torch"]
	var k: float = smoothstep(0.0, 1.0, screen.k)  # how close to the cabinet we are
	var e: float = smoothstep(0.0, 1.0, screen.turn)
	var here := _near(_page if _page != "" else "cabinet")
	var there := _near(_before if _before != "" else "cabinet")  # the part we are turning away from
	var at := func(what: String) -> float: return lerpf(float(there[what]), float(here[what]), e)
	var on := func(page: String) -> float: return k * lerpf(float(_before == page), float(_page == page), e)
	_set.cabinet.open(screen.k if _thing == "settings" else 0.0, on.call("keys"))
	_set.mail.follow(screen, at_mail())
	_set.board.from_afar(_page != "board" or screen.k < 1.0)
	_set.key.show_at(screen.k if _page == "newGame" else 0.0, delta)
	if _set.key.opening > 0.0:  # through the door, into the dark
		_view.modulate = Color.WHITE.darkened(smoothstep(0.76, 1.0, _set.key.opening / float(_cfg["newGame"]["open"]["end"])))
	_set.cabinet.sheet.from_afar(_page != "keys" or screen.is_moving())
	_set.cabinet.comfort.open(on.call("comfort"))
	# The hand is beside the eye; in the cabinet it turns with you
	_torch.position = camera.position + _v(t["offset"]).lerp(camera.basis * _v(there["torchOffset"]).lerp(_v(here["torchOffset"]), e), k)
	_torch.spot_angle = lerpf(float(t["angle"]), at.call("torchAngle"), k)
	camera.environment.ambient_light_energy = lerpf(float(_cfg["ambient"]), at.call("ambient"), k)
	_aim = _aim.lerp(screen.goal if screen.is_open() else _goal, 1.0 - exp(-float(t["ease"]) * delta))
	# The hand holding the torch is never quite still
	var shake := Vector3(sin(_t * 1.3) + sin(_t * 3.1) * 0.4, sin(_t * 1.7 + 1.0), 0.0) * lerpf(float(_cfg["camera"]["sway"]), at.call("sway"), k)
	_torch.look_at(_aim + shake)
	var want := float(t["focusEnergy"] if focused != "" else t["energy"])
	want *= clampf(_aim.distance_to(camera.position) / float(t["evenAt"]), 0.55, 1.3)  # near things must not burn out
	want = lerpf(want, at.call("torchEnergy") * clampf(_aim.distance_to(camera.position) / at.call("evenAt"), 0.4, 1.1), k)
	_torch.light_energy = lerpf(_torch.light_energy, want, 1.0 - exp(-8.0 * delta))
	_set.animate(_t)
