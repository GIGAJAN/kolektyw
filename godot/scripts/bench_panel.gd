# Base of the panels behind the "bench" screens (#686), taken out of the scrapyard's (#685): opening pauses the game and hides
# the raid HUD and the mouse, Esc or the interact key closes. A child brings its view (bench_view.gd) and what a pick does.
extends Node

const GameData := preload("res://scripts/game_data.gd")

var is_open := false
var note := ""  # what happened last, e.g. "Sprzedano: Stal za 12 rub."
var view: Control

var _gs: Node
var _layer: CanvasLayer
var _was_hud_visible := true
var _e_down := false

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS  # keeps working while the game is paused
	_gs = get_node("/root/GameState")
	_layer = CanvasLayer.new()
	_layer.layer = 40  # above the HUDs, under the menu (50)
	add_child(_layer)

func _input(event: InputEvent) -> void:
	if not is_open or event.is_echo():
		return
	var esc: bool = event is InputEventKey and event.pressed and event.physical_keycode == KEY_ESCAPE
	# E closes when it is let go: the game reads the held key itself and would use the phone again at once
	var let_go := _e_down and event.is_action_released("interact")
	if event.is_action_pressed("interact"):
		_e_down = true
	if esc or let_go:
		close()
		get_viewport().set_input_as_handled()  # Esc must not also open the pause menu

func open() -> void:
	if is_open:
		return
	is_open = true
	note = ""
	_e_down = false
	get_tree().paused = true
	var hud := _hud()
	if hud != null:
		_was_hud_visible = hud.visible
		hud.visible = false
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_HIDDEN  # the torch is the pointer
	view = _new_view()
	_layer.add_child(view)
	view.picked.connect(_picked)
	view.focus_changed.connect(func(_id: String) -> void: _caption())
	refill()

func close() -> void:
	if not is_open:
		return
	is_open = false
	view.queue_free()
	view = null
	var hud := _hud()
	if hud != null:
		hud.visible = _was_hud_visible
	get_tree().paused = false
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _exit_tree() -> void:
	if is_open:
		close()

func _hud() -> CanvasLayer:
	var scene := get_tree().current_scene
	return scene.find_child("InteractHud", true, false) as CanvasLayer if scene != null else null

# ---- children override ----

func _new_view() -> Control:
	return null

func _picked(_id: String) -> void:
	pass

# Redraws everything from the game's state.
func refill() -> void:
	pass

func _caption() -> void:
	pass
