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
}

var current := "cellar"
var fading := false
var autostart := true  # go to the saved place on launch
var pending_note := ""  # shown once the next place has faded in ("Przywiozłeś: ...", see raid_run.gd)

var _layer: CanvasLayer
var _fade: ColorRect
var last_note := ""  # the text of the latest note (tests read it)
var _note: Label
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
	gs.state["place"] = id
	gs.save_game()
	if fade:
		await _fade_to(0.0)
	fading = false
	_set_player_active(true)
	if pending_note != "":
		show_note(pending_note, float(GameData.load_data("raid")["RAID"]["noteSeconds"]))
		pending_note = ""

# A short line of paper-coloured text in the lower third; replaces the one on screen.
func show_note(text: String, seconds: float) -> void:
	if _note == null:
		_note = Label.new()
		_note.add_theme_color_override("font_color", PaletteScript.TEXT_PAPER)
		_note.add_theme_color_override("font_outline_color", PaletteScript.PANEL_DARK)
		_note.add_theme_constant_override("outline_size", 6)
		_note.add_theme_font_size_override("font_size", 24)
		_note.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_note.set_anchors_preset(Control.PRESET_CENTER)
		_note.custom_minimum_size = Vector2(900, 0)
		_note.grow_horizontal = Control.GROW_DIRECTION_BOTH
		_note.position = Vector2(-450, 150)
		_note.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_layer.add_child(_note)
	_note.text = text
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
