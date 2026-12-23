# Working scrap at the anvil. NOT a game of skill: src/cellar/scrapStation.js has none, only "hold the key 0.6 s, then the torch
# works for seconds + secondsPerKg x kg" (upgrades.json scrapStation), and this is that, over the paused game, seen from your eyes
# (scrap_view.gd). Phases: "pick" (hold the left button on a heap: one kind, or the sack = everything, as the old game did),
# "work" (runs by itself; Esc takes nothing), "done" (the result for a moment, then back to "pick").
# No node or view is needed for the rules, so tests call offer() / press() / step().
extends CanvasLayer

signal worked(batch: Array)  # [{item, count}]: the torch is done with them
signal finished  # the view closed

const Proc := preload("res://scripts/cellar_processing.gd")
const GameData := preload("res://scripts/game_data.gd")
const View := preload("res://scripts/scrap_view.gd")
const Sounds := preload("res://scripts/scrap_sounds.gd")

var phase := "pick"
var options: Array = []  # [{item, count}]; item "" = all of it
var batch: Array = []  # what is being worked
var choice := -1  # option held down
var held := 0.0
var t := 0.0
var total := 1.0
var result: Dictionary = {}  # {kg, metals, heat} of the last run
var pointer := Vector2.ZERO  # 0..1 across the view
var is_open := false
var cfg: Dictionary
var _result_left := 0.0
var _sound_left := 0.0
var _closed := false
var _was_hud_visible := true
var _gs: Node
var _view: Control

func _init() -> void:
	cfg = GameData.load_data("scrap_station")

func offer(gs: Node, list: Array) -> void:
	_gs = gs
	_set_options(list)
	phase = "pick"

func _set_options(list: Array) -> void:
	# Converters stay out of "everything": selling one whole is the other choice, so breaking it is picked on purpose (#865).
	options = list.filter(func(o): return not Proc.is_converter(String(o["item"])))
	if options.size() > 1:
		var n := 0
		for o: Dictionary in options:
			n += int(o["count"])
		options.append({"item": "", "count": n})
	options.append_array(list.filter(func(o): return Proc.is_converter(String(o["item"]))))
	choice = -1
	held = 0.0

# What option i would put on the anvil.
func batch_of(i: int) -> Array:
	if i < 0 or i >= options.size():
		return []
	var item := String(options[i]["item"])
	if Proc.is_converter(item):
		return [{"item": item, "count": 1}]  # one can on the anvil at a time, the rest stay whole
	if item != "":
		return [options[i]]
	return options.filter(func(o): return String(o["item"]) != "" and not Proc.is_converter(String(o["item"])))

func press(i: int) -> void:
	if phase == "pick" and i >= 0 and i < options.size():
		choice = i
		held = 0.0

func release() -> void:
	if phase == "pick":
		choice = -1
		held = 0.0

func step(delta: float) -> void:
	match phase:
		"pick":
			if choice >= 0:
				held += delta
				if held >= float(cfg["holdSeconds"]):
					_begin()
		"work":
			t += delta
			_noise(delta)
			if t >= total:
				phase = "done"
				_result_left = float(cfg["resultSeconds"])
				worked.emit(batch)
		"done":
			_result_left -= delta
			if _result_left <= 0.0:
				if options.is_empty():
					_close()
				else:
					phase = "pick"

func _begin() -> void:
	batch = batch_of(choice)
	choice = -1
	held = 0.0
	total = Proc.scrap_seconds(_gs, batch)  # the level is read now, so a bought upgrade counts at once
	t = 0.0
	_sound_left = 0.0
	result = {}
	phase = "work"
	_sound("drop", 0.7)

# The torch hisses, then the hammer finishes the job.
func _noise(delta: float) -> void:
	_sound_left -= delta
	if _sound_left > 0.0:
		return
	if t / total < float(cfg["hammerFrom"]):
		_sound("hiss", 0.6)
		_sound_left = 0.5
	else:
		_sound("clang", 0.9)
		_sound_left = float(cfg["hammerEvery"])

func show_result(got: Dictionary, left: Array) -> void:
	result = got
	_set_options(left)

func cancel() -> void:
	_close()

func _sound(sound: String, volume: float) -> void:
	if is_inside_tree():
		Sounds.play(self, sound, volume)

# ---- screen ----

func open() -> void:
	if is_open:
		return
	is_open = true
	process_mode = Node.PROCESS_MODE_ALWAYS  # runs while the game is paused
	layer = 41  # over the stash sheet (40), under the menu (50)
	get_tree().paused = true
	var hud := _game_hud()
	if hud != null:
		_was_hud_visible = hud.visible
		hud.visible = false
	_view = View.new()
	_view.setup(self)
	add_child(_view)
	if DisplayServer.get_name() != "headless":
		Input.mouse_mode = Input.MOUSE_MODE_CONFINED_HIDDEN  # your hand is the pointer

func _game_hud() -> CanvasLayer:
	var scene := get_tree().current_scene
	return scene.find_child("InteractHud", true, false) as CanvasLayer if scene != null else null

func _input(event: InputEvent) -> void:
	if not is_open:
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.physical_keycode == KEY_ESCAPE:
			cancel()
			get_viewport().set_input_as_handled()  # Esc must not also open the pause menu
	elif event is InputEventMouse:
		pointer = (_view.make_input_local(event) as InputEventMouse).position / _view.size
		if event is InputEventMouseButton and (event as InputEventMouseButton).button_index == MOUSE_BUTTON_LEFT:
			if (event as InputEventMouseButton).pressed:
				press(_view.option_at(pointer))
			else:
				release()

func _process(delta: float) -> void:
	if not is_open:
		return
	step(minf(delta, 0.05))
	if _view != null and is_open:
		_view.sync(delta)

func _notification(what: int) -> void:
	if what == NOTIFICATION_APPLICATION_FOCUS_OUT:  # a held button never comes back up
		release()

func _close() -> void:
	if _closed:
		return
	_closed = true
	if is_open:
		is_open = false
		if _view != null:
			_view.queue_free()
			_view = null
		var hud := _game_hud()
		if hud != null:
			hud.visible = _was_hud_visible
		get_tree().paused = false
		if DisplayServer.get_name() != "headless":
			Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	finished.emit()

func _exit_tree() -> void:
	if is_open:  # closed quietly, nothing consumed
		is_open = false
		get_tree().paused = false
