# Picking the handcuffs with a bit of wire (#241 stage 1). NOT a pause: the raid goes on around you, only your head stops
# turning. Move the mouse slowly left / right to find the hidden sweet spot; on it a quiet click and the view trembles; keep
# there for holdSeconds and the cuffs drop off. Move too fast and the wire snaps. Makes no noise for guards.
# No board (#955): you see your own hands, cuff_pick_view.gd. Numbers: data/cuffing.json PICK. Test drives move() / step() by hand.
extends CanvasLayer

signal opened
signal broke
signal stopped   # walked away, pressed the key again or Esc: the wire is kept

const GameData := preload("res://scripts/game_data.gd")
const HandsView := preload("res://scripts/cuff_hands_view.gd")
const PickView := preload("res://scripts/cuff_pick_view.gd")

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
var _view: Node3D    # your hands; null where nothing is drawn (headless)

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
	_view = HandsView.open(PickView, self, "mysz: drut   Esc: przerwij")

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
		_end_view("broke")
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
		_end_view("opened")
		opened.emit()

func close() -> void:
	done = true
	_tremble(false)
	_end_view("stopped")
	queue_free()

func _end_view(how: String) -> void:
	if is_instance_valid(_view):
		_view.call("end", how)   # it shows the end by itself, then goes

func _exit_tree() -> void:
	_tremble(false)

# A slight shake of the view while the wire sits right.
func _tremble(on: bool) -> void:
	var a := float(cfg["trembleM"]) if on else 0.0
	if camera != null and is_instance_valid(camera):
		camera.h_offset = randf_range(-a, a)
		camera.v_offset = randf_range(-a, a)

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
