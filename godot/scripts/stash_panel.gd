# The wardrobe ("Szafa") in the cellar (port of src/cellar/stash.js): look at it, press E, a paper sheet lists everything
# stored in the cellar: money, pieces with weights, metal to sell. NEW vs the JS: a button "Rozpakuj torbę (x kg)" moves
# every piece of the raid bag into the stash (extraction is not built yet, so this is how things get in).
# The wardrobe model is baked into the cellar .glb; this node only adds the interaction and the panel.
# Same way of working as bag_window.gd: the game is paused while open, Esc/close button closes (and does not open the
# pause menu), the mouse is free and then captured again. Baked by tools/bake_place.gd (place_setup.json "cellar" -> "stash").
extends Node3D

const GameData := preload("res://scripts/game_data.gd")
const Proc := preload("res://scripts/cellar_processing.gd")
const InteractableScript := preload("res://scripts/interactable.gd")
const MenuScrap := preload("res://scripts/menu_scrap.gd")
const MenuSheet := preload("res://scripts/menu_sheet.gd")

@export var box_centre := Vector3(3.62, 0.95, 3.3)  # wardrobe at x ~3.72, z ~3.3, front faces -x
@export var box_size := Vector3(0.9, 1.9, 1.1)
@export var max_distance := 2.6

var is_open := false
var _gs: Node
var _layer: CanvasLayer
var _root: Control
var _content: VBoxContainer
var _font: Font
var _type_font: Font
var _was_hud_visible := true

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # keeps working while the game is paused
	_gs = get_node("/root/GameState")
	var hand := SystemFont.new()
	hand.font_names = PackedStringArray(["Segoe Print", "Ink Free", "Bradley Hand", "Marker Felt", "Comic Sans MS", "sans-serif"])
	hand.font_weight = 700
	_font = hand
	var tw := SystemFont.new()
	tw.font_names = PackedStringArray(["Courier New", "Courier", "Consolas", "monospace"])
	tw.font_weight = 700
	_type_font = tw
	_layer = CanvasLayer.new()
	_layer.layer = 40  # same as the bag window: above the HUDs, under the menu (50)
	add_child(_layer)
	var it := InteractableScript.new()
	it.prompt_text = "Zajrzyj do szafy"
	it.max_distance = max_distance
	it.position = box_centre
	it.add_box(box_size)
	it.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(it)
	it.used.connect(open)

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
	dim.color = Color(Palette.FOG_CELLAR, 0.7)
	dim.set_anchors_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(dim)
	var centre := CenterContainer.new()
	centre.set_anchors_preset(Control.PRESET_FULL_RECT)
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(centre)
	var sheet := MenuSheet.new()
	sheet.rnd_seed = 11
	centre.add_child(sheet)
	_content = VBoxContainer.new()
	_content.custom_minimum_size = Vector2(500, 0)
	_content.add_theme_constant_override("separation", 6)
	sheet.add_child(_content)
	_fill()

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

func unload() -> void:
	Proc.unload_bag(_gs)
	_gs.save_game()
	if is_open:
		_fill()

# The panel text, as stash.js overview(): money, pieces with weights, metal to sell. (Public for the test.)
func overview_lines() -> Array:
	var items: Dictionary = GameData.load_data("items")["ITEMS"]
	var metals: Dictionary = GameData.load_data("metals")["METALS"]
	var lines: Array = []
	lines.append("Pieniądze: " + Proc.rub_text(float(_gs.state["money"])))
	lines.append("")
	lines.append("Rzeczy (%s kg):" % Proc.kg_text(Proc.stash_weight(_gs)))
	if (_gs.state["inventory"] as Array).is_empty():
		lines.append("  (pusto)")
	for e in _gs.state["inventory"]:
		var it: Dictionary = items[String(e["item"])]
		lines.append("  %d× %s · %s kg" % [int(e["count"]), it["name"], Proc.kg_text(float(it["weightKg"]) * int(e["count"]))])
	lines.append("")
	lines.append("Metal do sprzedania:")
	if (_gs.state["metals"] as Dictionary).is_empty():
		lines.append("  (brak)")
	for id in _gs.state["metals"].keys():
		lines.append("  %s kg %s" % [Proc.kg_text(float(_gs.state["metals"][id])), metals[id]["name"]])
	return lines

func _fill() -> void:
	for c in _content.get_children():
		_content.remove_child(c)
		c.queue_free()
	_content.add_child(_label("SZAFA", 30, Palette.RUST, _font))
	_content.add_child(_label("Wszystko, co masz w piwnicy", 18, Palette.PANEL_DARK, _type_font))
	_content.add_child(_label("\n".join(overview_lines()), 19, Palette.PANEL_DARK, _type_font))
	var cfg: Dictionary = GameData.load_data("menu")["MENU"]["scrap"]
	if not (_gs.state["bag"] as Array).is_empty():
		var b := MenuScrap.new()
		b.setup("Rozpakuj torbę (%s kg)" % Proc.kg_text(_gs.bag_weight(), 0.1), cfg, "card", 5, _font, Palette.PANEL_DARK)
		b.pressed.connect(unload)
		_content.add_child(b)
	var c := MenuScrap.new()
	c.setup("Zamknij (Esc)", cfg, "paper", 9, _font, Palette.PANEL_DARK)
	c.pressed.connect(close)
	_content.add_child(c)

func _label(text: String, size: int, ink: Color, font: Font) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", ink)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
