# The torch as its own physical object (scenes/torch.tscn): a RigidBody3D with a collision cylinder, the mesh (built in code by fp_hand.gd's
# torch builder, ~25 cm long, ~4 cm barrel) and a Grip marker. The hand HOLDS it: fp_arms.gd parents it to a BoneAttachment3D on the right
# hand bone and lines the Grip marker up with the palm. While held it is frozen (kinematic) and collides with nothing, because the hands
# are a view model and the torch must never push the player. Dropped, it is a normal body on its own layer (it hits the world, not the player).
extends RigidBody3D

const FpHand := preload("res://scripts/fp_hand.gd")
const BASE_RADIUS := 0.0175       # the barrel radius of the built torch (19 cm long, 3.5 cm thick)
const SCALE := 1.3                # default size: ~25 cm long, ~4.5 cm thick
const LENGTH := 1.3               # the length scale stays ~25 cm whatever the barrel radius (fp_arms.gd sets the radius from the fist it measures)
const WORLD_LAYER := 1 << 5       # collision layer 6: the dropped torch; the player (mask 1) does not collide with it
const GRIP_UNIT := 0.023          # the Grip marker (per unit scale): a bit behind the middle of the barrel, where the fist closes
const BUTT_Z := 0.078             # the built torch spans z = +0.078 (tail) .. -0.1155 (lens face), per unit scale
const LENS_Z := -0.1155
const PICKUP_DISTANCE := 2.2

var held := true
var _beam: SpotLight3D
var _lens: Node3D
var _mesh: Node3D
var _shape: CollisionShape3D
var _scale := SCALE

func _ready() -> void:
	var m := FpHand.new()
	m.torch_only = true
	m.name = "Mesh"
	m.scale = Vector3(SCALE, SCALE, LENGTH)
	add_child(m)
	_mesh = m
	_shape = get_node_or_null("CollisionShape3D") as CollisionShape3D
	_lens = m.get("_lens_marker") as Node3D
	var grip := Marker3D.new()
	grip.name = "Grip"
	grip.position = Vector3(0.0, 0.0, GRIP_UNIT * LENGTH)
	add_child(grip)
	# The beam of the dropped torch (the held one uses the player's flashlight light).
	_beam = SpotLight3D.new()
	_beam.name = "Beam"
	_beam.light_color = Palette.TORCH_BULB
	_beam.light_energy = 4.0
	_beam.spot_range = 14.0
	_beam.spot_angle = 24.0
	_beam.position = Vector3(0.0, 0.0, -0.152)
	# A SpotLight3D shines along its own -Z, and the lens side of the torch is -Z too: no turn needed.
	add_child(_beam)
	set_held(held)
	set_barrel_radius(BASE_RADIUS * SCALE)

func grip_position() -> Vector3:
	return $Grip.position

func lens_position() -> Vector3:
	return _lens.global_position

# Held: frozen, no collisions, no own beam. Dropped: a normal body that falls and rolls, with its own beam.
func set_held(h: bool) -> void:
	held = h
	freeze = h
	freeze_mode = RigidBody3D.FREEZE_MODE_KINEMATIC
	collision_layer = 0 if h else WORLD_LAYER
	collision_mask = 0 if h else 1
	_beam.visible = not h

## The torch is rebuilt at this barrel radius (everything scales with it): mesh, collision cylinder, Grip marker, beam.
func set_barrel_radius(r: float) -> void:
	_scale = r / BASE_RADIUS
	_mesh.scale = Vector3(_scale, _scale, LENGTH)
	$Grip.position = Vector3(0.0, 0.0, GRIP_UNIT * LENGTH)
	_beam.position = Vector3(0.0, 0.0, (LENS_Z - 0.002) * LENGTH)
	if _shape != null:
		var cyl := _shape.shape as CylinderShape3D
		cyl.radius = r
		cyl.height = (BUTT_Z - LENS_Z) * LENGTH
		_shape.position = Vector3(0.0, 0.0, (BUTT_Z + LENS_Z) * 0.5 * LENGTH)

## Distances along the torch axis from the Grip marker toward the lens: [tail end, lens end] (tail is negative).
func extent_from_grip() -> Vector2:
	var gz := GRIP_UNIT * LENGTH
	return Vector2(gz - BUTT_Z * LENGTH, gz - LENS_Z * LENGTH)
