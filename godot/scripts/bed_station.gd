# The mattress in the cellar (port of src/cellar/bed.js): look at it, press E and you bend over the stool beside it (#681): the
# alarm clock's red hand on "morning" or "evening", or the candle for a nap; confirm and you lie down. The screen fades to
# black, the world clock jumps (past midnight = a new day and new scrapyard prices, see world_clock.gd), a long sleep
# lowers Heat and mends your legs and arms (player_health.gd), and a note says when you woke up. Numbers: data/cellar.json "BED" (+ "HEAT".dailyCooldown).
# The collider is already baked in the cellar place.json (JS BED x -2.28, z -4.45); this node builds the model and the interaction.
# With friends in the room, lying down starts a vote instead (#1038, net_sleep.gd); alone it is as described here.
# The game is paused while it is open. The stool: bed_clock.gd, the walk to it: walk_up_view.gd, numbers of both: data/radio_and_bed.json. Baked by tools/bake_place.gd (place_setup.json "stations" -> "bed").
extends Node3D

const GameData := preload("res://scripts/game_data.gd")
const Clock := preload("res://scripts/world_clock.gd")
const InteractableScript := preload("res://scripts/interactable.gd")
const PixelFont := preload("res://scripts/pixel_font.gd")
const Kit := preload("res://scripts/prop_kit.gd")
const BedClock := preload("res://scripts/bed_clock.gd")
const WalkUpView := preload("res://scripts/walk_up_view.gd")

@export var bed_centre := Vector3(-2.28, 0.0, -4.45)
@export var max_distance := 2.6

var is_open := false
var busy := false
var last_text := ""  # the wake-up note of the last sleep (for the test)
var _gs: Node
var _cfg: Dictionary
var _layer: CanvasLayer
var _fade: ColorRect
var _stool: BedClock
var _view: WalkUpView

# Minutes of sleep for a choice: "morning" / "evening" = until that hour, "short" = a fixed nap.
static func plan_minutes(gs: Node, key: String, cfg: Dictionary) -> float:
	if key == "short":
		return float(cfg["shortMinutes"])
	var target := float(int(cfg["morningHour"] if key == "morning" else cfg["eveningHour"]) * 60)
	var d := target - float(gs.state["minutes"])
	return d if d > 0.0 else d + 1440.0

# A night's rest: the neighbours forget a little. Past midnight the clock already cooled (#435). In a room: the host's job.
static func cool(gs: Node, minutes: float, day_before: int, cfg: Dictionary) -> void:
	if minutes >= float(cfg["coolMinMinutes"]) and int(gs.state["day"]) == day_before:
		var by := float(GameData.load_data("cellar")["HEAT"]["dailyCooldown"])
		gs.state["heat"] = clampf(float(gs.state["heat"]) - by, 0.0, 100.0)

static func wake_text(gs: Node, mended: String) -> String:
	var text := "Obudziłeś się o %s · %s" % [Clock.time_text(float(gs.state["minutes"])), Clock.date_text(int(gs.state["day"]))]
	return text if mended == "" else text + "\n" + mended

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # keeps working while the game is paused
	add_to_group("bed")  # net_sleep.gd: the room's sleep uses this black screen
	_gs = get_node("/root/GameState")
	_cfg = GameData.load_data("cellar")["BED"]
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
	var look: Dictionary = GameData.load_data("radio_and_bed")["BED_CLOCK"]
	_stool = BedClock.new()
	_stool.name = "BedClock"
	_stool.position = bed_centre + Vector3(look["stool"][0], look["stool"][1], look["stool"][2])
	add_child(_stool)
	_stool.build(look, {"morning": float(_cfg["morningHour"]), "evening": float(_cfg["eveningHour"])})
	it.add_box(Vector3(0.36, 0.4, 0.32), _stool.position + Vector3(0, 0.45, 0) - it.position)
	# Solid, so nobody walks through the stool (seat 0.36 x 0.32 m, 0.46 m high).
	var solid := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(0.36, 0.46, 0.32)
	shape.shape = box
	shape.position = Vector3(0, 0.23, 0)
	solid.add_child(shape)
	_stool.add_child(solid)
	_view = WalkUpView.new()
	_stool.add_child(_view)
	_view.setup(look)
	_view.focus_changed.connect(_show)
	_view.picked.connect(sleep)
	_view.left.connect(_release)

# Two pallets, a thin stained mattress, a rough blanket and a flat pillow (bed.js buildBed), each in its own picture.
func _build_model() -> void:
	var g := Kit.node(self, bed_centre)
	g.name = "BedModel"
	var old := get_parent().get_node_or_null("Look/bed") as Node3D  # the bed painted into the rebuilt cellar (#659); this newer one replaces it
	if old != null:
		old.visible = false
	var dir := BedClock.Art.DIR
	var wood := Kit.mat(dir + "pallet.png")
	for px in [-0.48, 0.48]:
		for rz in [-0.36, 0.0, 0.36]:
			Kit.box(wood, Vector3(px, 0.04, rz), Vector3(0.9, 0.08, 0.08), g, Rect2(0, 0.45, 1, 0.45))
		for i in 4:
			Kit.box(wood, Vector3(px - 0.33 + i * 0.22, 0.095, 0), Vector3(0.2, 0.03, 0.86), g, Rect2(i * 0.24, 0, 0.24, 1))
	Kit.box(Kit.mat(dir + "mattress.png"), Vector3(0, 0.19, 0), Vector3(1.8, 0.14, 0.8), g)
	var blanket := Kit.mat(dir + "blanket.png")
	Kit.box(blanket, Vector3(0.45, 0.28, 0), Vector3(0.86, 0.06, 0.78), g, Rect2(0, 0, 1, 1), Vector3(0, 1.7, 0))
	Kit.box(blanket, Vector3(0, 0.27, 0), Vector3(0.3, 0.05, 0.7), g, Rect2(0.3, 0.05, 0.35, 0.9), Vector3(0, 2.9, 0))
	Kit.box(Kit.mat(dir + "pillow.png"), Vector3(-0.65, 0.3, 0), Vector3(0.4, 0.1, 0.3), g, Rect2(0, 0, 1, 1), Vector3(0, 5.7, 0))
	Kit.merge(g, [])

func _process(_delta: float) -> void:
	_stool.show_time(float(_gs.state["minutes"]))  # the hands show the game's own time

func _input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if (not is_open and not busy) or k == null or not k.pressed or k.echo:
		return
	if k.physical_keycode == KEY_ESCAPE or k.is_action_pressed("interact"):
		if is_open and not busy:
			close()
		get_viewport().set_input_as_handled()  # Esc must not also open the pause menu

func open(instant := false) -> void:
	if is_open or busy or covers() or _view.is_open():
		return
	is_open = true
	get_tree().paused = true
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var words := {"morning": "Rano", "evening": "Wieczór", "short": "%d h" % int(float(_cfg["shortMinutes"]) / 60.0)}
	_view.enter(get_parent().get_node_or_null("Player") as Node3D, _stool.controls(words), "morning", instant)
	_show("morning")

func close(instant := false) -> void:
	if not is_open:
		return
	is_open = false
	_view.leave(instant)

# Back on your feet: the candle is pinched out, the game runs on.
func _release() -> void:
	_stool.choose("")
	if busy:
		return
	get_tree().paused = false
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

# The alarm is set to this choice (or the candle lit); the words say what it means.
func _show(id: String) -> void:
	if _view.caption == null:
		return
	var now := "Jest %s, %s." % [Clock.time_text(float(_gs.state["minutes"])), Clock.date_text(int(_gs.state["day"]))]
	if id == "":
		_view.caption.write("", now + "\nPoświeć na budzik albo na świeczkę.", "Esc: wstań")
		return
	_stool.choose(id)
	var head: String = {"morning": "Śpij do rana", "evening": "Śpij do wieczora", "short": "Drzemka"}[id]
	_view.caption.write(head, now + "\n" + meaning(id), "Kliknij albo Enter: połóż się    ← →: przestaw    Esc: wstań")

# What a sleep does, in words, by the same rules as apply().
func meaning(id: String) -> String:
	var minutes := plan_minutes(_gs, id, _cfg)
	var end := float(_gs.state["minutes"]) + minutes
	var hours := roundi(minutes / 60.0)
	var text := "Pobudka o %s, za %d h." % [Clock.time_text(fposmod(end, 1440.0)), hours] if minutes >= 60.0 else "Pobudka o %s." % Clock.time_text(fposmod(end, 1440.0))
	if end >= 1440.0:
		text += " Nowy dzień, nowe ceny na skupie."
	if end >= 1440.0 or minutes >= float(_cfg["coolMinMinutes"]):
		text += " Sąsiedzi trochę zapomną."
	return text

# The actual effect of a sleep: clock forward (new day past midnight), long sleep = less Heat, wake-up note. (Public for the test.)
func apply(key: String) -> String:
	var minutes := plan_minutes(_gs, key, _cfg)
	var day_before := int(_gs.state["day"])
	var clock := get_node_or_null("/root/WorldClock")
	if clock != null:
		clock.add_minutes(minutes)
	else:
		Clock.advance(_gs, minutes)
	cool(_gs, minutes, day_before, _cfg)
	var health := get_parent().get_node_or_null("Player/Health")  # your own legs and arms: a guest heals only himself
	var mended: String = health.rest(minutes, float(_cfg["coolMinMinutes"])) if health != null else ""
	_gs.save_game()
	last_text = wake_text(_gs, mended)
	return last_text

func sleep(key: String) -> void:
	if busy:
		return
	var net := get_node_or_null("/root/Net")
	if net != null and net.online and net.players.size() > 1:   # in company: get up again and let them vote
		close(DisplayServer.get_name() == "headless")
		net.sleep.propose(key)
		return
	busy = true
	is_open = false
	if DisplayServer.get_name() == "headless":  # no fade to wait for in tests
		_view.leave(true)
		apply(key)
		busy = false
		_release()
		return
	_through_black(func() -> String:
		_view.leave(true)
		return apply(key), _release)

# The room voted yes (net_sleep.gd): the same black screen for everybody; `act` does my sleeping and returns the note.
# The world is not paused: whatever pause or screen I have is left alone.
func room_sleep(act: Callable) -> void:
	if busy:
		act.call()
		return
	close(true)
	busy = true
	_through_black(act, Callable())

# The black screen of a sleep is up, or still fading: what should be seen has to wait (police_raid.gd, #1297).
func covers() -> bool:
	return _fade != null

func _through_black(act: Callable, after: Callable) -> void:
	var fade := ColorRect.new()  # its own: a room's sleep may begin while this one still fades out
	var label := Label.new()
	fade.color = Color.BLACK
	fade.modulate.a = 0.0
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	fade.mouse_filter = Control.MOUSE_FILTER_STOP
	_layer.add_child(fade)
	_fade = fade
	label.add_theme_font_override("font", PixelFont.body())
	label.add_theme_font_size_override("font_size", PixelFont.size_of(PixelFont.body(), maxi(1, roundi(get_window().size.y / 360.0))))
	label.add_theme_color_override("font_color", Palette.TEXT_PAPER)
	label.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	label.set_anchors_preset(Control.PRESET_FULL_RECT)
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	fade.add_child(label)
	var fs := float(_cfg["fadeSeconds"])
	var tw := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw.tween_property(fade, "modulate:a", 1.0, fs)
	await tw.finished
	label.text = act.call()
	await get_tree().create_timer(float(_cfg["noteSeconds"])).timeout
	busy = false  # first: _release() leaves the pause alone while you sleep, and the game stood still for good (#1297)
	if after.is_valid():
		after.call()
	var tw2 := create_tween().set_pause_mode(Tween.TWEEN_PAUSE_PROCESS)
	tw2.tween_property(fade, "modulate:a", 0.0, fs)
	await tw2.finished
	fade.queue_free()
	if _fade == fade:
		_fade = null

func _exit_tree() -> void:
	if _view.is_open():
		is_open = false
		busy = false
		_release()
