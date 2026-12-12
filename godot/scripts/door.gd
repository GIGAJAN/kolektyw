# A door to another place: walk into the trigger, or press E when close.
extends Area3D

@export var target := ""  # place id in Places
@export var use_distance := 1.8  # E works within this many metres of the door

func _ready() -> void:
	body_entered.connect(_on_body_entered)

func _on_body_entered(body: Node3D) -> void:
	if body is CharacterBody3D:
		get_node("/root/Places").go(target)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo and event.physical_keycode == KEY_E:
		var player := get_tree().current_scene.get_node_or_null("Player") as Node3D
		if player != null and player.global_position.distance_to(global_position) <= use_distance:
			get_node("/root/Places").go(target)
