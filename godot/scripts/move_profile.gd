# Which set of movement numbers the player uses (#1074): data/player.json PLAYER, with MOVE_PROFILES[<name>] laid over it.
# "classic" overrides nothing (the game as it was); "thief" is the Thief / Dishonored feel. Picked, first match wins:
# Engine meta "move_profile" (tests, the video tool), `-- move=classic` on the command line, "moveProfile" in player.json ("thief").
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")

static func active() -> String:
	if Engine.has_meta("move_profile"):
		return String(Engine.get_meta("move_profile"))
	for a in OS.get_cmdline_user_args():
		if a.begins_with("move="):
			return a.substr(5)
	return String(GameData.load_data("player").get("moveProfile", "classic"))

static func numbers() -> Dictionary:
	var data: Dictionary = GameData.load_data("player")
	var out: Dictionary = (data["PLAYER"] as Dictionary).duplicate()
	var profiles: Dictionary = data["MOVE_PROFILES"]
	var name := active()
	if not profiles.has(name):
		push_warning("unknown move profile '%s', using classic" % name)
	out.merge(profiles.get(name, {}) as Dictionary, true)
	return out
