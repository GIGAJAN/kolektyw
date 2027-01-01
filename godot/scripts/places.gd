# Switching between places (port of src/views.js). Autoload "Places".
# One place = one scene with a Player node and a Marker3D spawn. go() fades to black, swaps the scene,
# puts the player on the spawn and fades back in. Input is blocked during the fade. Saves on every change.
extends Node

const PaletteScript := preload("res://scripts/palette.gd")
const GameData := preload("res://scripts/game_data.gd")

const LoadingScreen := preload("res://scripts/loading_screen.gd")

const FADE_SECONDS := 0.45  # same as views.js

# The one place that says where home is (#826): the end of a raid, waking after a knock-out, a new game and the police
# all ask here. Home is the allotments (#836): the launch scene (project.godot main_scene, and "current" below) too.
# A var only so that a test can point it elsewhere for a while.
static var home_id := "plots"

# id -> scene and the name of the Marker3D where the player appears.
const PLACES := {
	"plots": {"scene": "res://scenes/places/plots.tscn", "spawn": "Spawn"},  # home (#836): you wake under the lean-to
	"cellar": {"scene": "res://scenes/places/cellar.tscn", "spawn": "Spawn"},  # kept for later use, no way there for the player
	"ps1_gallery": {"scene": "res://scenes/places/ps1_gallery.tscn", "spawn": "Spawn"},  # debug only: F8 (#472)
}

var current := "plots"
var fading := false
var autostart := true  # go to the saved place on launch
var pending_note := ""  # shown once the next place has faded in ("Przywiozłeś: ...", see raid_run.gd)
# Minutes of the drive home from a raid (#1304), for the loading screen of the next go() home; -1 = none. Whoever ends
# the raid sets it and has already moved the clock (raid_run.gd, net_raid.gd): here it is only shown, once.
var way_home := -1

var loading: LoadingScreen  # the picture between places (#1172)
var _layer: CanvasLayer
var _fade: ColorRect
var last_note := ""  # the text of the latest note (tests read it)
var _note: Label
var _words: HudPixel      # the layer the note stands on: the game's font in fat pixels (hud_pixel.gd)
const HudPixel := preload("res://scripts/hud_pixel.gd")
const NOTE_BELOW := 150.0  # screen px below the screen centre
var _note_tween: Tween

# Look samples (#875, data/samples.json): F9 walks through them, in the release build too. A visit leaves no trace:
# the save is put back as it was when you leave, the clock stands still, and a sample is never the save's place.
const PLAYER_SCENE := "res://scenes/player.tscn"
const SAMPLE_PREFIX := "sample_"
var samples: Array = []
var _before_visit: Dictionary = {}  # the whole save state from before the first sample; empty = not visiting
var _warned_samples := {}
var _sample_words: HudPixel
var _sample_line: Label

func _ready() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 100
	add_child(_layer)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(_fade)
	loading = LoadingScreen.new()
	add_child(loading)
	samples = (GameData.load_data("samples").get("samples", []) as Array).duplicate(true)
	get_node("/root/GameState").state_replaced.connect(func() -> void:  # new game / load
		_before_visit = {}  # nothing to put back
		way_home = -1)  # a drive of the old game, maybe still behind the door's hand push (#1304)
	_start()

# Debug builds only: F8 goes to the PS1 texture gallery and back to the cellar (docs/PS1_TEXTURES.md).
func _input(event: InputEvent) -> void:
	if not OS.is_debug_build() or not (event is InputEventKey):
		return
	var k := event as InputEventKey
	if k.pressed and not k.echo and k.physical_keycode == KEY_F8:
		go(home_id if current == "ps1_gallery" else "ps1_gallery")

func _unhandled_key_input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if k != null and k.pressed and not k.echo and k.physical_keycode == KEY_F9 and can_show_sample():
		next_sample()

# Not in a raid, with cuffed hands, with a screen or the pause open, or while a room is open (host and guests alike).
func can_show_sample() -> bool:
	var scene := get_tree().current_scene
	if fading or scene == null or get_tree().paused:
		return false
	var net := get_node_or_null("/root/Net")
	var menu := get_node_or_null("/root/Menu")
	if (net != null and net.online) or (menu != null and str(menu.get("_mode")) != ""):
		return false
	var run := scene.get_node_or_null("RaidRun")
	if run != null and bool(run.get("running")):
		return false
	var player := scene.get_node_or_null("Player")
	if player == null:
		return true
	var cuffs: Node = player.get("cuffs")
	if cuffs != null and (bool(cuffs.get("cuffed")) or bool(cuffs.get("grabbed"))):
		return false
	# A screen you walked up to looks through its own camera; the map and a knock-out take the player's input away.
	var eyes := player.find_children("*", "Camera3D", true, false)
	var view := get_viewport().get_camera_3d()
	return player.can_process() and player.is_processing_input() and (view == null or eyes.has(view))

# The next sample in the list; after the last one, home.
func next_sample() -> void:
	var from := -1
	for i in samples.size():
		if current == SAMPLE_PREFIX + str(samples[i]["id"]):
			from = i
	for i in range(from + 1, samples.size()):
		var id := str(samples[i]["id"])
		if ResourceLoader.exists(str(samples[i]["scene"])):
			await go(SAMPLE_PREFIX + id)
			return
		if not _warned_samples.has(id):
			_warned_samples[id] = true
			push_warning("samples.json: no scene for '%s' (%s), skipped" % [id, samples[i]["scene"]])
	await go_home()

func _entry(id: String) -> Dictionary:
	if PLACES.has(id):
		return PLACES[id]
	for s: Dictionary in samples:
		if id == SAMPLE_PREFIX + str(s["id"]) and ResourceLoader.exists(str(s["scene"])):
			return s
	return {}

# The line in the bottom left corner while you stand in a sample.
func _show_sample_line(text: String) -> void:
	if _sample_line == null:
		_sample_words = HudPixel.new()
		_sample_words.layer = 4
		add_child(_sample_words)
		_sample_line = _sample_words.words(PaletteScript.TEXT_PAPER)
	_sample_words.visible = text != ""
	if text != "":
		_sample_words.put(_sample_line, text, 6.0, _sample_words.pic.y - 18.0, -1)

func _process(_delta: float) -> void:
	if not current.begins_with(SAMPLE_PREFIX):
		if _sample_words != null:
			_sample_words.visible = false
		return
	# placed every frame: the picture's size can change (window, "Styl retro")
	var entry := _entry(current)
	_show_sample_line("" if get_tree().paused or entry.is_empty() else "%s · F9: dalej" % entry["name"])

# The main scene is home. It was built before the save was read, so a saved game loads its place again, home too: what
# stands there (sheds, the tower, things on the ground) is read from the save as it is built.
func _start() -> void:
	await get_tree().process_frame
	var gs := get_node("/root/GameState")
	if autostart and gs.load_game():
		var note: String = load("res://scripts/raid_run.gd").settle_quit(gs)  # closed mid-raid (#1207)
		if note != "":
			pending_note = note
		var saved := str(gs.state["place"])
		if PLACES.has(saved):
			await go(saved, "", false)

func go(id: String, spawn: String = "", fade := true) -> void:
	var entry := _entry(id)
	await _leave_loading()
	if fading or entry.is_empty():
		return
	var trip := way_home if id == home_id else -1
	way_home = -1
	var sample := not PLACES.has(id)
	var clock := get_node("/root/WorldClock")
	if sample:
		clock.set_process(false)
	fading = true
	_set_player_active(false)
	if fade:
		await _fade_to(1.0)
	var tree := get_tree()
	var path := str(entry["scene"])
	var screen := fade and loading.wants(path.get_file().get_basename())  # launch (fade off) has the title menu over it
	var packed: PackedScene = await loading.open(path, trip) if screen else load(path) as PackedScene
	var old := tree.current_scene
	if old != null:
		tree.root.remove_child(old)
		old.queue_free()
	# Between the two scenes: the old one has written what it had to (health on exit), the new one has not read yet.
	var gs := get_node("/root/GameState")
	if sample and _before_visit.is_empty():
		_before_visit = (gs.state as Dictionary).duplicate(true)
	elif not sample and not _before_visit.is_empty():
		gs.state = _before_visit
		_before_visit = {}
		gs.save_game()
		gs.bag_changed.emit()
	var scene := packed.instantiate()
	if sample and scene.get_node_or_null("Player") == null:
		var made := (load(PLAYER_SCENE) as PackedScene).instantiate()
		made.name = "Player"
		scene.add_child(made)
	tree.root.add_child(scene)
	tree.current_scene = scene
	current = id
	_place_player(scene, spawn if spawn != "" else str(entry["spawn"]))
	_set_player_active(false)  # the new player is made fresh and must also wait for the fade
	if not sample and id != "ps1_gallery":  # the debug gallery and the samples are never "where the save is"
		gs.state["place"] = id
		gs.save_game()
	if screen:
		_fade.color.a = 0.0  # the picture covers everything by now
		await loading.start()
	elif fade:
		await _fade_to(0.0)
	if not sample:
		clock.set_process(true)
	fading = false
	_set_player_active(true)
	if pending_note != "":
		show_note(pending_note, float(GameData.load_data("raid")["RAID"]["noteSeconds"]))
		pending_note = ""

func go_home() -> void:
	await go(home_id)

# A map trip swaps the scene itself (travel.gd), so it tells us where we are going (#703). The id is the one floor
# items, raids and net_loot use: the travel place's, which for some places is not the scene name.
const TRAVEL_IDS := {"depot6": "depot", "pgr": "kolkhoz"}
func arrived(scene_name: String) -> void:
	way_home = -1  # a way home never shown must not appear after a later trip
	current = TRAVEL_IDS.get(scene_name, scene_name)

# The second half of a map trip (travel.gd, after arrived()): its owner dies with the old scene, so it happens here.
func enter_trip(path: String, trip_minutes: int) -> void:
	await _leave_loading()
	if fading or not loading.wants(path.get_file().get_basename()):
		get_tree().change_scene_to_file(path)
		return
	fading = true
	_set_player_active(false)
	var packed := await loading.open(path, trip_minutes)
	get_tree().change_scene_to_packed(packed)
	await get_tree().scene_changed
	_set_player_active(false)
	await loading.start()
	fading = false
	_set_player_active(true)

# With friends a new move may come while the picture still waits for Space: it gives way.
func _leave_loading() -> void:
	if loading.can_dismiss():
		loading.dismiss()
		while fading:
			await get_tree().process_frame

# A short line of paper-coloured text in the lower third; replaces the one on screen.
func show_note(text: String, seconds: float) -> void:
	if _note == null:
		_words = HudPixel.new()
		_words.layer = 100
		add_child(_words)
		_note = _words.words(PaletteScript.TEXT_PAPER)
	_words.put(_note, text, _words.pic.x * 0.5, _words.pic.y * 0.5 + _words.units(Vector2(0, NOTE_BELOW)).y, 0, true)
	last_note = text
	_note.modulate.a = 1.0
	if _note_tween != null:
		_note_tween.kill()
	_note_tween = create_tween()
	_note_tween.tween_interval(seconds)
	_note_tween.tween_property(_note, "modulate:a", 0.0, 0.5)

func _fade_to(alpha: float) -> void:
	var tween := create_tween()
	tween.tween_property(_fade, "color:a", alpha, FADE_SECONDS)
	await tween.finished

func _place_player(scene: Node, spawn: String) -> void:
	var player := scene.get_node_or_null("Player") as Node3D
	var marker := scene.get_node_or_null(spawn) as Node3D
	if player == null or marker == null:
		return
	player.global_transform = Transform3D(Basis(Vector3.UP, marker.global_rotation.y), marker.global_position)

# Walking and mouse look off while fading (the player reads input in _physics_process / _input).
func _set_player_active(on: bool) -> void:
	var scene := get_tree().current_scene
	var player := scene.get_node_or_null("Player") if scene != null else null
	if player != null:
		player.set_physics_process(on)
		player.set_process_input(on)
