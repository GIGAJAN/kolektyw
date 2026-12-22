# A door to another place: walk into the trigger, or press E when close.
extends Area3D

@export var target := ""  # place id in Places
@export var use_distance := 1.8  # E works when you look at the door from within this many metres

const InteractableScript := preload("res://scripts/interactable.gd")

func _ready() -> void:
	body_entered.connect(_on_body_entered)
	# Look at the door and press E: the shapes of this area are the thing to look at.
	var it := InteractableScript.new()
	it.prompt_text = "Przejdź"
	it.max_distance = use_distance
	it.usable_cuffed = true  # a way out
	for child in get_children():
		if child is CollisionShape3D:
			var shape := CollisionShape3D.new()
			shape.shape = (child as CollisionShape3D).shape
			shape.transform = (child as CollisionShape3D).transform
			it.add_child(shape)
	add_child(it)
	it.used.connect(func() -> void: get_node("/root/Places").go(target))

func _on_body_entered(body: Node3D) -> void:
	if body is CharacterBody3D:
		get_node("/root/Places").go(target)
