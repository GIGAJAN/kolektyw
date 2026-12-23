# The electronics bench (port of src/cellar/electronicsBench.js): look at it, press E, the view comes down to the bench top, you pick
# what to open up and take it apart (dismantle_minigame.gd). Then the next one, until Esc or nothing is left.
# Baked into the cellar by tools/bake_place.gd (place_setup.json "cellar" -> "stations" -> "electronics"), where the table is already
# in the look. Another place hosts it with `with_model = true`, which brings the table itself (front, where you stand, faces -x).
# Not ported: generator fuel / "no power" note for bench level 3 (there is no power module in Godot yet, as the strip bench).
extends Node3D

const Proc := preload("res://scripts/cellar_processing.gd")
const InteractableScript := preload("res://scripts/interactable.gd")
const WorkHudScript := preload("res://scripts/work_hud.gd")
const MinigameScript := preload("res://scripts/dismantle_minigame.gd")
const Model := preload("res://scripts/dismantle_model.gd")
const LevelLook := preload("res://scripts/station_upgrades.gd")

@export var box_centre := Vector3(0.0, 0.6, 0.0)
@export var box_size := Vector3(0.62, 1.2, 1.3)
@export var max_distance := 2.4
@export var with_model := false

var job: Dictionary = {}  # {done, got} while working, empty otherwise
var _gs: Node
var _hud: CanvasLayer
var _game: CanvasLayer
var _it: Interactable

func _ready() -> void:
	_gs = get_node("/root/GameState")
	_hud = WorkHudScript.new()
	add_child(_hud)
	if with_model:
		add_child(Model.bench_prop())
	_it = InteractableScript.new()
	_it.prompt_text = "Rozbierz elektronikę (lutownica i śrubokręt)"
	_it.max_distance = max_distance
	_it.position = box_centre
	_it.add_box(box_size)
	add_child(_it)
	_it.used.connect(_on_used)
	var turn := -PI * 0.5 if box_size.x > box_size.z else 0.0  # the cellar's table stands along x, you north of it
	LevelLook.add_on(self, "electronicsBench", Transform3D(Basis(Vector3.UP, turn), Vector3(box_centre.x, 0.846, box_centre.z)), LevelLook.solder_kit.bind(-0.24 if turn != 0.0 else 0.46))

func _on_used() -> void:
	if not job.is_empty():
		return
	if Proc.dismantle_options(_gs).is_empty():
		_hud.message("Nie masz elektroniki do rozebrania. Szukaj radiotelewizorów i płyt na wyprawach.", Palette.TEXT_PAPER)
		return
	job = {"done": 0, "got": {}}
	_next(true)

func _next(intro := false) -> void:
	var options := Proc.dismantle_options(_gs)
	if options.is_empty():
		_finish_job()
		return
	_game = MinigameScript.new()
	add_child(_game)
	_game.offer(_gs, options)
	_game.finished.connect(_on_result)
	_game.open(intro)

func _on_result(result: Dictionary) -> void:
	if _game != null:
		_game.queue_free()
		_game = null
	if result.is_empty():  # Esc: nothing consumed, the job ends
		_finish_job()
		return
	if Proc.dismantle(_gs, String(result["item"]), result["yields"]):
		Proc.add_up(job["got"], result["yields"])
		job["done"] = int(job["done"]) + 1
		_gs.save_game()
	_next.call_deferred()

func _finish_job() -> void:
	if job.is_empty():
		return
	var n := int(job["done"])
	if n > 0:
		_hud.message("Rozebrano %d szt. → %s" % [n, Proc.yields_text(job["got"])], Palette.TEXT_PAPER)
	job = {}

func _exit_tree() -> void:
	if _game != null and is_instance_valid(_game):
		_game.is_open = false  # leaving the place: finished pieces are done, the one on the bench stays yours
		get_tree().paused = false
	if not job.is_empty() and _gs != null:
		_finish_job()
