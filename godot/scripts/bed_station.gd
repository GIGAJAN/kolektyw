# The mattress in the cellar (port of src/cellar/bed.js): look at it, press E, pick how long to sleep. The screen fades to
# black, the world clock jumps (past midnight = a new day and new scrapyard prices, see world_clock.gd), a long sleep
# lowers Heat, and a note says when you woke up. Numbers: data/cellar.json "BED" (+ "HEAT".dailyCooldown).
# The collider is already baked in the cellar place.json (JS BED x -2.28, z -4.45); this node builds the model and the interaction.
# Same way of working as stash_panel.gd: the game is paused while it is open. Baked by tools/bake_place.gd (place_setup.json "stations" -> "bed").
extends Node3D

const GameData := preload("res://scripts/game_data.gd")
const Clock := preload("res://scripts/world_clock.gd")
const InteractableScript := preload("res://scripts/interactable.gd")
const MenuScrap := preload("res://scripts/menu_scrap.gd")
const MenuSheet := preload("res://scripts/menu_sheet.gd")

@export var bed_centre := Vector3(-2.28, 0.0, -4.45)
@export var max_distance := 2.6

var is_open := false
var busy := false
var last_text := ""  # the wake-up note of the last sleep (for the test)
var _gs: Node
var _cfg: Dictionary
var _layer: CanvasLayer
var _root: Control
var _fade: ColorRect
var _fade_label: Label
var _font: Font
var _type_font: Font
var _was_hud_visible := true

# Minutes of sleep for a choice: "morning" / "evening" = until that hour, "short" = a fixed nap.
static func plan_minutes(gs: Node, key: String, cfg: Dictionary) -> float:
	if key == "short":
		return float(cfg["shortMinutes"])
	var target := float(int(cfg["morningHour"] if key == "morning" else cfg["eveningHour"]) * 60)
	var d := target - float(gs.state["minutes"])
	return d if d > 0.0 else d + 1440.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # keeps working while the game is paused
	_gs = get_node("/root/GameState")
	_cfg = GameData.load_data("cellar")["BED"]
	var hand := SystemFont.new()
	hand.font_names = PackedStringArray(["Segoe Print", "Ink Free", "Bradley Hand", "Marker Felt", "Comic Sans MS", "sans-serif"])
	hand.font_weight = 700
	_font = hand
	var tw := SystemFont.new()
	tw.font_names = PackedStringArray(["Courier New", "Courier", "Consolas", "monospace"])
	tw.font_weight = 700
	_type_font = tw
	_layer = CanvasLayer.new()
	_layer.layer = 40
	add_child(_layer)
	_build_model()
	var it := InteractableScript.new()
	it.prompt_text = "Prześpij się"
	it.max_distance = max_distance
	it.position = bed_centre + Vector3(0, 0.3, 0)
	it.add_box(Vector3(1.9, 0.6, 0.9))
	it.process_mode = Node.PROCESS_MODE_PAUSABLE
	add_child(it)
	it.used.connect(open)

func _mat(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = 1.0
	return m

# Two pallets, a thin stained mattress, a rough blanket and a flat pillow (bed.js buildBed).
func _build_model() -> void:
	var g := Node3D.new()
	g.name = "BedModel"
	g.position = bed_centre
	add_child(g)
	if get_parent().has_node("Look/bed"):
		return  # the place brings its own painted bed (tools/bake_cellar_props.py)
	var wood := _mat(Palette.WOOD)
	var mattress := _mat(Palette.PAPER)
	var blanket := _mat(Palette.GUARD_GREEN)
	var pillow := _mat(Palette.TEXT_PAPER)
	for px in [-0.48, 0.48]:
		for rz in [-0.36, 0.0, 0.36]:
			_box(g, Vector3(0.9, 0.08, 0.08), Vector3(px, 0.04, rz), wood)
		for i in 4:
			_box(g, Vector3(0.2, 0.03, 0.86), Vector3(px - 0.33 + i * 0.22, 0.095, 0), wood)
	_box(g, Vector3(1.8, 0.14, 0.8), Vector3(0, 0.19, 0), mattress)
	_box(g, Vector3(0.35, 0.005, 0.3), Vector3(-0.3, 0.262, 0.12), wood, 0.4)  # stains
	_box(g, Vector3(0.22, 0.005, 0.18), Vector3(0.45, 0.262, -0.2), wood, -0.3)
	_box(g, Vector3(0.86, 0.06, 0.78), Vector3(0.45, 0.28, 0), blanket, 0.03)
	_box(g, Vector3(0.3, 0.05, 0.7), Vector3(0, 0.27, 0), blanket, 0.05)
	_box(g, Vector3(0.4, 0.1, 0.3), Vector3(-0.65, 0.3, 0), pillow, 0.1)

func _box(parent: Node3D, size: Vector3, pos: Vector3, m: Material, ry := 0.0) -> void:
	var mi := MeshInstance3D.new()
	var bm := BoxMesh.new()
	bm.size = size
	mi.mesh = bm
	mi.material_override = m
	mi.position = pos
	mi.rotation.y = ry
	parent.add_child(mi)

func _input(event: InputEvent) -> void:
	if not is_open and not busy:
		return
	if event is InputEventKey and (event as InputEventKey).pressed and (event as InputEventKey).physical_keycode == KEY_ESCAPE:
		if is_open and not busy:
			close()
		get_viewport().set_input_as_handled()  # Esc must not also open the pause menu

func open() -> void:
	if is_open or busy:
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
	sheet.rnd_seed = 17
	centre.add_child(sheet)
	var box := VBoxContainer.new()
	box.custom_minimum_size = Vector2(440, 0)
	box.add_theme_constant_override("separation", 6)
	sheet.add_child(box)
	box.add_child(_label("ŚPIJ", 30, Palette.RUST, _font))
	var m := float(_gs.state["minutes"])
	box.add_child(_label("Jest %s, %s" % [Clock.time_text(m), Clock.date_text(int(_gs.state["day"]))], 18, Palette.PANEL_DARK, _type_font))
	var scrap: Dictionary = GameData.load_data("menu")["MENU"]["scrap"]
	var opts := [["Do rana (%02d:00)" % int(_cfg["morningHour"]), "morning", "paper"],
		["Do wieczora (%02d:00)" % int(_cfg["eveningHour"]), "evening", "card"],
		["%d godziny" % int(float(_cfg["shortMinutes"]) / 60.0), "short", "paper"]]
	var n := 3
	for o in opts:
		var b := MenuScrap.new()
		b.setup(o[0], scrap, o[2], n, _font, Palette.PANEL_DARK)
		b.pressed.connect(sleep.bind(o[1]))
		box.add_child(b)
		n += 2
	var c := MenuScrap.new()
	c.setup("Wstań (Esc)", scrap, "paper", 9, _font, Palette.PANEL_DARK)
	c.pressed.connect(close)
	box.add_child(c)

func close() -> void:
	if not is_open:
		return
	is_open = false
	if _root != null:
		_root.queue_free()
		_root = null
	if not busy:
		_release()

func _release() -> void:
	var hud := _hud()
	if hud != null:
		hud.visible = _was_hud_visible
	get_tree().paused = false
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

# The actual effect of a sleep: clock forward (new day past midnight), long sleep = less Heat, wake-up note. (Public for the test.)
func apply(key: String) -> String:
	var minutes := plan_minutes(_gs, key, _cfg)
	var day_before := int(_gs.state["day"])
	var clock := get_node_or_null("/root/WorldClock")
	if clock != null:
		clock.add_minutes(minutes)  # also refreshes the tape in the corner
	else:
		Clock.advance(_gs, minutes)
	if minutes >= float(_cfg["coolMinMinutes"]) and int(_gs.state["day"]) == day_before:  # past midnight the clock already cooled (#435)
		var cool := float(GameData.load_data("cellar")["HEAT"]["dailyCooldown"])
		_gs.state["heat"] = clampf(float(_gs.state["heat"]) - cool, 0.0, 100.0)  # a night's rest: the neighbours forget a little
	_gs.save_game()
	last_text = "Obudziłeś się o %s · %s" % [Clock.time_text(float(_gs.state["minutes"])), Clock.date_text(int(_gs.state["day"]))]
	return last_text

func sleep(key: String) -> void:
	if busy:
		return
	busy = true
	if _root != null:
		_root.queue_free()
		_root = null
	is_open = false
	if DisplayServer.get_name() == "headless":  # no fade to wait for in tests
		apply(key)
		busy = false
		_release()
		return
	_fade = ColorRect.new()
	_fade.color = Color.BLACK
	_fade.modulate.a = 0.0
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_STOP
	_layer.add_child(_fade)
	_fade_label = _label("", 24, Palette.TEXT_PAPER, _type_font)
	_fade_label.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_fade_label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_fade.add_child(_fade_label)
	var fs := float(_cfg["fadeSeconds"])
	var tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(_fade, "modulate:a", 1.0, fs)
	await tw.finished
	_fade_label.text = apply(key)
	await get_tree().create_timer(float(_cfg["noteSeconds"])).timeout
	_release()
	busy = false
	var tw2 := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw2.tween_property(_fade, "modulate:a", 0.0, fs)
	await tw2.finished
	if _fade != null:
		_fade.queue_free()
		_fade = null

func _exit_tree() -> void:
	if is_open:
		close()

func _hud() -> CanvasLayer:
	var scene := get_tree().current_scene
	return scene.find_child("InteractHud", true, false) as CanvasLayer if scene != null else null

func _label(text: String, size: int, ink: Color, font: Font) -> Label:
	var l := Label.new()
	l.text = text
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.add_theme_font_override("font", font)
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", ink)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l
