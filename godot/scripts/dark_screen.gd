# Base of the dark 2D screens (the scrapyard "Skup złomu" and the elevator build panel). Same way of working as stash_panel.gd:
# the game is paused while open, Esc / the close button closes (and does not open the pause menu), the mouse is free
# and captured again afterwards. Look: a torn paper sheet held by tape, handwritten title, typed text, paper-scrap buttons
# (like stash_panel.gd; docs/MOODBOARD.md, the space elevator + scrapyard notes). Children only write _fill() (rebuild the content) and call refill() after a change.
extends Node

@export var panel_width := 640.0
var sheet_seed := 7

const MenuSheet := preload("res://scripts/menu_sheet.gd")
const MenuScrap := preload("res://scripts/menu_scrap.gd")
const ScreenData := preload("res://scripts/game_data.gd")

var is_open := false
var _layer: CanvasLayer
var _root: Control
var _content: VBoxContainer
var _font: Font  # typewriter, for the text
var _hand: Font  # handwriting, for the titles
var _was_hud_visible := true

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # keeps working while the game is paused
	var mono := SystemFont.new()
	mono.font_names = PackedStringArray(["Courier New", "Courier", "Consolas", "monospace"])
	mono.font_weight = 700
	_font = mono
	var hand := SystemFont.new()
	hand.font_names = PackedStringArray(["Segoe Print", "Ink Free", "Bradley Hand", "Marker Felt", "Comic Sans MS", "sans-serif"])
	hand.font_weight = 700
	_hand = hand
	_layer = CanvasLayer.new()
	_layer.layer = 40  # same as the bag window: above the HUDs, under the menu (50)
	add_child(_layer)

func _input(event: InputEvent) -> void:
	if not is_open:
		return
	if event is InputEventKey and (event as InputEventKey).echo:
		return
	if event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).physical_keycode == KEY_ESCAPE:
		close()
		get_viewport().set_input_as_handled()  # Esc must not also open the pause menu

func open() -> void:
	if is_open:
		return
	is_open = true
	get_tree().paused = true
	var hud := _hud()
	if hud != null:
		_was_hud_visible = hud.visible
		hud.visible = false
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_STOP
	_layer.add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(Palette.FOG_CELLAR, 0.8)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(dim)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(centre)
	var panel := MenuSheet.new()
	panel.rnd_seed = sheet_seed
	centre.add_child(panel)
	_content = VBoxContainer.new()
	_content.custom_minimum_size = Vector2(panel_width, 0)
	_content.add_theme_constant_override("separation", 6)
	panel.add_child(_content)
	refill()

func close() -> void:
	if not is_open:
		return
	is_open = false
	if _root != null:
		_root.queue_free()
		_root = null
	var hud := _hud()
	if hud != null:
		hud.visible = _was_hud_visible
	get_tree().paused = false
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _exit_tree() -> void:
	if is_open:
		close()

func _hud() -> CanvasLayer:
	var scene := get_tree().current_scene
	return scene.find_child("InteractHud", true, false) as CanvasLayer if scene != null else null

func refill() -> void:
	if _content == null:
		return
	for c in _content.get_children():
		_content.remove_child(c)
		c.queue_free()
	_fill()

# Children override: add the screen's widgets to _content.
func _fill() -> void:
	pass

# ---- small widget helpers ----

func _box(fill: Color, border: Color, border_w: int, margin: int) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = fill
	sb.border_color = border
	sb.set_border_width_all(border_w)
	sb.set_content_margin_all(margin)
	return sb

# Callers name light inks (made for a dark panel); on paper they become dark pen / marker colours.
func _ink(c: Color) -> Color:
	if c == Palette.TEXT_PAPER:
		return Palette.PANEL_DARK
	if c == Palette.BRASS:
		return Palette.RUST
	if c == Palette.CONCRETE:
		return Palette.WOOD
	if c == Palette.FIRE:
		return Palette.WARNING_RED
	return c

func _label(text: String, size: int, ink: Color) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Big text is handwritten, the rest typed; the 0.6 degree tilt makes lines sit a little off the page.
	l.add_theme_font_override("font", _hand if size >= 22 else _font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", _ink(ink))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.rotation = deg_to_rad(float(absi(text.hash()) % 13 - 6) * 0.1)
	return l

# A scrap of paper / tape as the button (menu_scrap.gd). Grey = tape (close), brass = card, else paper.
func _button(text: String, colour: Color = Palette.BRASS, disabled := false) -> Button:
	var cfg: Dictionary = (ScreenData.load_data("menu")["MENU"]["scrap"] as Dictionary).duplicate()
	cfg["fontSize"] = 15
	cfg["pad"] = 14
	cfg["nudge"] = 6
	cfg["indent"] = [0, 6]
	cfg["extraWidth"] = [0, 14]
	cfg["height"] = [34, 40]
	cfg["minWidth"] = 60
	var b := MenuScrap.new()
	b.setup(text, cfg, "tape" if colour == Palette.CONCRETE else "card", absi(text.hash()), _font, Palette.PANEL_DARK)
	b.disabled = disabled
	b.focus_mode = Control.FOCUS_NONE
	return b

# A progress bar as a yellowed tape measure with a red marker.
func _bar(fraction: float, _colour: Color, width: float) -> Control:
	return RaggedUI.tape_measure_bar(fraction, int(width), 22, int(width) + 3)

# A row of children at the right edge.
func _row_right() -> HBoxContainer:
	var r := HBoxContainer.new()
	r.alignment = BoxContainer.ALIGNMENT_END
	r.add_theme_constant_override("separation", 10)
	return r
