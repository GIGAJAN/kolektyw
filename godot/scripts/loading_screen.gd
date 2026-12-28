# The loading screen between places (#1172): the place's picture, its name (+ the trip on a map trip), a tip at the
# bottom, and "Space to start". A child of the Places autoload, so a scene swap cannot free it. Places drives it:
# open() covers the screen and reads the scene, the caller swaps, start() waits for Space and takes the screen away.
# Offline the whole tree stands still meanwhile; with a room open the world goes on and only our player is held.
# Words and numbers: data/loading.json. Picture: materials/loading/<scene name>.png (plain dark when missing).
extends Node

const GameData := preload("res://scripts/game_data.gd")
const HudPixel := preload("res://scripts/hud_pixel.gd")
const PaletteScript := preload("res://scripts/palette.gd")
const LoadingFrame := preload("res://scripts/loading_frame.gd")
const MenuKeys := preload("res://scripts/menu_keys.gd")

const SHOW_SECONDS := 0.25
const LEAVE_SECONDS := 0.3
const SETTLE_FRAMES := 4   # the new place is drawn (and settles) under the picture before it is frozen

var waits := DisplayServer.get_name() != "headless"  # false: tests and tools pass straight through
var art_dir := "res://materials/loading/"
var up := false         # the picture is on the screen
var offering := false   # "[Spacja] Zaczynamy" is shown and a fresh press counts

var _cfg: Dictionary = {}
var _art: CanvasLayer
var _art_root: Control
var _picture: TextureRect
var _frame: LoadingFrame
var _words: HudPixel
var _words_root: Control
var _title: Label
var _tip: Label
var _status: Label
var _pool: Array = []
var _tip_left := 0.0
var _room_left := 0.0
var _held := false    # offline: the tree should be paused now
var _room := false
var _go := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_cfg = GameData.load_data("loading")
	set_process(false)

# Which destinations get the screen: the ones that have tips. The cellar, samples and the gallery have none.
func wants(scene_name: String) -> bool:
	return (_cfg["places"] as Dictionary).has(scene_name)

# Covers the screen and reads the scene. `trip_minutes` < 0: not a map trip.
func open(path: String, trip_minutes := -1) -> PackedScene:
	_build()
	var scene_name := path.get_file().get_basename()
	_fill(scene_name, trip_minutes)
	up = true
	offering = false
	_go = false
	_art.visible = true
	_words.visible = true
	_alpha(0.0 if waits else 1.0)
	if not waits:
		return load(path) as PackedScene
	_held = true
	_apply_world()
	set_process(true)
	await _fade(1.0, SHOW_SECONDS)
	await _drawn(2)  # the build that follows (depot 6: ~12 s) stops everything, so the words must be up first
	ResourceLoader.load_threaded_request(path)
	while ResourceLoader.load_threaded_get_status(path) == ResourceLoader.THREAD_LOAD_IN_PROGRESS:
		await get_tree().process_frame
	var packed := ResourceLoader.load_threaded_get(path) as PackedScene
	return packed if packed != null else load(path) as PackedScene

# After the swap: a few frames of the new place under the picture, then wait for Space (or the room's time limit).
func start() -> void:
	if not waits:
		close()
		return
	await get_tree().process_frame  # still frozen: the long build frame's delta is spent here, not on the clocks
	_held = false
	_apply_world()
	await _drawn(SETTLE_FRAMES)
	_held = true
	_apply_world()
	_room_left = float(_cfg["roomSeconds"])
	offering = true
	_say(_status, str(_cfg["texts"]["start"]))
	while not _go and not (_room and _room_left <= 0.0):
		await get_tree().process_frame
	offering = false
	await _fade(0.0, LEAVE_SECONDS)
	close()

# With friends the host may move everybody on while we still look at the picture: it then leaves at once.
func can_dismiss() -> bool:
	return offering and _room

func dismiss() -> void:
	_go = true

func close() -> void:
	up = false
	offering = false
	set_process(false)
	_art.visible = false
	_words.visible = false
	if not waits:
		return
	var menu := get_node_or_null("/root/Menu")
	if menu != null and str(menu.get("_mode")) != "":
		menu.call("_hold_world")  # a pause opened in a room keeps its own hold
	else:
		if menu != null:
			menu.call("_hold_player", false)
		get_tree().paused = false
	if InputMap.has_action("jump"):
		Input.action_release("jump")  # the Space that started the game is not a jump, nor a pull-up if still held

func _room_open() -> bool:
	var net := get_node_or_null("/root/Net")
	return net != null and net.online

func _apply_world() -> void:
	_room = _room_open()
	var menu := get_node_or_null("/root/Menu")
	if menu != null:
		menu.call("_hold_player", _room)
	get_tree().paused = _held and not _room

func _input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if not up or k == null or (k.keycode != KEY_SPACE and k.physical_keycode != KEY_SPACE):
		return
	get_viewport().set_input_as_handled()
	if offering and k.pressed and not k.echo:
		_go = true

func _process(delta: float) -> void:
	var step := minf(delta, 0.1)  # one long loading frame is not ten seconds of reading
	if _room_open() != _room:
		_apply_world()
	if offering:
		_room_left -= step
	_tip_left -= step
	if _tip_left <= 0.0:
		next_tip()
	_lay()

func next_tip() -> void:
	_tip_left = float(_cfg["tipSeconds"])
	var others := _pool.filter(func(t: String) -> bool: return tip_text(t) != _tip.text.replace("\n", " "))
	_say(_tip, tip_text(others.pick_random()))

# "{torch_toggle}" -> the player's own key for it.
func tip_text(raw: String) -> String:
	var out := raw
	for part in raw.split("{"):
		if part.contains("}"):
			var action := part.get_slice("}", 0)
			out = out.replace("{%s}" % action, MenuKeys.key_name(action))
	return out

func _fill(scene_name: String, trip_minutes: int) -> void:
	var title := ""
	for p: Dictionary in GameData.load_data("travel_places")["places"]:
		if str(p.get("scene")) == scene_name:
			title = str(p["name"])
	if trip_minutes >= 0:
		title += " · " + str(_cfg["texts"]["trip"]) % trip_minutes
	var art := art_dir + scene_name + ".png"
	_picture.texture = load(art) as Texture2D if ResourceLoader.exists(art) else null
	_say(_title, title)
	_say(_status, str(_cfg["texts"]["loading"]))
	_pool = (_cfg["tips"] as Array) + (_cfg["places"].get(scene_name, []) as Array)
	_tip.text = ""
	next_tip()

func _say(label: Label, text: String) -> void:
	label.set_meta("text", text)
	_lay()

# Everything stands in the dark bottom of the picture, above the frame: name, tip (room for two lines), status.
func _lay() -> void:
	var x := _words.pic.x * 0.5
	var line := _tip.get_theme_font("font").get_height(_tip.get_theme_font_size("font_size"))
	var rim := ceilf(_frame.reach(Vector2(_words.pic) * _words.scale) / _words.scale.y)
	var status_y := _words.pic.y - rim - line
	var tip_bottom := status_y - 2.0
	_words.put(_status, str(_status.get_meta("text", "")), x, status_y, 0)
	_words.put(_tip, str(_tip.get_meta("text", "")), x, 0.0, 0, true)
	_tip.position.y = floorf(tip_bottom - _tip.size.y)
	var title := str(_title.get_meta("text", ""))
	_words.put(_title, title, x, 0.0, 0)
	if _title.size.x > _words.pic.x - rim * 2.0:  # a narrow window: the trip goes under the name
		_words.put(_title, title.replace(" · ", "\n"), x, 0.0, 0)
	_title.position.y = floorf(tip_bottom - line * 2.0 - _title.size.y)

func _build() -> void:
	if _art != null:
		return
	_art = CanvasLayer.new()
	_art.layer = 102  # above the fade and the trip's dark (100, 101)
	add_child(_art)
	_art_root = Control.new()
	_art_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	_art.add_child(_art_root)
	var dark := ColorRect.new()
	dark.color = PaletteScript.PANEL_DARK
	dark.set_anchors_preset(Control.PRESET_FULL_RECT)
	_art_root.add_child(dark)  # also takes the clicks
	_picture = TextureRect.new()
	_picture.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_picture.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_picture.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	_picture.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_picture.set_anchors_preset(Control.PRESET_FULL_RECT)
	_art_root.add_child(_picture)
	_frame = LoadingFrame.new()
	_art_root.add_child(_frame)
	_words = HudPixel.new()
	_words.layer = 103
	add_child(_words)
	_words_root = Control.new()
	_words_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_words.add_child(_words_root)
	_title = _words.words(PaletteScript.TEXT_PAPER, true)
	_tip = _words.words(PaletteScript.TEXT_PAPER)
	_status = _words.words(PaletteScript.TEXT_PAPER)
	for l: Label in [_title, _tip, _status]:
		l.reparent(_words_root, false)

func _alpha(a: float) -> void:
	_art_root.modulate.a = a
	_words_root.modulate.a = a

func _fade(a: float, seconds: float) -> void:
	var tween := create_tween().set_parallel()
	tween.tween_property(_art_root, "modulate:a", a, seconds)
	tween.tween_property(_words_root, "modulate:a", a, seconds)
	await tween.finished

func _drawn(frames: int) -> void:
	for i in frames:
		await get_tree().process_frame
		if DisplayServer.get_name() != "headless":
			await RenderingServer.frame_post_draw
