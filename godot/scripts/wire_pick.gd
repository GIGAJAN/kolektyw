# Picking the handcuffs with a bit of wire (#241 stage 1). NOT a pause: the raid goes on around you, only your head stops
# turning. Move the mouse slowly left / right to find the hidden sweet spot; on it a quiet click and the view trembles; keep
# there for holdSeconds and the cuffs drop off. Move too fast and the wire snaps. Makes no noise for guards.
# Same hand-made paper look as strip_minigame.gd. Numbers: data/cuffing.json PICK. Test drives move() / step() by hand.
extends CanvasLayer

signal opened
signal broke
signal stopped   # walked away, pressed the key again or Esc: the wire is kept

const GameData := preload("res://scripts/game_data.gd")
const HudTape := preload("res://scripts/hud_tape.gd")

const BOARD := Vector2(340.0, 150.0)
const MOVE_ACTIONS := ["move_forward", "move_back", "move_left", "move_right"]

var cfg: Dictionary
var camera: Camera3D
var pos := 0.5        # where the wire is in the lock, 0..1
var target := 0.0     # the sweet spot
var travel := 900.0   # mouse pixels for the whole way
var speed := 0.0      # smoothed mouse speed, pixels a second
var strain := 0.0     # seconds of being too rough
var held := 0.0       # seconds on the sweet spot
var clicks := 0
var done := false
var _moved := 0.0
var _inside := false
var _health: Node   # the player's: hurt arms make the sweet spot narrower (#766)
var _click: AudioStreamPlayer
var _board: Control
var _root: Control

func _init() -> void:
	cfg = GameData.load_data("cuffing")["PICK"]
	travel = float(cfg["travelPx"])
	var away := float(cfg["startAwayFrom"])
	var half := float(cfg["sweetWidth"]) * 0.5
	var side := randf_range(half, 0.5 - away)
	target = side if randf() < 0.5 else 1.0 - side

func _ready() -> void:
	layer = 4
	var n := get_parent()
	while n != null and _health == null:
		_health = n.get_node_or_null("Health")
		n = n.get_parent()
	_click = AudioStreamPlayer.new()
	_click.stream = make_tick(1900.0, 0.05)
	_click.volume_db = linear_to_db(float(cfg["clickVolume"]))
	add_child(_click)
	_build_screen()

# The sweet spot's width as a share of the whole travel.
func sweet_width() -> float:
	var arms := 1.0 if _health == null else float(_health.pick_width_factor())
	return float(cfg["sweetWidth"]) * arms

func in_sweet_spot() -> bool:
	return absf(pos - target) <= sweet_width() * 0.5

# The mouse moved `px` pixels sideways.
func move(px: float) -> void:
	if done:
		return
	_moved += absf(px)
	pos = clampf(pos + px / travel, 0.0, 1.0)

func step(dt: float) -> void:
	if done or dt <= 0.0:
		return
	speed = lerpf(speed, _moved / dt, 1.0 - exp(-dt / float(cfg["smoothSeconds"])))
	_moved = 0.0
	var rough := speed > float(cfg["maxSpeedPx"])
	strain = strain + dt if rough else maxf(0.0, strain - dt)
	if strain >= float(cfg["breakSeconds"]):
		done = true
		broke.emit()
		return
	var now := in_sweet_spot()
	if now and not _inside:
		clicks += 1
		_click.play()
	_inside = now
	held = (held + dt if not rough else held) if now else 0.0
	_tremble(now)
	if held >= float(cfg["holdSeconds"]):
		done = true
		opened.emit()

func close() -> void:
	done = true
	_tremble(false)
	queue_free()

func _exit_tree() -> void:
	_tremble(false)

# A slight shake of the view while the wire sits right.
func _tremble(on: bool) -> void:
	var a := float(cfg["trembleM"]) if on else 0.0
	if camera != null and is_instance_valid(camera):
		camera.h_offset = randf_range(-a, a)
		camera.v_offset = randf_range(-a, a)
	if _root != null:
		_root.position = Vector2(randf_range(-a, a), randf_range(-a, a)) * 450.0

func _input(event: InputEvent) -> void:
	if done:
		return
	if event is InputEventMouseMotion:
		# the menu's mouse speed setting counts here too
		move((event as InputEventMouseMotion).relative.x * float(Engine.get_meta("mouse_mult", 1.0)))
	elif event is InputEventKey and (event as InputEventKey).pressed and not (event as InputEventKey).echo:
		var k := event as InputEventKey
		if k.physical_keycode == KEY_ESCAPE or k.is_action_pressed("pick_cuffs"):
			get_viewport().set_input_as_handled()   # Esc must not also open the pause menu
			stopped.emit()

func _process(delta: float) -> void:
	if done:
		return
	if DisplayServer.get_name() != "headless" and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
		stopped.emit()
		return
	for a in MOVE_ACTIONS:
		if Input.is_action_pressed(a):
			stopped.emit()
			return
	step(minf(delta, 0.05))
	if _board != null:
		_board.queue_redraw()

# ---- screen -----------------------------------------------------------------------------------------------------

func _build_screen() -> void:
	if DisplayServer.get_name() == "headless":
		return
	_root = Control.new()
	_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	var box := CenterContainer.new()   # the lower middle: the crosshair and the yard stay in view
	box.anchor_right = 1.0
	box.anchor_top = 0.45
	box.anchor_bottom = 0.92
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_root.add_child(box)
	var sheet := RaggedUI.paper_sheet(41)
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
	for text in ["Ruszaj myszą powoli. Jak kliknie, nie ruszaj.", "Krok albo [%s]: przestań" % preload("res://scripts/controls.gd").label("pick_cuffs")]:
		var l := Label.new()
		l.text = text
		l.add_theme_font_override("font", HudTape.marker_font())
		l.add_theme_font_size_override("font_size", 14)
		l.add_theme_color_override("font_color", Palette.FOG_CELLAR)
		col.add_child(l)

# The lock of one cuff, seen close: a worn grey steel block with a keyhole, the bent wire in it.
func _draw_board() -> void:
	var b := _board
	b.draw_rect(Rect2(Vector2.ZERO, BOARD), Palette.PANEL_DARK)
	var c := Vector2(BOARD.x * 0.5, 62.0)
	# the ring the lock sits on, and the chain going off to the other wrist
	b.draw_arc(c + Vector2(-78, 22), 46.0, 0.0, TAU, 20, Palette.CONCRETE_DARK, 15.0)
	for i in 3:
		b.draw_arc(c + Vector2(78 + i * 24, 4 + (i % 2) * 4), 13.0, 0.0, TAU, 10, Palette.CONCRETE_DARK, 5.0)
	var lock := PackedVector2Array([c + Vector2(-58, -36), c + Vector2(52, -40), c + Vector2(60, 30), c + Vector2(-52, 36)])
	b.draw_colored_polygon(lock, Palette.GUARD_CUFF_STEEL)
	lock.append(lock[0])
	b.draw_polyline(lock, Palette.NEAR_BLACK, 2.0)
	for s in [[-44, -24, 16, 3], [18, 14, 26, 2], [-30, 22, 9, 4], [30, -30, 6, 6], [-50, 6, 3, 12]]:   # grime and scratches
		b.draw_rect(Rect2(c + Vector2(s[0], s[1]), Vector2(s[2], s[3])), Palette.CONCRETE_DARK)
	b.draw_circle(c + Vector2(0, -5), 10.0, Palette.NEAR_BLACK)
	b.draw_rect(Rect2(c + Vector2(-4, -2), Vector2(8, 20)), Palette.NEAR_BLACK)
	# the wire: its tail swings with the mouse, the tip stays in the hole
	var a := deg_to_rad(lerpf(-62.0, 62.0, pos))
	var tip := c + Vector2(0, -3)
	var elbow := tip + Vector2(sin(a), cos(a)) * 50.0
	var tail := elbow + Vector2(sin(a) * 1.7, cos(a) * 0.55) * 26.0
	var col := Palette.WARNING_RED if strain > 0.0 else Palette.TEXT_PAPER
	b.draw_polyline(PackedVector2Array([tip, elbow, tail]), Palette.NEAR_BLACK, 5.0)
	b.draw_polyline(PackedVector2Array([tip, elbow, tail]), col, 2.5)
	# holding right: a marker line creeps along the bottom
	if held > 0.0:
		var x := 20.0 + (BOARD.x - 40.0) * clampf(held / float(cfg["holdSeconds"]), 0.0, 1.0)
		b.draw_polyline(PackedVector2Array([Vector2(20, 140), Vector2((20 + x) * 0.5, 138), Vector2(x, 141)]), Palette.WARNING_RED, 3.0)

# ---- sounds, made in code ---------------------------------------------------------------------------------------

# A short dry metal tick: a burst of hiss with a ring at `hz`.
static func make_tick(hz: float, length: float, hits: Array = [0.0]) -> AudioStreamWAV:
	var rate := 22050
	var n := int(length * rate)
	var data := PackedByteArray()
	data.resize(n * 2)
	var rng := RandomNumberGenerator.new()
	rng.seed = int(hz)
	var lp := 0.0
	for i in n:
		var t := float(i) / float(rate)
		var noise := rng.randf() * 2.0 - 1.0
		lp += 0.5 * (noise - lp)
		var v := 0.0
		for hit in hits:
			var u: float = t - float(hit)
			if u >= 0.0:
				v += ((noise - lp) * 0.5 + sin(TAU * hz * u) * 0.45) * minf(1.0, u / 0.0008) * exp(-u / 0.014)
		data.encode_s16(i * 2, int(clampf(v * 0.75, -1.0, 1.0) * 30000.0))
	var w := AudioStreamWAV.new()
	w.format = AudioStreamWAV.FORMAT_16_BITS
	w.mix_rate = rate
	w.data = data
	return w

# The cuffs drop: the latch, then the two halves hitting the ground.
func play_open(parent: Node) -> void:
	_one_shot(parent, make_tick(1300.0, 0.45, [0.0, 0.16, 0.24]))

func play_snap(parent: Node) -> void:
	_one_shot(parent, make_tick(2600.0, 0.12))

func _one_shot(parent: Node, stream: AudioStreamWAV) -> void:
	var p := AudioStreamPlayer.new()
	p.stream = stream
	p.volume_db = linear_to_db(float(cfg["openVolume"]))
	parent.add_child(p)
	p.finished.connect(p.queue_free)
	p.play()
