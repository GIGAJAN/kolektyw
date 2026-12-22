# Switching between places (port of src/views.js). Autoload "Places".
# One place = one scene with a Player node and a Marker3D spawn. go() fades to black, swaps the scene,
# puts the player on the spawn and fades back in. Input is blocked during the fade. Saves on every change.
extends Node

const PaletteScript := preload("res://scripts/palette.gd")
const GameData := preload("res://scripts/game_data.gd")

const FADE_SECONDS := 0.45  # same as views.js

# id -> scene and the name of the Marker3D where the player appears.
const PLACES := {
	"cellar": {"scene": "res://scenes/places/cellar.tscn", "spawn": "Spawn"},
	"yard": {"scene": "res://scenes/places/courtyard.tscn", "spawn": "Spawn"},  # baked from the JS courtyard (#393)
	"ps1_gallery": {"scene": "res://scenes/places/ps1_gallery.tscn", "spawn": "Spawn"},  # debug only: F8 (#472)
}

var current := "cellar"
var fading := false
var autostart := true  # go to the saved place on launch
var pending_note := ""  # shown once the next place has faded in ("Przywiozłeś: ...", see raid_run.gd)

var _layer: CanvasLayer
var _fade: ColorRect
var last_note := ""  # the text of the latest note (tests read it)
var _note: Label
var _words: HudPixel      # the layer the note stands on: the game's font in fat pixels (hud_pixel.gd)
const HudPixel := preload("res://scripts/hud_pixel.gd")
const NOTE_BELOW := 150.0  # screen px below the screen centre
var _note_tween: Tween

func _ready() -> void:
	_layer = CanvasLayer.new()
	_layer.layer = 100
	add_child(_layer)
	_fade = ColorRect.new()
	_fade.color = Color(0, 0, 0, 0)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_layer.add_child(_fade)
	_start()

# Debug builds only: F8 goes to the PS1 texture gallery and back to the cellar (docs/PS1_TEXTURES.md).
func _input(event: InputEvent) -> void:
	if not OS.is_debug_build() or not (event is InputEventKey):
		return
	var k := event as InputEventKey
	if k.pressed and not k.echo and k.physical_keycode == KEY_F8:
		go("cellar" if current == "ps1_gallery" else "ps1_gallery")

# The main scene starts as the cellar; if the save says elsewhere, jump there (scene is not in the tree before the first frame).
func _start() -> void:
	await get_tree().process_frame
	var gs := get_node("/root/GameState")
	if autostart and gs.load_game():
		var saved := str(gs.state["place"])
		if PLACES.has(saved) and saved != current:
			await go(saved, "", false)

func go(id: String, spawn: String = "", fade := true) -> void:
	if fading or not PLACES.has(id):
		return
	fading = true
	_set_player_active(false)
	if fade:
		await _fade_to(1.0)
	var tree := get_tree()
	var packed := load(PLACES[id]["scene"]) as PackedScene
	var old := tree.current_scene
	if old != null:
		tree.root.remove_child(old)
		old.queue_free()
	var scene := packed.instantiate()
	tree.root.add_child(scene)
	tree.current_scene = scene
	current = id
	_place_player(scene, spawn if spawn != "" else str(PLACES[id]["spawn"]))
	_set_player_active(false)  # the new player is made fresh and must also wait for the fade
	var gs := get_node("/root/GameState")
	if id != "ps1_gallery":  # the debug gallery is never "where the save is"
		gs.state["place"] = id
		gs.save_game()
	if fade:
		await _fade_to(0.0)
	fading = false
	_set_player_active(true)
	if pending_note != "":
		show_note(pending_note, float(GameData.load_data("raid")["RAID"]["noteSeconds"]))
		pending_note = ""

# A map trip swaps the scene itself (travel.gd), so it tells us where we are going (#703). The id is the one floor
# items, raids and net_loot use: the scene name, except depot6 which is the travel place "depot".
func arrived(scene_name: String) -> void:
	current = "depot" if scene_name == "depot6" else scene_name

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
