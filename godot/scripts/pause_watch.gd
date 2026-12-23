# The pause (#675): you raise your arm and look at your watch; what you can do is written in marker on the back of your hand. No
# sheet, no buttons: ink in the game's own pixels (hud_pixel.gd), a red mark at the chosen line. Mouse, arrows + Enter; Esc is menu.gd's.
# The date stands under the watch (#952). What the choices do, and whether the world stands still, is decided by menu.gd. Numbers: data/wristwatch.json.
extends Node

const View := preload("res://scripts/wristwatch_view.gd")
const HudPixel := preload("res://scripts/hud_pixel.gd")
const WorldClock := preload("res://scripts/world_clock.gd")
const GRIME := Vector2i(7, 1)  # how far the dirt goes past a line of words
const HUD_LAYERS := [2, 4]     # what stands on the screen in play sits on these layers

signal picked(id: String)

var view: View
var focused := ""
var words: Words
var choices: Array = []        # [{id, text}] from top to bottom
var note_text := ""            # the short line under them while the world goes on
var _second := 0.0
var _gs: Node
var _hud: Array[CanvasLayer] = []

# The lines and the pointer, on whole pixels of the picture.
class Words extends HudPixel:
	var owner_: Node
	var lines := {}            # id -> Label
	var note: Label
	var date: Label
	var grime := {}            # Label -> the smear under it
	func ink(heading: bool) -> Label:
		var g := Sprite2D.new()
		g.centered = false
		g.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		add_child(g)           # before the words, so it lies under them
		var l := words(Palette.NEAR_BLACK, heading)
		l.add_theme_constant_override("outline_size", 0)
		l.add_theme_constant_override("shadow_outline_size", 0)
		l.add_theme_constant_override("shadow_offset_x", 1)
		l.add_theme_constant_override("shadow_offset_y", 0)
		grime[l] = g
		return l
	var mark: Control
	var under: Control         # the red line under the chosen words
	var dot: Control
	func _lay_out() -> void:
		owner_._lay_out()

func setup(list: Array, note := "") -> void:
	choices = list
	note_text = note

# With a room open nobody else stops: the note under the choices says so.
func world_goes_on(on: bool) -> void:
	words.note.visible = on
	words.grime[words.note].visible = on

func _ready() -> void:
	_gs = get_node("/root/GameState")
	view = View.new()
	add_child(view)
	words = Words.new()
	words.owner_ = self
	words.layer = 51           # over the menu's own layer, where the arm is
	add_child(words)
	for c: Dictionary in choices:
		words.lines[c["id"]] = words.ink(true)
	words.note = words.ink(false)
	words.date = words.words(Palette.PAPER)   # off the skin, on whatever is behind the arm: pale with the hard edge
	world_goes_on(false)
	words.mark = _pixels(PackedStringArray(["##....", "####..", "######", "####..", "##...."]), Palette.WARNING_RED)
	words.under = _pencil()
	words.dot = _pixels(PackedStringArray([".#.", "###", ".#."]), Palette.TEXT_PAPER)
	words.dot.visible = false
	_hide_hud()
	_second = fposmod(float(_gs.state["minutes"]), 1.0) * 60.0
	_show_time()
	view.raise(true)
	focus(choices[0]["id"])

func _exit_tree() -> void:
	for l in _hud:
		if is_instance_valid(l):
			l.visible = true

# The bag and the bars go while you look at the watch; whoever is hidden already stays so.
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

func _process(delta: float) -> void:
	if not get_tree().paused:
		_second += delta   # a real second, although a minute of the game is shorter: a whirling hand reads as broken
	_show_time()
	var on: bool = view.k >= float(view.cfg["words"]["showAt"])
	if on != words.visible:
		words.visible = on
	# The ink rides on the skin while you breathe, by whole pixels
	var moved := (view.on_screen(view.watch.dial(), true) - view.on_screen(view.watch.dial())) * Vector2(words.pic)
	words.offset = moved.round() * words.scale

func _show_time() -> void:
	view.show_time(float(_gs.state["minutes"]))
	view.watch.show_second(_second)
	var date := WorldClock.date_text(int(_gs.state["day"]))
	if date != words.date.text:
		_write_date(date)

# ---- the words ----

# Each line stands where data/wristwatch.json `words` says: right and down of the middle of the dial, in heights of the picture,
# so it lies on the skin in every window (test/pause_watch_test.gd measures that).
func _lay_out() -> void:
	if view == null or view.watch == null or not view.is_node_ready() or words.mark == null:
		return
	var w: Dictionary = view.cfg["words"]
	for i in choices.size():
		_write(words.lines[choices[i]["id"]], choices[i]["text"], w["rows"][i])
	_write(words.note, note_text, w["note"])
	_write_date(WorldClock.date_text(int(_gs.state["day"])))
	_mark()

# Its middle stands `date` right and down of the middle of the dial, in heights of the picture, like the other lines.
func _write_date(text: String) -> void:
	if view == null or view.watch == null or words.mark == null:
		return
	var row: Array = view.cfg["words"]["date"]
	var at: Vector2 = view.on_screen(view.watch.dial()) * Vector2(words.pic) + Vector2(row[0], row[1]) * words.pic.y
	words.put(words.date, text, at.x, at.y)

func _write(l: Label, text: String, row: Array) -> void:
	var at: Vector2 = view.on_screen(view.watch.dial()) * Vector2(words.pic) + Vector2(row[0], row[1]) * words.pic.y
	words.put(l, text, at.x, at.y, -1)
	var g: Sprite2D = words.grime[l]
	if g.texture == null or Vector2i(g.texture.get_size()) != Vector2i(l.size) + GRIME * 2:
		g.texture = _smear(Vector2i(l.size) + GRIME * 2, absi(text.hash()))
	g.position = l.position - Vector2(GRIME)

# Marker ink on skin: a chosen line was gone over twice (a second stroke one pixel beside the first) and
# underlined in red pencil, the others are rubbed a little pale.
func _mark() -> void:
	var w: Dictionary = view.cfg["words"]
	for l: Label in words.grime:
		var on: bool = l == words.lines.get(focused)
		l.add_theme_color_override("font_color", Palette.NEAR_BLACK if on else Palette.NEAR_BLACK.lerp(Palette.EYE_CREASE, 0.0 if l == words.note else float(w["dim"])))
		l.add_theme_color_override("font_shadow_color", Color(Palette.NEAR_BLACK, 1.0 if on else 0.0))
	if words.lines.has(focused):
		var l: Label = words.lines[focused]
		words.mark.position = l.position + Vector2(-15.0, floorf(l.size.y * 0.5) - 5.0)
		words.under.position = l.position + Vector2(0.0, l.size.y - 6.0)
		words.under.set_meta("long", int(l.size.x))
		words.under.queue_redraw()

# Where the hand is never washed the ink has run into the dirt: a ragged smear of hard pixels, thickest along the line.
func _smear(size: Vector2i, rnd_seed: int) -> ImageTexture:
	var n := FastNoiseLite.new()
	n.seed = rnd_seed
	n.frequency = 0.07
	var strong := float(view.cfg["words"]["grime"])
	var img := Image.create_empty(size.x, size.y, false, Image.FORMAT_RGBA8)
	for y in size.y:
		for x in size.x:
			var out := Vector2(maxf(0.0, absf(x - size.x * 0.5) - size.x * 0.5 + 14.0) / 14.0, absf(y - size.y * 0.53) / (size.y * 0.5))
			var v := 0.62 - out.length() * 0.75 + n.get_noise_2d(x * 0.55, y) * 0.9 + (0.1 if (x + y) % 2 == 0 else 0.0)
			if v > 0.0:
				img.set_pixel(x, y, Color(Palette.SOOT, strong * (1.0 if v > 0.34 else 0.55)))
	return ImageTexture.create_from_image(img)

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

# A line drawn quickly by hand: it wanders by a pixel, skips over the wrinkles and ends in a hook.
func _pencil() -> Control:
	var n := Control.new()
	n.mouse_filter = Control.MOUSE_FILTER_IGNORE
	n.draw.connect(func() -> void:
		var rng := RandomNumberGenerator.new()
		rng.seed = 675
		var y := 0
		for x in range(0, int(n.get_meta("long", 0)), 2):
			if rng.randf() < 0.12:
				y = clampi(y + rng.randi_range(-1, 1), -1, 1)
			if rng.randf() > 0.07:
				n.draw_rect(Rect2(x, y, 2, 2), Palette.EYE_VEIN_DARK if rng.randf() < 0.25 else Palette.EYE_VEIN))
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
