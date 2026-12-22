# Something the player can look at and press E on ("[E] <prompt_text>" shows under the crosshair).
# The player's Interactor (scripts/interactor.gd) shoots a ray from the camera; this Area3D lives on its own
# physics layer (8, "interact") so only that ray ever sees it.
#
# How to use it from any script:
#   var it := Interactable.new()          # or preload("res://scripts/interactable.gd").new()
#   it.prompt_text = "Do piwnicy"         # shown as "[E] Do piwnicy"
#   it.hold_seconds = 0.8                 # 0 = used on the press; > 0 = hold E until the ring is full
#   it.add_box(Vector3(1.3, 2.2, 1.3))    # the area you must look at (centred on this node, or give an offset)
#   add_child(it)
#   it.used.connect(_on_used)
# Set `enabled = false` to hide it (e.g. an empty shelf). max_distance <= 0 means the default reach (data/godot_tuning.json "interact").
class_name Interactable
extends Area3D

signal used

@export var prompt_text := ""
@export var hold_seconds := 0.0
@export var max_distance := 0.0
@export var enabled := true
@export var usable_cuffed := false   # the few things cuffed hands may still use (#241): ways out, the bit of wire

# Set by the Interactor: true while the player's crosshair is on this one.
var is_aimed := false

const INTERACT_LAYER := 1 << 7  # layer 8

func _init() -> void:
	collision_layer = INTERACT_LAYER
	collision_mask = 0
	monitoring = false
	monitorable = true

func add_box(size: Vector3, offset := Vector3.ZERO) -> CollisionShape3D:
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	shape.position = offset
	add_child(shape)
	return shape
