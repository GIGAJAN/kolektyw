# The space elevator's progress (port of src/elevator.js). Pure logic, every function takes the GameState node.
# Saved in state.elevator = { stage, donated }:
#   stage   = index of the stage being built (stage count = finished). Equal to the build site's look stage (elevator_site.gd).
#   donated = what is already put into the current stage: { "steel": 12.0, "money": 500 }
# Stages and their needs: data/elevator.json. Completing a stage adds its Heat (courtyard.js onStageComplete + heat.js addHeat).
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")

static func stages() -> Array:
	return GameData.load_data("elevator")["ELEVATOR_STAGES"] as Array

static func stage_index(gs: Node) -> int:
	return int(gs.state["elevator"]["stage"])

static func is_finished(gs: Node) -> bool:
	return stage_index(gs) >= stages().size()

# The capsule has been sent off (#867).
static func is_launched(gs: Node) -> bool:
	return bool(gs.state["elevator"].get("launched", false))

# The stage being built ({} when finished).
static func current_stage(gs: Node) -> Dictionary:
	var i := stage_index(gs)
	return stages()[i] as Dictionary if i < stages().size() else {}

static func donated(gs: Node, id: String) -> float:
	return float(gs.state["elevator"]["donated"].get(id, 0.0))

# What the current stage still needs: { "steel": 180.0 } (empty when nothing is missing).
static func still_needed(gs: Node) -> Dictionary:
	var left := {}
	var stage := current_stage(gs)
	if stage.is_empty():
		return left
	for id in (stage["needs"] as Dictionary).keys():
		var missing := float(stage["needs"][id]) - donated(gs, String(id))
		if missing > 1e-9:
			left[id] = missing
	return left

static func have(gs: Node, id: String) -> float:
	return float(gs.state["money"]) if id == "money" else float(gs.state["metals"].get(id, 0.0))

# How much of `id` you could put in right now (limited by what you have and what is missing).
static func can_donate(gs: Node, id: String) -> float:
	var missing := float(still_needed(gs).get(id, 0.0))
	return maxf(0.0, minf(missing, have(gs, id)))

# Puts up to `amount` of metal (or money) into the current stage. Returns what was used.
# Completes the stage (stage + 1, Heat) when nothing is missing any more. Does not save: the caller does.
static func donate(gs: Node, id: String, amount := INF) -> float:
	var use := minf(amount, can_donate(gs, id))
	if use <= 0.0:
		return 0.0
	if id == "money":
		gs.state["money"] = int(gs.state["money"]) - roundi(use)
	elif not gs.remove_metal(id, use):
		return 0.0
	gs.state["elevator"]["donated"][id] = donated(gs, id) + use
	if still_needed(gs).is_empty():
		_complete_stage(gs)
	return use

static func _complete_stage(gs: Node) -> void:
	var stage := current_stage(gs)
	gs.state["elevator"]["stage"] = stage_index(gs) + 1
	gs.state["elevator"]["donated"] = {}
	gs.state["heat"] = clampf(float(gs.state["heat"]) + float(stage.get("heat", 0.0)), 0.0, 100.0)
