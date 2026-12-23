# Your own watch (#676, #952). Hold "watch" anywhere and the arm comes up showing the time of day; WorldClock makes that one
# (no `run`). In a raid the RaidRun makes its own, which shows the time left instead:
# The raid's time is read from your own watch: hold "watch" (data/controls.json) and the left arm comes up, the same arm as in
# the pause (wristwatch_view.gd) without the words; let go and it goes down. Near the end it comes up by itself (data/wristwatch.json
# `raid.auto`). Nothing stops: you walk on. One arm, one job: while the key is held nothing can be thrown, and a throw already being
# wound up, a ladder, cuffs or a dressing keep the arm down (what should have come up by itself then waits for a free hand).
# A child of RaidRun, which owns the time; it only shows run.time_left(). Test: test/raid_watch_test.gd.
extends CanvasLayer

const View := preload("res://scripts/wristwatch_view.gd")
const GameData := preload("res://scripts/game_data.gd")

var view: View
var run: Node              # RaidRun, or null: the everyday watch, which shows the time of day
var _cfg: Dictionary
var _due := {}             # index in `auto` -> true: it has come up for this one
var _auto := 0.0           # seconds it still stays up by itself
var _gs: Node
var _blocked: Node = null  # the Throwing we keep still

func _ready() -> void:
	layer = 2   # with the HUD: menus cover it and the pause (its own arm) hides it
	add_to_group("watches")
	_gs = get_node("/root/GameState")
	_cfg = GameData.load_data("wristwatch")["WRISTWATCH"]["raid"]
	view = View.new()
	view.change = _cfg["pose"]
	view.shade = float(_cfg["shade"])
	add_child(view)
	_show()

func _exit_tree() -> void:
	_block(null)

# Tests and the debug key put time back on the clock: what has already happened may happen again.
func rewind(left: float) -> void:
	for i: int in _due.keys():
		if left > float(_cfg["auto"][i]["at"]):
			_due.erase(i)
	_auto = 0.0

func _process(delta: float) -> void:
	var player := get_tree().get_first_node_in_group("player")
	var hand := _hand_is_free(player)
	var held := hand and InputMap.has_action("watch") and Input.is_action_pressed("watch")
	if hand and run != null and run.running:
		var left: float = run.time_left()
		for i in (_cfg["auto"] as Array).size():
			var a: Dictionary = _cfg["auto"][i]
			if left <= float(a["at"]) and not _due.has(i):
				_due[i] = true
				_auto = maxf(_auto, float(a["seconds"]))
	if hand:
		_auto = maxf(0.0, _auto - delta)
	var up := hand and (held or _auto > 0.0)
	if up != view.is_up():
		if up:
			view.fit()   # "Styl retro" may have been switched since the last look
		view.raise(up)
	_block(player.get_node_or_null("Throwing") if held else null)
	if view.k > 0.0:
		_show()

func _show() -> void:
	if run == null:
		view.show_time(float(_gs.state["minutes"]))
	else:
		view.watch.show_left(run.time_left(), float(_gs.state["minutes"]))

func _hand_is_free(player: Node) -> bool:
	if player == null or not _my_turn(player) or not visible or player.get("hands_free") == false or player.get("ladder_active") == true:
		return false
	var health := player.get_node_or_null("Health")
	if health != null and health.get("using") != "":
		return false
	var throwing := player.get_node_or_null("Throwing")
	return throwing == null or not throwing.get("holding")

# One arm: a running raid's watch has it; the everyday one also stays down while you look through another camera (a thing you
# walked up to) or your input is taken away (the map, a knock-out).
func _my_turn(player: Node) -> bool:
	if run != null:
		return run.running
	for other in get_tree().get_nodes_in_group("watches"):
		if other != self and other.run != null and other.run.running:
			return false
	var eye := get_viewport().get_camera_3d()
	return player.can_process() and player.is_processing_input() and (eye == null or player.is_ancestor_of(eye))

# Keeps `throwing` still (null = lets it go again; a throw key that went down meanwhile has to be pressed anew).
func _block(throwing: Node) -> void:
	if throwing == _blocked:
		return
	if is_instance_valid(_blocked):
		_blocked.call("cancel")
		_blocked.set_process(true)
	_blocked = throwing
	if throwing != null:
		throwing.set_process(false)
