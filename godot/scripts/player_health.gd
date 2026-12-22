# Your legs and arms (#762, first stage of #155): a child of the Player named "Health" (player.gd).
# Each zone has its own HP in GameState.state["health"] (a missing zone is full, so a new game heals everything).
# Saved, and each player keeps their own in a room (net_state.gd). A hit on a zone already at 0 goes to the other one.
# No numbers on screen: one short caption at the moment of injury, the rest is felt in how you move.
# Numbers: data/health.json. Test: test/fall_health_test.gd.
extends Node

const GameData := preload("res://scripts/game_data.gd")
const Caption := preload("res://scripts/world_caption.gd")

enum Level { HEALTHY, HURT, BAD }

var _cfg: Dictionary
var _caption: Caption
var _caption_left := 0.0

func _init() -> void:
	_cfg = GameData.load_data("health")

func _state() -> Node:
	return get_node("/root/GameState")

func max_hp(zone: String) -> float:
	return float(_cfg["ZONES"][zone])

func hp(zone: String) -> float:
	var saved: Dictionary = _state().state["health"]
	return clampf(float(saved.get(zone, max_hp(zone))), 0.0, max_hp(zone))

func level(zone: String) -> Level:
	var share := hp(zone) / max_hp(zone)
	if share <= float(_cfg["STATE"]["badAt"]):
		return Level.BAD
	return Level.HURT if share < float(_cfg["STATE"]["hurtBelow"]) else Level.HEALTHY

# What hurt legs leave of your speed (walking, running, crouching).
func speed_factor() -> float:
	return 1.0 - float(_cfg["LEGS"]["slowPerLevel"]) * level("legs")

# A landing from `drop` metres (from the highest point of the jump or fall). Whole metres above the limit cost extra.
func fell(drop: float) -> void:
	var fall: Dictionary = _cfg["FALL"]
	var over := drop - float(fall["fromM"])
	if over < 0.0:
		return
	hurt("legs", float(fall["damage"]) + float(fall["damagePerExtraM"]) * floorf(over))

func hurt(zone: String, amount: float) -> void:
	if hp(zone) <= 0.0:
		zone = "arms" if zone == "legs" else "legs"
	if hp(zone) <= 0.0:
		return  # both gone: going home is #765
	var saved: Dictionary = _state().state["health"]
	saved[zone] = maxf(0.0, hp(zone) - amount)
	_say(String(_cfg["CAPTION"][zone][level(zone)]))
	_state().save_game()  # quitting must not heal

func _say(text: String) -> void:
	if _caption == null:
		_caption = Caption.new()
		add_child(_caption)
		_caption.setup(_cfg["CAPTION"])
	_caption.write("", "", text)
	_caption.visible = true
	_caption_left = float(_cfg["CAPTION"]["seconds"])

func _process(delta: float) -> void:
	if _caption_left > 0.0:
		_caption_left -= delta
		if _caption_left <= 0.0:
			_caption.visible = false
