# The torch and anvil (port of src/cellar/scrapStation.js): look at it, press E, the view comes down to the anvil, you choose the
# scrap and hold the left button on it; the torch and hammer then work by themselves and the metal goes to the stock. The old game
# has no minigame here, only this timed action (scrap_minigame.gd).
# Baked into the cellar by tools/bake_place.gd (place_setup.json "cellar" -> "stations" -> "scrap"), where the anvil is already in
# the look. Another place hosts it with `with_model = true`, which brings the anvil itself.
# Not ported: generator fuel / "without power" numbers (no power module in Godot yet, as the other benches), the level-2 hood.
extends Node3D

const Proc := preload("res://scripts/cellar_processing.gd")
const InteractableScript := preload("res://scripts/interactable.gd")
const WorkHudScript := preload("res://scripts/work_hud.gd")
const GameScript := preload("res://scripts/scrap_minigame.gd")
const Model := preload("res://scripts/scrap_model.gd")
const LevelLook := preload("res://scripts/station_upgrades.gd")

@export var box_centre := Vector3(0.0, 0.6, 0.0)
@export var box_size := Vector3(0.62, 1.2, 1.1)
@export var max_distance := 2.4
@export var with_model := false

var done: Dictionary = {}  # {kg, metals, heat} added up while the view is open
var _gs: Node
var _hud: CanvasLayer
var _game: CanvasLayer
var _it: Interactable

func _ready() -> void:
	_gs = get_node("/root/GameState")
	_hud = WorkHudScript.new()
	add_child(_hud)
	if with_model:
		var prop := Model.anvil_prop()
		add_child(prop)
		LevelLook.watch(self, "scrapStation", Model.set_level_look.bind(prop))
	else:  # the cellar: the anvil is in the look, you stand at its +x
		LevelLook.add_on(self, "scrapStation", Transform3D(Basis.IDENTITY, Vector3(box_centre.x + 0.06, 0.0, box_centre.z - 0.15)), Model.extras)
	_it = InteractableScript.new()
	_it.prompt_text = "Przerób złom na metal (palnik i kowadło)"
	_it.max_distance = max_distance
	_it.position = box_centre
	_it.add_box(box_size)
	add_child(_it)
	_it.used.connect(_on_used)

func _on_used() -> void:
	if _game != null:
		return
	var options := Proc.scrap_options(_gs)
	if options.is_empty():
		_hud.message("Nie masz złomu do przerobienia. Wyciągnij go z hałd na rajdach.", Palette.TEXT_PAPER)
		return
	done = {"kg": 0.0, "metals": {}, "heat": 0.0}
	_game = GameScript.new()
	add_child(_game)
	_game.offer(_gs, options)
	_game.worked.connect(_on_worked)
	_game.finished.connect(_on_closed)
	_game.open()

# One run of the torch is over: the scrap is used up now, not before (Esc earlier takes nothing).
func _on_worked(batch: Array) -> void:
	var got := Proc.scrap_batch(_gs, batch, _on_agreed)
	_game.show_result(got, Proc.scrap_options(_gs))

# Alone or hosting this comes at once; a guest hears it when the host has answered. "No" = nothing was used up.
func _on_agreed(got: Dictionary, ok: bool) -> void:
	if _game == null:  # he has already stepped away from the anvil
		if ok:
			_hud.message(Proc.scrap_text(got), Palette.TEXT_PAPER)
	elif ok:
		done["kg"] = float(done["kg"]) + float(got["kg"])
		done["heat"] = float(done["heat"]) + float(got["heat"])
		Proc.add_up(done["metals"], got["metals"])
	else:
		_game.show_result({}, Proc.scrap_options(_gs))

func _on_closed() -> void:
	if _game != null:
		_game.queue_free()
		_game = null
	if float(done.get("kg", 0.0)) > 0.0:
		_hud.message(Proc.scrap_text(done), Palette.TEXT_PAPER)
	done = {}

func _exit_tree() -> void:
	if _game != null and is_instance_valid(_game):
		_game.is_open = false  # leaving the place: what is still on the anvil stays yours
		get_tree().paused = false
