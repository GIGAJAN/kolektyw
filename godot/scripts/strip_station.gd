# The cable-stripping bench in the cellar (port of src/cellar/stripStation.js; the model is baked in the cellar .glb): look at it, press E,
# your cables are stripped one by one (copper-richest first) in a minigame on the bench top (strip_minigame.gd). Slow, but the copper comes out bright
# (best price) and there is no smoke. Esc in the minigame stops the job; what is done stays done.
# Not ported yet: generator fuel / "no power" note for bench level 3 (there is no power module in Godot yet).
# Baked into the cellar by tools/bake_place.gd (place_setup.json "cellar" -> "stations" -> "strip").
extends Node3D

const Proc := preload("res://scripts/cellar_processing.gd")
const InteractableScript := preload("res://scripts/interactable.gd")
const WorkHudScript := preload("res://scripts/work_hud.gd")
const MinigameScript := preload("res://scripts/strip_minigame.gd")
const LevelLook := preload("res://scripts/station_upgrades.gd")

# The bench model and its collider are already baked into the cellar .glb / place.json (JS: x 3.65, z -1.4, east wall,
# long side along z, the vise side faces -x where the player stands); this node only adds the interaction.
@export var box_centre := Vector3(3.65, 0.6, -1.4)
@export var box_size := Vector3(1.1, 1.2, 1.6)
@export var max_distance := 2.4

var job: Dictionary = {}  # {done, got} while stripping, empty otherwise
var _gs: Node
var _hud: CanvasLayer
var _game: CanvasLayer
var _it: Interactable

func _ready() -> void:
	_gs = get_node("/root/GameState")
	_hud = WorkHudScript.new()
	add_child(_hud)
	_it = InteractableScript.new()
	_it.prompt_text = "Zdejmij izolację (wolno, ale miedź błyszcząca)"
	_it.max_distance = max_distance
	_it.position = box_centre
	_it.add_box(box_size)
	add_child(_it)
	_it.used.connect(_on_used)
	LevelLook.add_on(self, "strippingBench", Transform3D(Basis.IDENTITY, box_centre + Vector3(-0.285, 0.265, 0.13)), LevelLook.stripper)

func _on_used() -> void:
	if not job.is_empty():
		return
	if not Proc.has_cables(_gs):
		var text := "Nie masz kabli do odizolowania. Przywieź je z wyprawy."
		if Proc.bag_has_cables(_gs):
			text += " Najpierw rozpakuj torbę do szafy."
		_hud.message(text, Palette.TEXT_PAPER)
		return
	job = {"done": 0, "got": {}}
	_next()

func _next() -> void:
	var item := Proc.next_cable_to_strip(_gs)
	if item == "":
		_finish_job()
		return
	_game = MinigameScript.new()
	add_child(_game)
	_game.setup(_gs, item)
	_game.finished.connect(_on_result.bind(item))
	_game.open(int(job["done"]) == 0)

func _on_result(result: Dictionary, item: String) -> void:
	if _game != null:
		_game.queue_free()
		_game = null
	if result.is_empty():  # Esc: nothing consumed, the job ends
		_finish_job()
		return
	Proc.add_up(job["got"], Proc.strip_with_result(_gs, item, result))
	job["done"] = int(job["done"]) + 1
	_next.call_deferred()  # the next cable, until Esc or none left

func _finish_job() -> void:
	if job.is_empty():
		return
	var n := int(job["done"])
	if n > 0:
		_hud.message("Odizolowano %d %s → %s" % [n, Proc.pieces_word(n), Proc.metals_text(job["got"])], Palette.COPPER)
		_gs.save_game()
	job = {}

func _exit_tree() -> void:
	if _game != null and is_instance_valid(_game):
		_game.is_open = false  # leaving the cellar: no more pausing, what is done stays done
	if not job.is_empty() and _gs != null:
		_finish_job()
