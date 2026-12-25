# Which day shows which traces in the scrap collector's hideout (#1120), for a given world seed.
#   godot --headless --path godot -s res://tools/heat_traces_days.gd -- [seed=N] [days=N]
# Without seed= it takes the one of the save on this computer; days defaults to 30.
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const Traces := preload("res://scripts/depot6/depot6_heat_traces.gd")

func _initialize() -> void:
	_run.call_deferred()

func _run() -> void:
	var world_seed := int(root.get_node("GameState").state["worldSeed"])
	var days := 30
	for a in OS.get_cmdline_user_args():
		if String(a).begins_with("seed="):
			world_seed = int(String(a).substr(5))
		elif String(a).begins_with("days="):
			days = int(String(a).substr(5))
	var data := GameData.load_data("depot6/heat_traces")
	print("seed %d" % world_seed)
	for day in range(1, days + 1):
		var t := Traces.of(data, world_seed, day)
		print("day %3d  %-14s radio %-3s  strokes %d" % [day, t["set"], "yes" if t["radio"] else "no", t["marks"]])
	quit(0)
