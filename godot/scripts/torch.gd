# The torch as its own object (scenes/torch.tscn): the mesh (built in code by fp_hand.gd's torch builder, ~25 cm long, ~4 cm barrel)
# and a Grip marker. It never leaves the hand: fp_arms.gd parents it and lines the Grip marker up with the palm on the right hand bone.
# The light it gives is the player's flashlight, so the object has no beam and no body of its own.
extends Node3D

const FpHand := preload("res://scripts/fp_hand.gd")
const BASE_RADIUS := 0.0175       # the barrel radius of the built torch (19 cm long, 3.5 cm thick)
const SCALE := 1.3                # default size: ~25 cm long, ~4.5 cm thick
const LENGTH := 1.3               # the length scale stays ~25 cm whatever the barrel radius (fp_arms.gd sets the radius from the fist it measures)
const GRIP_UNIT := 0.023          # the Grip marker (per unit scale): a bit behind the middle of the barrel, where the fist closes
const BUTT_Z := 0.078             # the built torch spans z = +0.078 (tail) .. -0.1155 (lens face), per unit scale
const LENS_Z := -0.1155

var _lens: Node3D
var _mesh: Node3D
var _scale := SCALE

func _ready() -> void:
	var m := FpHand.new()
	m.torch_only = true
	m.name = "Mesh"
	m.scale = Vector3(SCALE, SCALE, LENGTH)
	add_child(m)
	_mesh = m
	_lens = m.get("_lens_marker") as Node3D
	var grip := Marker3D.new()
	grip.name = "Grip"
	grip.position = Vector3(0.0, 0.0, GRIP_UNIT * LENGTH)
	add_child(grip)
	set_barrel_radius(BASE_RADIUS * SCALE)

func grip_position() -> Vector3:
	return $Grip.position

func lens_position() -> Vector3:
	return _lens.global_position

## The torch is rebuilt at this barrel radius (everything scales with it): mesh and Grip marker.
func set_barrel_radius(r: float) -> void:
	_scale = r / BASE_RADIUS
	_mesh.scale = Vector3(_scale, _scale, LENGTH)
	$Grip.position = Vector3(0.0, 0.0, GRIP_UNIT * LENGTH)

## Distances along the torch axis from the Grip marker toward the lens: [tail end, lens end] (tail is negative).
func extent_from_grip() -> Vector2:
	var gz := GRIP_UNIT * LENGTH
	return Vector2(gz - BUTT_Z * LENGTH, gz - LENS_Z * LENGTH)
