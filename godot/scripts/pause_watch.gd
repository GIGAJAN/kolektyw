# The pause (#675): you raise your arm and look at your watch; what you can do is written round it, one line lit at a time. No
# sheet, no buttons: words in the game's own pixels (hud_pixel.gd) beside the thing. Mouse, arrows + Enter; Esc is menu.gd's.
# What the choices do, and whether the world stands still, is decided by menu.gd. Numbers: data/wristwatch.json.
extends Node

const View := preload("res://scripts/wristwatch_view.gd")
const HudPixel := preload("res://scripts/hud_pixel.gd")
const HUD_LAYERS := [2, 4]     # what stands on the screen in play sits on these layers

signal picked(id: String)

var view: View
var focused := ""
var words: Words
var choices: Array = []        # [{id, text}] from top to bottom
var _gs: Node
var _hud: Array[CanvasLayer] = []

# The lines and the pointer, on whole pixels of the picture.
class Words extends HudPixel:
	var owner_: Node
	var lines := {}            # id -> Label
	var mark: Control
	var dot: Control
	func _lay_out() -> void:
		owner_._lay_out()

func setup(list: Array) -> void:
	choices = list

func _ready() -> void:
	_gs = get_node("/root/GameState")
	view = View.new()
	add_child(view)
	words = Words.new()
	words.owner_ = self
	words.layer = 51           # over the menu's own layer, where the arm is
	add_child(words)
	for c: Dictionary in choices:
		words.lines[c["id"]] = words.words(Palette.TEXT_PAPER, true)
	words.mark = _pixels(PackedStringArray(["##....", "####..", "######", "####..", "##...."]), Palette.WARNING_RED)
	words.dot = _pixels(PackedStringArray([".#.", "###", ".#."]), Palette.TEXT_PAPER)
	words.dot.visible = false
	_hide_hud()
	_show_time()
	view.raise(true)
	focus(choices[0]["id"])

func _exit_tree() -> void:
	for l in _hud:
		if is_instance_valid(l):
			l.visible = true

# The bag, the bars and the clock strip go while you look at the watch; whoever is hidden already stays so.
func _hide_hud() -> void:
	for l: CanvasLayer in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if l.visible and l.layer >= HUD_LAYERS[0] and l.layer <= HUD_LAYERS[1] and not is_ancestor_of(l):
			l.visible = false
			_hud.append(l)

# Away while the fuse cabinet is in front of you.
func put_away(away: bool) -> void:
	view.raise(not away, true)
	set_process_input(not away)
	set_process(not away)
	words.visible = not away
	if not away:
		_show_time()

func _process(_delta: float) -> void:
	_show_time()
	var on: bool = view.k >= float(view.cfg["words"]["showAt"])
	if on != words.visible:
		words.visible = on

func _show_time() -> void:
	var m := float(_gs.state["minutes"])
	view.watch.show_time(m)
	view.watch.show_second(fposmod(m, 1.0) * 60.0)

# ---- the words ----

func _lay_out() -> void:
	if view == null or view.watch == null or not view.is_node_ready() or words.mark == null:
		return
	var pic := Vector2(words.pic)
	var w: Dictionary = view.cfg["words"]
	var o: Vector2 = view.on_screen(view.watch.dial()) * pic
	var r := (view.on_screen(view.watch.rim(0.0)) * pic).distance_to(o) + float(w["gap"]) * pic.y
	var n := choices.size()
	for i in n:
		var id: String = choices[i]["id"]
		var l: Label = words.lines[id]
		var a := lerpf(-1.0, 1.0, float(i) / maxi(1, n - 1)) * float(w["spread"]) * PI * 0.5 * 1.6
		var at := o + Vector2(cos(a), sin(a)) * r
		words.put(l, choices[i]["text"], at.x + 12.0, at.y - 14.0, -1)
		l.position.x = minf(l.position.x, floorf(pic.x * 0.985 - l.size.x))
	_mark()

func _mark() -> void:
	for id: String in words.lines:
		words.lines[id].add_theme_color_override("font_color", Palette.TEXT_PAPER if id == focused else Palette.PAPER.lerp(Palette.PANEL_DARK, float(view.cfg["words"]["dim"])))
	if words.lines.has(focused):
		var l: Label = words.lines[focused]
		words.mark.position = l.position + Vector2(-14.0, floorf(l.size.y * 0.5) - 5.0)

# A few hard pixels with a dark rim, two units each.
func _pixels(rows: PackedStringArray, c: Color) -> Control:
	var n := Control.new()
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	n.draw.connect(func() -> void:
		for rim: bool in [true, false]:
			for y in rows.size():
				for x in rows[y].length():
					if rows[y][x] == "#":
						n.draw_rect(Rect2(x * 2 - (1 if rim else 0), y * 2 - (1 if rim else 0), 4 if rim else 2, 4 if rim else 2), Palette.NEAR_BLACK if rim else c))
	words.add_child(n)
	return n

func rect_of(id: String) -> Rect2:   # on the screen, with some room to miss
	var l: Label = words.lines[id]
	var r := Rect2(l.position, l.size).grow_individual(16, 2, 8, 2)
	return Rect2(r.position * words.scale, r.size * words.scale)

# ---- choosing ----

func focus(id: String) -> void:
	focused = id
	_lay_out()

func activate(id: String) -> void:
	picked.emit(id)

func _input(event: InputEvent) -> void:
	if event is InputEventMouse:
		var p := (event as InputEventMouse).position
		var over := ""
		for c: Dictionary in choices:
			if rect_of(c["id"]).has_point(p):
				over = c["id"]
		if event is InputEventMouseMotion:
			words.dot.visible = true
			words.dot.position = words.units(p) - Vector2(3, 3)
			view.pointer = p / view.get_viewport_rect().size
		if over != "" and over != focused:
			focus(over)
		var click := event as InputEventMouseButton
		if click != null and click.pressed and click.button_index == MOUSE_BUTTON_LEFT and over != "" and words.visible:
			get_viewport().set_input_as_handled()
			activate(over)
		return
	if not event is InputEventKey or not event.is_pressed():
		return
	var step := int(event.is_action_pressed("ui_down", true) or event.is_action_pressed("ui_right", true)) - int(event.is_action_pressed("ui_up", true) or event.is_action_pressed("ui_left", true))
	if step != 0:
		words.dot.visible = false
		var i := 0
		while choices[i]["id"] != focused:
			i += 1
		focus(choices[posmod(i + step, choices.size())]["id"])
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("ui_accept") and not event.is_echo():
		get_viewport().set_input_as_handled()
		activate(focused)
