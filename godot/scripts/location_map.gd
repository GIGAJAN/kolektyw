# The paper map on the cellar wall: look at it, press E, a hand-drawn region map opens with one pin per place.
# Click a pin: name + blurb + "Jedz". Ported places travel (scripts/travel.gd); the rest say "wkrotce".
# Port of src/cellar/locationMap.js without vehicles, tiers and clock (Godot has none yet). Pins: data/travel_places.json.
# Esc or "Wroc do piwnicy" closes it. Placed by hand in cellar.tscn (and by bake_place.gd from place_setup.json "mapBoard").
extends Node3D

const PaletteScript := preload("res://scripts/palette.gd")
const GameData := preload("res://scripts/game_data.gd")
const TravelScript := preload("res://scripts/travel.gd")
const ScrapyardScript := preload("res://scripts/scrapyard_panel.gd")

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
var _scrapyard: Node  # the scrapyard screen, opened by the "Skup złomu" pin

func _ready() -> void:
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
	_label.text = "[E]  Mapa wypraw"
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
	return l

func _make_button(text: String, colour: Color) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", 16)
	b.add_theme_color_override("font_color", PaletteScript.PANEL_DARK)
	b.add_theme_color_override("font_hover_color", PaletteScript.PANEL_DARK)
	b.add_theme_color_override("font_pressed_color", PaletteScript.PANEL_DARK)
	b.add_theme_color_override("font_disabled_color", PaletteScript.PANEL_DARK)
	for state in ["normal", "hover", "pressed", "disabled"]:
		var sb := StyleBoxFlat.new()
		sb.bg_color = colour if state != "disabled" else colour.darkened(0.5)
		sb.content_margin_left = 14
		sb.content_margin_right = 14
		sb.content_margin_top = 6
		sb.content_margin_bottom = 6
		sb.set_corner_radius_all(3)
		b.add_theme_stylebox_override(state, sb)
	return b

func _build_panel() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 3
	_layer.visible = false
	add_child(_layer)
	var dim := ColorRect.new()
	dim.color = Color(PaletteScript.PANEL_DARK, 0.85)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(dim)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(centre)
	var panel := PanelContainer.new()
	var sb := StyleBoxFlat.new()
	sb.bg_color = PaletteScript.PANEL_DARK
	sb.border_color = PaletteScript.WOOD
	sb.set_border_width_all(2)
	sb.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", sb)
	centre.add_child(panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 6)
	panel.add_child(box)
	box.add_child(_make_label("MAPA OKOLICY", 24, PaletteScript.BRASS))
	box.add_child(_make_label("Wybierz miejsce na wyprawę.", 15, PaletteScript.TEXT_PAPER))
	var canvas := MapCanvas.new()
	canvas.custom_minimum_size = Vector2(MAP_W, MAP_H)
	box.add_child(canvas)
	for p in _places:
		_add_pin(canvas, p)
	_info_title = _make_label("", 18, PaletteScript.BRASS)
	_info_text = _make_label("Kliknij pinezkę, żeby zobaczyć szczegóły miejsca.", 15, PaletteScript.TEXT_PAPER)
	_info_text.custom_minimum_size = Vector2(MAP_W, 70)
	box.add_child(_info_title)
	box.add_child(_info_text)
	var row := HBoxContainer.new()
	row.alignment = BoxContainer.ALIGNMENT_END
	row.add_theme_constant_override("separation", 10)
	box.add_child(row)
	_go = _make_button("Jedź", PaletteScript.BRASS)
	_go.disabled = true
	_go.pressed.connect(_on_go)
	row.add_child(_go)
	var close := _make_button("Wróć do piwnicy (Esc)", PaletteScript.CONCRETE)
	close.pressed.connect(_close)
	row.add_child(close)

func _add_pin(canvas: Control, p: Dictionary) -> void:
	var pos := Vector2(float(p["pin"][0]) * 6.4, float(p["pin"][1]) * 0.62 * 6.4)
	var pin := Button.new()
	pin.size = Vector2(18, 18)
	pin.position = pos - pin.size / 2
	pin.focus_mode = Control.FOCUS_NONE
	var ported := p["scene"] != null or String(p.get("screen", "")) != ""
	for state in ["normal", "hover", "pressed", "disabled"]:
		var s := StyleBoxFlat.new()
		s.bg_color = PaletteScript.BRICK if ported else PaletteScript.PANEL_DARK
		s.border_color = PaletteScript.BRASS if state == "hover" else PaletteScript.TEXT_PAPER
		s.set_border_width_all(2)
		s.set_corner_radius_all(9)
		pin.add_theme_stylebox_override(state, s)
	pin.pressed.connect(_select.bind(String(p["id"])))
	canvas.add_child(pin)
	_pins[String(p["id"])] = pin
	var name_text := String(p["name"]) + ("" if ported else " (wkrótce)")
	var l := _make_label(name_text, 14, PaletteScript.PANEL_DARK)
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
			_go.disabled = false
		_info_text.text = lines

func _on_go() -> void:
	for p in _places:
		if String(p["id"]) == _selected and String(p.get("screen", "")) == "scrapyard":
			_open_scrapyard()
			return
		if String(p["id"]) == _selected and p["scene"] != null and _selected != _current_id():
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
	if _open and k.physical_keycode == KEY_ESCAPE:
		_close()
		get_viewport().set_input_as_handled()
	elif not _open and not _busy and k.physical_keycode == KEY_E and can_use():
		open()
		get_viewport().set_input_as_handled()

# The hand-drawn region: river, railway, forest blobs, frame (like drawMap in the JS game).
class MapCanvas extends Control:
	func _draw() -> void:
		var s := 6.4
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
		draw_rect(Rect2(Vector2(1, 1) * s, Vector2(98, 60) * s), Palette.PANEL_DARK, false, 0.5 * s)
