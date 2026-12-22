# The paper map on the cellar wall: look at it, press E, a hand-drawn region map opens with one pin per place.
# Click a pin: name + blurb + "Jedz". Ported places travel (scripts/travel.gd); the rest say "wkrotce".
# Port of src/cellar/locationMap.js without vehicles and tiers (the trip adds minutes to the world clock, scripts/world_clock.gd). Pins: data/travel_places.json.
# Esc or "Wroc do piwnicy" closes it. Placed by hand in cellar.tscn (and by bake_place.gd from place_setup.json "mapBoard").
extends Node3D

const PaletteScript := preload("res://scripts/palette.gd")
const GameData := preload("res://scripts/game_data.gd")
const ControlsScript := preload("res://scripts/controls.gd")
const TravelScript := preload("res://scripts/travel.gd")
const ScrapyardScript := preload("res://scripts/scrapyard_panel.gd")
const MenuScrap := preload("res://scripts/menu_scrap.gd")
const MapPin := preload("res://scripts/map_pin.gd")
const NightGate := preload("res://scripts/night_gate.gd")
const VehicleLogic := preload("res://scripts/vehicle_logic.gd")
const GaragePanel := preload("res://scripts/garage_panel.gd")

@export var max_distance := 2.6
@export var look_cone_deg := 35.0
const MAP_W := 640.0
const MAP_H := 396.8  # 100 x 62 paper units, 6.4 px each

var _label: Label
var _layer: CanvasLayer
var _info_title: Label
var _info_text: Label
var _go: Button
var _pins := {}        # id -> Button
var _places: Array = []
var _selected := ""
var _open := false
var _busy := false
var _player: Node
var _font: Font
var _scrapyard: Node  # the scrapyard screen, opened by the "Skup złomu" pin

func _ready() -> void:
	var hand := SystemFont.new()  # same handwriting as the bag window
	hand.font_names = PackedStringArray(["Segoe Print", "Ink Free", "Bradley Hand", "Marker Felt", "Comic Sans MS", "sans-serif"])
	hand.font_weight = 700
	_font = hand
	_build_board()
	_places = GameData.load_data("travel_places")["places"] as Array
	_build_prompt()
	_build_panel()

# --- the board on the wall (same sizes as createMapBoard in the JS game, local +z = out of the wall into the room) ---

func _box(size: Vector3, pos: Vector3, colour: Color, rz := 0.0) -> void:
	var m := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = size
	m.mesh = b
	var mat := StandardMaterial3D.new()
	mat.albedo_color = colour
	mat.roughness = 1.0
	m.material_override = mat
	m.position = pos
	m.rotation.z = rz
	add_child(m)

func _build_board() -> void:
	if get_parent().has_node("Look/wall_map"):
		return  # the place brings its own painted sheet (tools/bake_cellar_props.py)
	_box(Vector3(1.2, 0.86, 0.012), Vector3.ZERO, PaletteScript.PAPER)                                   # the sheet
	_box(Vector3(1.2, 0.03, 0.016), Vector3(0, 0.445, 0), PaletteScript.WOOD)                            # wooden top strip
	_box(Vector3(0.5, 0.05, 0.004), Vector3(-0.2, -0.1, 0.008), PaletteScript.CONCRETE_MOSSY, 0.5)       # river
	_box(Vector3(0.6, 0.012, 0.004), Vector3(0.15, 0.1, 0.008), PaletteScript.FOG_RAID, -0.35)           # railway
	var pins := [Vector2(-0.3, -0.16), Vector2(0.2, 0.12), Vector2(-0.12, 0.2), Vector2(0.38, -0.2)]
	for p in pins:
		var s := MeshInstance3D.new()
		var sm := SphereMesh.new()
		sm.radius = 0.02
		sm.height = 0.04
		sm.radial_segments = 8
		sm.rings = 6
		s.mesh = sm
		var mat := StandardMaterial3D.new()
		mat.albedo_color = PaletteScript.BRICK
		mat.roughness = 0.6
		s.material_override = mat
		s.position = Vector3(p.x, p.y, 0.02)
		add_child(s)
	for i in pins.size() - 1:  # string between the pins
		var a: Vector2 = pins[i]
		var b: Vector2 = pins[i + 1]
		_box(Vector3(a.distance_to(b), 0.004, 0.003), Vector3((a.x + b.x) / 2, (a.y + b.y) / 2, 0.022), PaletteScript.TEXT_PAPER, (b - a).angle())

# --- prompt and panel ---

func _build_prompt() -> void:
	var hud := CanvasLayer.new()
	hud.layer = 2
	add_child(hud)
	_label = Label.new()
	_label.text = "[%s]  Mapa wypraw" % ControlsScript.label("interact")
	_label.add_theme_color_override("font_color", PaletteScript.TEXT_PAPER)
	_label.add_theme_color_override("font_outline_color", PaletteScript.PANEL_DARK)
	_label.add_theme_constant_override("outline_size", 6)
	_label.add_theme_font_size_override("font_size", 22)
	_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_label.position.y = -140.0
	_label.visible = false
	hud.add_child(_label)

func _make_label(text: String, size: int, colour: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", colour)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_override("font", _font)
	return l

func _make_button(text: String, kind: String, rnd_seed: int) -> Button:
	var b := MenuScrap.new()  # a paper scrap like the menu entries; disabled = crossed out in pencil
	var cfg: Dictionary = GameData.load_data("menu")["MENU"]["scrap"]
	b.setup(text, cfg, kind, rnd_seed, _font, PaletteScript.PANEL_DARK)
	return b

func _build_panel() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 3
	_layer.visible = false
	add_child(_layer)
	var dim := ColorRect.new()
	dim.color = Color(PaletteScript.FOG_CELLAR, 0.8)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(dim)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(centre)
	var panel := RaggedUI.paper_sheet(11)
	centre.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)
	box.add_child(_make_label("MAPA OKOLICY", 26, PaletteScript.RUST))
	var canvas := MapCanvas.new()
	canvas.custom_minimum_size = Vector2(MAP_W, MAP_H)
	box.add_child(canvas)
	for p in _places:
		_add_pin(canvas, p)
	var note := RaggedUI.paper_sheet(23)  # the info box: a torn note stuck under the map
	note.rotation = -0.012
	note.custom_minimum_size = Vector2(400, 0)
	note.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var low := HBoxContainer.new()  # note on the left, the two scraps stacked on the right: keeps it all on one screen
	low.add_theme_constant_override("separation", 16)
	box.add_child(low)
	low.add_child(note)
	var nbox := VBoxContainer.new()
	note.add_child(nbox)
	_info_title = _make_label("", 20, PaletteScript.RUST)
	_info_text = _make_label("Kliknij pinezkę, żeby zobaczyć szczegóły miejsca.", 15, PaletteScript.PANEL_DARK)
	_info_text.add_theme_constant_override("line_spacing", -6)
	_info_text.custom_minimum_size = Vector2(320, 40)
	nbox.add_child(_info_title)
	nbox.add_child(_info_text)
	var row := VBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	row.add_theme_constant_override("separation", 10)
	low.add_child(row)
	_go = _make_button("Jedź", "paper", 31)
	_go.disabled = true
	_go.pressed.connect(_on_go)
	row.add_child(_go)
	var close := _make_button("Wróć (Esc)", "card", 32)
	close.pressed.connect(_close)
	row.add_child(close)

func _add_pin(canvas: Control, p: Dictionary) -> void:
	var pos := Vector2(float(p["pin"][0]) * 6.4, float(p["pin"][1]) * 0.62 * 6.4)
	var pin := MapPin.new()
	var ported := p["scene"] != null or String(p.get("screen", "")) != ""
	pin.setup(ported, String(p["id"]).hash())
	pin.position = pos - pin.size / 2
	pin.focus_mode = Control.FOCUS_NONE
	pin.pressed.connect(_select.bind(String(p["id"])))
	canvas.add_child(pin)
	_pins[String(p["id"])] = pin
	var name_text := String(p["name"]) + ("" if ported else " (wkrótce)")
	var l := _make_label(name_text, 15, PaletteScript.PANEL_DARK)
	l.autowrap_mode = TextServer.AUTOWRAP_OFF
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	canvas.add_child(l)
	# Centred above the pin; keep it inside the paper at the edges.
	l.position = Vector2(clampf(pos.x - l.get_minimum_size().x / 2, 6, MAP_W - 6 - l.get_minimum_size().x), pos.y - 32)

func _current_id() -> String:
	var scene := get_tree().current_scene
	return scene.scene_file_path.get_file().get_basename() if scene != null else ""

func _select(id: String) -> void:
	_selected = id
	for p in _places:
		if String(p["id"]) != id:
			continue
		_info_title.text = String(p["name"])
		var lines := String(p["blurb"])
		if String(p.get("screen", "")) != "":
			lines += "\n\nBez dojazdu: otwiera ekran skupu."
			_go.disabled = false
		elif p["scene"] == null:
			lines += "\n\nJeszcze niedostępne: to miejsce nie jest gotowe w tej wersji."
			_go.disabled = true
		elif id == _current_id():
			lines += "\n\nJesteś tutaj."
			_go.disabled = true
		else:
			lines += "\n\nDojazd: %d min." % TravelScript.minutes_for(p)
			var why := _vehicle_block(p)
			if why == "":
				why = _night_block(p)
			if why != "":
				lines += "\nZamknięte: %s." % why
			_go.disabled = why != ""
		_info_text.text = lines

# The vehicle you ride can't get there: "" or the reason (port of mapAccess.js accessOf).
func _vehicle_block(p: Dictionary) -> String:
	var gs := get_node_or_null("/root/GameState")
	if gs == null:
		return ""
	var acc := VehicleLogic.access_of(gs, p)
	return "za daleko dla twojego pojazdu (wymaga: %s)" % acc["need"] if bool(acc["locked"]) else ""

# Night-only places (depot): "" or the reason you can't go now, judged at arrival time (#431).
func _night_block(p: Dictionary) -> String:
	var gs := get_node_or_null("/root/GameState")
	if gs == null or not NightGate.has_rule(String(p["id"])):
		return ""
	return NightGate.trip_block(String(p["id"]), gs, TravelScript.minutes_for(p))

# Time moves between visits: grey out the pins that are closed right now.
func _refresh_pins() -> void:
	for p in _places:
		var pin: Control = _pins.get(String(p["id"]))
		if pin != null:
			pin.modulate = PaletteScript.CONCRETE if _night_block(p) != "" or _vehicle_block(p) != "" else Color.WHITE

func _on_go() -> void:
	for p in _places:
		if String(p["id"]) == _selected and String(p.get("screen", "")) == "scrapyard":
			_open_scrapyard()
			return
		if String(p["id"]) == _selected and p["scene"] != null and _selected != _current_id():
			var net := get_node_or_null("/root/Net")
			if net != null and net.online and bool(p.get("raid", false)):
				_close()  # online a raid needs everybody's yes: the host runs a vote (net_raid.gd)
				net.raid.propose(String(p["id"]))
				return
			_busy = true
			_go.disabled = true
			TravelScript.go(self, p)
			return

# The scrapyard is a screen, not a place: the map closes and the screen opens (Esc there returns to the cellar).
func _open_scrapyard() -> void:
	_close()
	if _scrapyard == null:
		_scrapyard = ScrapyardScript.new()
		_scrapyard.name = "Scrapyard"
		add_child(_scrapyard)
	_scrapyard.open()

# --- opening / closing ---

func can_use() -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return false
	var to_board := global_position - cam.global_position
	if to_board.length() > max_distance:
		return false
	return (-cam.global_transform.basis.z).angle_to(to_board) <= deg_to_rad(look_cone_deg)

func _process(_delta: float) -> void:
	_label.visible = not _open and not _busy and can_use()
	_label.text = "[%s]  Mapa wypraw" % ControlsScript.label("interact")

func open() -> void:
	if _open:
		return
	_open = true
	_label.visible = false
	_layer.visible = true
	_player = get_parent().get_node_or_null("Player")
	if _player != null:  # no walking or looking behind the map, and a click must not grab the mouse back
		_player.set_process_input(false)
		_player.set_physics_process(false)
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_refresh_pins()
	_select(_selected if _selected != "" else _current_id())

func _close() -> void:
	if not _open or _busy:
		return
	_open = false
	_layer.visible = false
	if _player != null:
		_player.set_process_input(true)
		_player.set_physics_process(true)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var k := event as InputEventKey
	if not k.pressed or k.echo:
		return
	if OS.is_debug_build() and not _open and k.physical_keycode == KEY_F10:  # debug: the garage until the phone's "Garaż" call opens it
		GaragePanel.open_in(get_parent())
		return
	if _open and k.physical_keycode == KEY_ESCAPE:
		_close()
		get_viewport().set_input_as_handled()
	elif not _open and not _busy and k.is_action_pressed("interact") and can_use():
		open()
		get_viewport().set_input_as_handled()

# The hand-drawn region: river, railway, forest blobs, frame (like drawMap in the JS game).
class MapCanvas extends Control:
	var _wear: ImageTexture

	func _ready() -> void:  # stains and fold lines on the paper, made once (WearKit)
		var img := Image.create(320, 198, false, Image.FORMAT_RGBA8)
		WearKit.blotches(img, Palette.PAPER, 5, 0.12)
		WearKit.grime(img, 6, 0.25)
		var rng := RandomNumberGenerator.new()
		rng.seed = 9
		for x in [107, 213]:  # two vertical folds, one across
			WearKit.line(img, Vector2(x, 0), Vector2(x + 2, 198), Color(Palette.WOOD_DARK, 0.35), 1.0, rng)
		WearKit.line(img, Vector2(0, 99), Vector2(320, 97), Color(Palette.WOOD_DARK, 0.35), 1.0, rng)
		_wear = WearKit.to_texture(img, 2)

	func _draw() -> void:
		var s := 6.4
		if _wear != null:
			draw_texture(_wear, Vector2.ZERO)
		else:
			draw_rect(Rect2(Vector2.ZERO, Vector2(640, 396.8)), Palette.PAPER)
		var river := PackedVector2Array()
		for i in 41:  # the JS bezier "M0 44 C20 38 30 52 50 44 S80 30 100 38" approximated by a sine
			var x := i * 2.5
			river.append(Vector2(x * s, (41.0 + 4.0 * sin(x / 100.0 * TAU) - 3.0 * x / 100.0) * s))
		draw_polyline(river, Palette.CONCRETE_MOSSY, 3.2 * s, true)
		var a := Vector2(0, 20) * s
		var b := Vector2(100, 34) * s
		var n := 28
		for i in n:  # dashed railway
			if i % 2 == 0:
				draw_line(a.lerp(b, float(i) / n), a.lerp(b, float(i + 1) / n), Palette.PANEL_DARK, 0.7 * s)
		for f in [[8, 10, 5], [14, 14, 4], [86, 8, 6], [92, 14, 4], [48, 56, 5], [54, 52, 4]]:
			draw_circle(Vector2(f[0], f[1]) * s, f[2] * s, Color(Palette.GUARD_GREEN, 0.55))
		var fr := PackedVector2Array([Vector2(1, 1.3), Vector2(50, 0.8), Vector2(99, 1.2), Vector2(99.3, 31), Vector2(98.8, 61), Vector2(50, 61.4), Vector2(1.2, 60.8), Vector2(0.8, 30), Vector2(1, 1.3)])
		for i in fr.size():
			fr[i] *= s
		draw_polyline(fr, Palette.PANEL_DARK, 0.5 * s)  # hand-drawn frame, not quite square
