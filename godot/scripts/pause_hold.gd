# Holds this player's own hands while the world goes on (#675): in a game with friends a pause must not stop the tree, so only
# our keys are cut off. Polled actions are let go again before anybody reads them, and whatever listens for key presses in our
# place (player, bag, map, doors) is deafened until let_go(). The key bindings are not touched: the settings can change them.
extends Node

const Controls := preload("res://scripts/controls.gd")

var _deaf := []   # [node, was _input on, was _unhandled_input on, was _unhandled_key_input on]

func _init() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	process_priority = -1000
	process_physics_priority = -1000

func _ready() -> void:   # not in _init: Godot switches both on when the node becomes ready
	set_process(false)
	set_physics_process(false)

func holds() -> bool:
	return is_processing()

func take(player: Node) -> void:
	if holds():
		return
	set_process(true)
	set_physics_process(true)
	_drop_keys()
	if player == null:
		return
	var place := player
	while place.get_parent() != null and place.get_parent() != get_tree().root:
		place = place.get_parent()
	for n: Node in [place] + place.find_children("*", "", true, false):
		if n.is_processing_input() or n.is_processing_unhandled_input() or n.is_processing_unhandled_key_input():
			_deaf.append([n, n.is_processing_input(), n.is_processing_unhandled_input(), n.is_processing_unhandled_key_input()])
			n.set_process_input(false)
			n.set_process_unhandled_input(false)
			n.set_process_unhandled_key_input(false)

func let_go() -> void:
	set_process(false)
	set_physics_process(false)
	for d: Array in _deaf:
		if is_instance_valid(d[0]):
			d[0].set_process_input(d[1])
			d[0].set_process_unhandled_input(d[2])
			d[0].set_process_unhandled_key_input(d[3])
	_deaf = []

func _drop_keys() -> void:
	for d: Dictionary in Controls.defs():
		if Input.is_action_pressed(d["id"]):
			Input.action_release(d["id"])

func _process(_delta: float) -> void:
	_drop_keys()

func _physics_process(_delta: float) -> void:
	_drop_keys()
