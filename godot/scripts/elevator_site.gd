# The space elevator build site in the courtyard (port of src/cellar/elevatorSite.js): the look, and E at the site opens the
# build panel (elevator_panel.gd, donating logic in elevator_logic.gd). The stage is read from the save when the place loads.
# bake_place.gd adds this node to the courtyard (place_setup.json "elevatorSite"). Under it:
#   Look      = places/courtyard/elevator_site.glb: every part of the site, one top-level node per part
#   Colliders = StaticBody3D per box the JS site makes solid, with meta "from_stage" (the stage it appears at)
# `stage` is what the JS game keeps in state.elevator.stage (GameState.state["elevator"]["stage"]): 0 = marked ground and a junk pile (a new game),
# 1 foundation, 2 tower, 3 power, 4 tether, 5 control, 6 launch (capsule on its platform). Parts of stage n show for stage >= n.
# Debug builds only: F6 steps through stages 0..6 so every stage can be looked at.
extends Node3D

const GameData := preload("res://scripts/game_data.gd")
const PaletteScript := preload("res://scripts/palette.gd")
const InteractableScript := preload("res://scripts/interactable.gd")
const PanelScript := preload("res://scripts/elevator_panel.gd")
const WorkHudScript := preload("res://scripts/work_hud.gd")
const Elevator := preload("res://scripts/elevator_logic.gd")
const Growth := preload("res://scripts/elevator_growth.gd")

const LAST_STAGE := 6
# Top-level node names in the glb (set in src/cellar/elevatorSite.js): "Marking" only for stage 0, "Junk" always, "StageN_*" from N on.
const NAME_RE := "^(Marking|Junk|Stage(\\d)_\\w+)$"

@export_range(0, 6) var stage := 0:
	set = set_stage

var _parts: Array[Dictionary] = []   # { node, from, until }
var panel: Node            # the build panel (elevator_panel.gd)
var _label: Label
var _hud: CanvasLayer
var _ready_done := false
var growth: Node            # elevator_growth.gd while a finished stage is rising (#990), else null
var _saved := 0            # the stage in the save when it was last looked at

func _ready() -> void:
	var gs := get_node_or_null("/root/GameState")
	if gs != null:
		stage = clampi(int(gs.state["elevator"]["stage"]), 0, LAST_STAGE)  # a saved game keeps its tower
	var re := RegEx.new()
	re.compile(NAME_RE)
	var look := get_node_or_null("Look")
	if look != null:
		for n in look.find_children("*", "Node3D", true, false):
			var hit := re.search(String(n.name))
			if hit == null:
				continue
			var from := 0
			var until := LAST_STAGE
			if hit.get_string(1) == "Marking":
				until = 0
			elif hit.get_string(2) != "":
				from = int(hit.get_string(2))
			_parts.append({"node": n, "from": from, "until": until})
	if OS.is_debug_build():
		var hud := CanvasLayer.new()
		hud.add_to_group("debug_hud")  # the menu hides it while open
		hud.layer = 2  # above the retro pass, so the text stays crisp
		add_child(hud)
		_label = Label.new()
		_label.add_theme_color_override("font_color", PaletteScript.TEXT_PAPER)
		_label.add_theme_color_override("font_outline_color", PaletteScript.PANEL_DARK)
		_label.add_theme_constant_override("outline_size", 6)
		_label.add_theme_font_size_override("font_size", 16)
		_label.position = Vector2(16, 12)
		hud.add_child(_label)
	_build_interaction()
	_saved = _stage_in_save()
	_ready_done = true
	_apply()

func _stage_in_save() -> int:
	var gs := get_node_or_null("/root/GameState")
	return clampi(int(gs.state["elevator"]["stage"]), 0, LAST_STAGE) if gs != null else stage

# A friend in the room finished a stage: it rises here too, without going out and in. Your own shows when the board closes.
func _process(_delta: float) -> void:
	var now := _stage_in_save()
	if now != _saved and not panel.get("is_open"):
		_saved = now
		grow_to(now)

# Where E opens the build panel: { at = middle, box = size }. Here the same box as the JS siteHit: slab x slab x 3 m, centred on
# the slab. The site on the allotments (plots/plots_elevator.gd, #831) has its bench there instead.
func _station() -> Dictionary:
	var cfg: Dictionary = GameData.load_data("courtyard")["SITE"]
	return {"at": Vector3(float(cfg["x"]), 1.5, float(cfg["z"])), "box": Vector3(float(cfg["slab"]), 3.0, float(cfg["slab"]))}

# What is said when the last stage is done.
func _finished_text() -> String:
	return "Wieża stoi. Kapsuła czeka na podwórku."

func _build_interaction() -> void:
	var station := _station()
	panel = PanelScript.new()
	panel.name = "ElevatorPanel"
	add_child(panel)
	panel.stage_completed.connect(_on_stage_completed)
	_hud = WorkHudScript.new()
	add_child(_hud)
	var it := InteractableScript.new()
	it.prompt_text = "Plac budowy windy"
	it.max_distance = 4.5
	it.position = station["at"]
	it.add_box(station["box"])
	add_child(it)
	it.used.connect(panel.open)

# A stage was completed: the site grows, and a short message says which one (the JS banner).
func _on_stage_completed(new_stage: int) -> void:
	grow_to(new_stage)
	var done := Elevator.stages()[new_stage - 1] as Dictionary
	var text := "Etap ukończony: %s" % done["name"]
	if new_stage < Elevator.stages().size():
		text += " · Następny: %s" % (Elevator.stages()[new_stage] as Dictionary)["name"]
	else:
		text += " · " + _finished_text()
	_hud.message(text, PaletteScript.GOOD_GREEN)

# Shows the stage as it stands, at once.
func set_stage(value: int) -> void:
	_stop_growth()
	stage = clampi(value, 0, LAST_STAGE)
	if _ready_done:
		_apply()

# One stage up while you are here: it rises part by part (#990). A second one in the meantime puts the first in place at once
# and then rises itself. Anything else (a load, a reset, two at once) just shows.
func grow_to(value: int) -> void:
	if value == stage:
		return
	if not _ready_done or value != stage + 1:
		set_stage(value)
		return
	_stop_growth()
	stage = clampi(value, 0, LAST_STAGE)
	var g: Node = Growth.new()
	g.name = "Growth"
	growth = g
	add_child(g)
	_apply()
	var parts := _parts.filter(func(p: Dictionary) -> bool: return int(p["from"]) == stage).map(func(p: Dictionary) -> Node: return p["node"])
	var bodies: Array = []
	var colliders := get_node_or_null("Colliders")
	if colliders != null:
		bodies = colliders.get_children().filter(func(b: Node) -> bool: return int(b.get_meta("from_stage", 0)) == stage)
	g.landed.connect(_apply)
	g.tree_exiting.connect(func() -> void:
		if growth == g:
			growth = null)
	if parts.is_empty():
		_stop_growth()
		_apply()
	else:
		g.begin(self, parts, bodies, GameData.load_data("plots/elevator")["grow"])

func _stop_growth() -> void:
	if growth != null:
		var g := growth
		growth = null
		g.finish()

# The stage that is wholly there: one less while the new one is still rising.
func built_stage() -> int:
	return stage - 1 if growth != null and not growth.done else stage

func _apply() -> void:
	for p in _parts:
		(p["node"] as Node3D).visible = stage >= int(p["from"]) and stage <= int(p["until"])
	var colliders := get_node_or_null("Colliders")
	if colliders != null:
		for body in colliders.get_children():
			var on: bool = stage >= int(body.get_meta("from_stage", 0)) and not (growth != null and growth.holds(body))
			for shape in body.get_children():
				if shape is CollisionShape3D:
					(shape as CollisionShape3D).set_deferred("disabled", not on)
	if _label != null:
		_label.text = "WINDA, etap %d z %d: %s   [F6 = następny etap]" % [stage, LAST_STAGE, _stage_name()]

func _stage_name() -> String:
	if stage == 0:
		return "wytyczony plac i złom"
	var stages := GameData.load_data("elevator")["ELEVATOR_STAGES"] as Array
	return String((stages[stage - 1] as Dictionary)["name"])

func _input(event: InputEvent) -> void:
	if not OS.is_debug_build() or not (event is InputEventKey):
		return
	var k := event as InputEventKey
	if k.pressed and not k.echo and k.physical_keycode == KEY_F6:
		set_stage((stage + 1) % (LAST_STAGE + 1))
