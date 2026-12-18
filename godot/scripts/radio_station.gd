# The cellar radio (port of src/market/radio.js): the existing prop SM_Radio_VEF on the desk gets an [E] area. Press E: a
# short tuning sweep, then a worn-paper panel with today's bulletin typed out (headline, detail, what it means for prices).
# Text comes from news_logic.gd; numbers from data/news.json "RADIO". Game pauses while open, Esc closes (like bed_station.gd).
# Baked by tools/bake_place.gd (place_setup.json "stations" -> "radio"). The sound is synthesised here (no sound file).
extends Node3D

const GameData := preload("res://scripts/game_data.gd")
const News := preload("res://scripts/news_logic.gd")
const InteractableScript := preload("res://scripts/interactable.gd")
const MenuSheet := preload("res://scripts/menu_sheet.gd")
const MenuScrap := preload("res://scripts/menu_scrap.gd")

@export var radio_pos := Vector3(1.9, 0.95, -1.8)  # on the school desk (place_setup.json localProps)

var is_open := false
var shown_text := ""  # whole bulletin text of the last opening (for the test)
var _gs: Node
var _cfg: Dictionary
var _layer: CanvasLayer
var _root: Control
var _body: Label
var _typed := 0.0
var _player: AudioStreamPlayer3D
var _was_hud_visible := true

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_gs = get_node("/root/GameState")
	_cfg = GameData.load_data("news")["RADIO"]
	_layer = CanvasLayer.new()
	_layer.layer = 40
	add_child(_layer)
	_player = AudioStreamPlayer3D.new()
	_player.position = radio_pos
	_player.unit_size = float(_cfg["refDistance"])
	_player.volume_db = linear_to_db(float(_cfg["sweepVolume"]))
	_player.stream = make_sweep(float(_cfg["sweepSeconds"]))
	add_child(_player)
	var it := InteractableScript.new()
	it.prompt_text = "Włącz radio"
	it.max_distance = float(_cfg["interactDistance"])
	it.position = radio_pos
	it.add_box(Vector3(0.6, 0.4, 0.4))
	it.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(it)
	it.used.connect(open)

# Tuning sweep: a sine gliding up through hiss, 16-bit mono WAV built in code (radio.js makeSweep).
static func make_sweep(seconds: float) -> AudioStreamWAV:
	var rate := 22050
	var n := int(seconds * rate)
	var data := PackedByteArray()
	data.resize(n * 2)
	var phase := 0.0
	var rng := RandomNumberGenerator.new()
	rng.seed = 432
	for i in n:
		var t := float(i) / float(n)
		phase += TAU * (300.0 + 1800.0 * t * t) / float(rate)
		var env := sin(PI * t)
		var s := (sin(phase) * 0.25 + rng.randf_range(-1.0, 1.0) * 0.35) * env
		data.encode_s16(i * 2, int(clampf(s, -1.0, 1.0) * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	return w

# Plain text of the bulletin items (also what the panel types out).
static func bulletin_text(items: Array) -> String:
	var parts: Array = []
	for it in items:
		var p := String(it["headline"]) + "\n" + String(it["detail"])
		if String(it["meaning"]) != "":
			p += "\n» " + String(it["meaning"])
		if String(it["note"]) != "":
			p += "\n(" + String(it["note"]) + ")"
		parts.append(p)
	return "\n\n".join(parts)

func _input(event: InputEvent) -> void:
	if is_open and event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).physical_keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()

func open() -> void:
	if is_open:
		return
	is_open = true
	shown_text = bulletin_text(News.todays_bulletin(_gs))
	get_tree().paused = true
	var scene := get_tree().current_scene
	var hud := scene.find_child("InteractHud", true, false) as CanvasLayer if scene != null else null
	if hud != null:
		_was_hud_visible = hud.visible
		hud.visible = false
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_player.play()
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_layer.add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(Palette.FOG_CELLAR, 0.7)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(dim)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(centre)
	var sheet := MenuSheet.new()
	sheet.rnd_seed = 23
	centre.add_child(sheet)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(520, 0)
	box.add_theme_constant_override("separation", 8)
	sheet.add_child(box)
	var hand := SystemFont.new()
	hand.font_names = PackedStringArray(["Segoe Print", "Ink Free", "Bradley Hand", "Marker Felt", "Comic Sans MS", "sans-serif"])
	hand.font_weight = 700
	var tw := SystemFont.new()
	tw.font_names = PackedStringArray(["Courier New", "Courier", "Consolas", "monospace"])
	tw.font_weight = 700
	box.add_child(_label("RADIO", 30, Palette.RUST, hand))
	_body = _label(shown_text, 17, Palette.PANEL_DARK, tw)
	_body.visible_characters = 0
	_body.custom_minimum_size = Vector2(500, 0)
	box.add_child(_body)
	_typed = 0.0
	var scrap: Dictionary = GameData.load_data("menu")["MENU"]["scrap"]
	var c := MenuScrap.new()
	c.setup("Wyłącz (Esc)", scrap, "paper", 9, hand, Palette.PANEL_DARK)
	c.pressed.connect(close)
	box.add_child(c)

# Typewriter effect; runs while paused (process_mode ALWAYS).
func _process(delta: float) -> void:
	if is_open and _body != null:
		_typed += delta * float(_cfg["typeSpeed"])
		_body.visible_characters = int(_typed)

func close() -> void:
	if not is_open:
		return
	is_open = false
	_player.stop()
	if _root != null:
		_root.queue_free()
		_root = null
	_body = null
	var scene := get_tree().current_scene
	var hud := scene.find_child("InteractHud", true, false) as CanvasLayer if scene != null else null
	if hud != null:
		hud.visible = _was_hud_visible
	get_tree().paused = false
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _exit_tree() -> void:
	if is_open:
		close()

func _label(text: String, size: int, ink: Color, font: Font) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", ink)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
