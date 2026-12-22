# Rubbing the handcuffs through on a sharp edge (#241 stage 2). NOT a pause: the raid goes on around you. A marker runs along
# a bar once a beat; press A and D in turn while it is in the marked window. A good stroke counts, a press off the beat or the
# same key twice takes one back, and EVERY stroke is loud. `strokes` good ones and the cuffs give way. Walking forward / back,
# Esc or E again stops and the progress is lost. Numbers: data/cuffing.json RUB. Test drives press() / step() by hand.
extends CanvasLayer

signal stroke(good: bool)
signal opened
signal stopped

const GameData := preload("res://scripts/game_data.gd")
const ControlsScript := preload("res://scripts/controls.gd")
const HudTape := preload("res://scripts/hud_tape.gd")
const WirePickScript := preload("res://scripts/wire_pick.gd")

const LEFT := -1
const RIGHT := 1
const BOARD := Vector2(340.0, 130.0)
const BAR := Rect2(20.0, 30.0, 300.0, 34.0)

var cfg: Dictionary
var time := 0.0        # seconds since the start; the marker is at the middle of the bar on every beat
var progress := 0      # good strokes so far
var last_side := 0
var done := false
var _used_beat := -1   # one good stroke a beat: no rattling A D inside one window
var _flash := 0.0
var _last_good := false
var _e_down := false   # E pressed again: we stop when it comes UP, so the interactor does not start us again at once
var _rasp: AudioStreamPlayer
var _board: Control

func _init() -> void:
	cfg = GameData.load_data("cuffing")["RUB"]

func _ready() -> void:
	layer = 4
	_rasp = AudioStreamPlayer.new()
	_rasp.stream = make_rasp()
	_rasp.volume_db = linear_to_db(float(cfg["raspVolume"]))
	add_child(_rasp)
	_build_screen()

func beat() -> float:
	return float(cfg["beatSeconds"])

# 0..1 along the bar.
func marker() -> float:
	return fposmod(time, beat()) / beat()

func on_beat() -> bool:
	return absf(marker() - 0.5) * beat() <= float(cfg["windowSeconds"]) * 0.5

func step(dt: float) -> void:
	if done or dt <= 0.0:
		return
	time += dt
	_flash = maxf(0.0, _flash - dt)

func press(side: int) -> void:
	if done:
		return
	var now := int(floor(time / beat()))
	var good := on_beat() and side != last_side and now != _used_beat
	last_side = side
	if good:
		_used_beat = now
		progress += 1
	else:
		progress = maxi(0, progress - int(cfg["missPenalty"]))
	_last_good = good
	_flash = 0.18
	_rasp.pitch_scale = randf_range(0.93, 1.07) * (1.0 if good else 0.82)
	_rasp.play()
	stroke.emit(good)
	if progress >= int(cfg["strokes"]):
		done = true
		opened.emit()

func stop() -> void:
	if done:
		return
	done = true
	progress = 0
	stopped.emit()

func close() -> void:
	done = true
	queue_free()

func _input(event: InputEvent) -> void:
	if done or not event is InputEventKey:
		return
	var k := event as InputEventKey
	if k.is_action("interact"):
		if k.pressed and not k.echo:
			_e_down = true
		elif not k.pressed and _e_down:
			stop()
		return
	if not k.pressed or k.echo:
		return
	if k.physical_keycode == KEY_ESCAPE:
		get_viewport().set_input_as_handled()   # Esc must not also open the pause menu
		stop()
	elif k.is_action("move_left"):
		press(LEFT)
	elif k.is_action("move_right"):
		press(RIGHT)

func _process(delta: float) -> void:
	if done:
		return
	if DisplayServer.get_name() != "headless" and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		stop()
		return
	if Input.is_action_pressed("move_forward") or Input.is_action_pressed("move_back"):
		stop()
		return
	step(minf(delta, 0.05))
	if _board != null:
		_board.queue_redraw()

# ---- screen -----------------------------------------------------------------------------------------------------

func _build_screen() -> void:
	if DisplayServer.get_name() == "headless":
		return
	var root := Control.new()
	root.set_anchors_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(root)
	var box := CenterContainer.new()   # the lower middle, like the wire pick: the yard stays in view
	box.anchor_right = 1.0
	box.anchor_top = 0.45
	box.anchor_bottom = 0.92
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(box)
	var sheet := RaggedUI.paper_sheet(43)
	box.add_child(sheet)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	sheet.add_child(col)
	col.add_child(RaggedUI.tape_label("KAJDANKI", 9, 20, HudTape.marker_font()))
	_board = Control.new()
	_board.custom_minimum_size = BOARD
	_board.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_board.draw.connect(_draw_board)
	col.add_child(_board)
	var keys := [ControlsScript.label("move_left"), ControlsScript.label("move_right")]
	for text in ["[%s] i [%s] na zmianę, w rytm." % keys, "Krok do przodu albo [%s]: przestań" % ControlsScript.label("interact")]:
		var l := Label.new()
		l.text = text
		l.add_theme_font_override("font", HudTape.marker_font())
		l.add_theme_font_size_override("font_size", 14)
		l.add_theme_color_override("font_color", Palette.FOG_CELLAR)
		col.add_child(l)

# The bar on a dark board: the marked window in the middle, the running marker, and a scratch for every good stroke.
func _draw_board() -> void:
	var b := _board
	b.draw_rect(Rect2(Vector2.ZERO, BOARD), Palette.PANEL_DARK)
	b.draw_rect(BAR, Palette.NEAR_BLACK)
	var w := BAR.size.x * float(cfg["windowSeconds"]) / beat()
	var win := Rect2(BAR.position.x + (BAR.size.x - w) * 0.5, BAR.position.y, w, BAR.size.y)
	b.draw_rect(win, Palette.RUST if _flash <= 0.0 else (Palette.RUST_BRIGHT if _last_good else Palette.WARNING_RED))
	for s in [[12, 6, 30, 2], [80, 26, 9, 3], [190, 9, 44, 2], [262, 22, 14, 4], [130, 3, 5, 9]]:   # grime and scratches
		b.draw_rect(Rect2(BAR.position + Vector2(s[0], s[1]), Vector2(s[2], s[3])), Palette.CONCRETE_DARK)
	b.draw_polyline(PackedVector2Array([BAR.position, BAR.position + Vector2(BAR.size.x, -2), BAR.end, BAR.position + Vector2(2, BAR.size.y + 1), BAR.position]), Palette.TEXT_PAPER, 2.0)
	var x := BAR.position.x + BAR.size.x * marker()
	b.draw_line(Vector2(x, BAR.position.y - 8.0), Vector2(x + 2.0, BAR.end.y + 8.0), Palette.TEXT_PAPER, 4.0)
	var font := HudTape.marker_font()
	for i in 2:   # the key to press next is the bright one
		var side := LEFT if i == 0 else RIGHT
		var label := ControlsScript.label("move_left" if i == 0 else "move_right")
		var next := last_side != side
		b.draw_string(font, Vector2(20.0 if i == 0 else 298.0, 96.0), label, HORIZONTAL_ALIGNMENT_LEFT, -1, 30,
			Palette.TEXT_PAPER if next else Palette.CONCRETE_DARK)
	var n := int(cfg["strokes"])
	for i in n:
		var at := Vector2(64.0 + 18.0 * i, 110.0)
		var col := Palette.WARNING_RED if i < progress else Palette.CONCRETE_DARK
		b.draw_line(at + Vector2(0, (i % 3) - 1), at + Vector2(7, -17 + (i % 2) * 2), col, 3.0)

# ---- sounds, made in code ---------------------------------------------------------------------------------------

# A short dry metal rasp: hiss chopped into grains (the teeth of the torn sheet), a little ring under it.
static func make_rasp() -> AudioStreamWAV:
	var rate := 22050
	var length := 0.2
	var n := int(length * rate)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = 241
	var lp := 0.0
	for i in n:
		var t := float(i) / float(rate)
		var noise := rng.randf() * 2.0 - 1.0
		lp += 0.45 * (noise - lp)
		var teeth := pow(absf(sin(PI * t * 95.0)), 3.0)
		var env := minf(1.0, t / 0.012) * minf(1.0, (length - t) / 0.06)
		var v := ((noise - lp) * 0.8 + sin(TAU * 2900.0 * t) * 0.12) * (0.2 + 0.8 * teeth) * env
		data.encode_s16(i * 2, int(clampf(v * 0.85, -1.0, 1.0) * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	return w

# The cuffs drop: the same latch and two clanks as with the wire.
func play_open(parent: Node) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = WirePickScript.make_tick(1300.0, 0.45, [0.0, 0.16, 0.24])
	p.volume_db = linear_to_db(float((GameData.load_data("cuffing")["PICK"] as Dictionary)["openVolume"]))
	parent.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
