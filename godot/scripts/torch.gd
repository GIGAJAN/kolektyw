# The torch as its own physical object (scenes/torch.tscn): a RigidBody3D with a collision cylinder, the mesh (built in code by fp_hand.gd's
# torch builder, ~25 cm long, ~4 cm barrel) and a Grip marker. The hand HOLDS it: fp_arms.gd parents it to a BoneAttachment3D on the right
# hand bone and lines the Grip marker up with the palm. While held it is frozen (kinematic) and collides with nothing, because the hands
# are a view model and the torch must never push the player. Dropped, it is a normal body on its own layer (it hits the world, not the player).
extends RigidBody3D

const FpHand := preload("res://scripts/fp_hand.gd")
const SCALE := 1.3                # the built torch is 19 cm long and 3.5 cm thick; this makes ~25 cm and ~4.5 cm
const WORLD_LAYER := 1 << 5       # collision layer 6: the dropped torch; the player (mask 1) does not collide with it
const GRIP_Z := 0.03              # the Grip marker: a bit behind the middle of the barrel, where the fist closes
const PICKUP_DISTANCE := 2.2

var held := true
var _beam: SpotLight3D
var _lens: Node3D

func _ready() -> void:
	var m := FpHand.new()
	m.torch_only = true
	m.name = "Mesh"
	m.scale = Vector3.ONE * SCALE
	add_child(m)
	_lens = m.get("_lens_marker") as Node3D
	var grip := Marker3D.new()
	grip.name = "Grip"
	grip.position = Vector3(0.0, 0.0, GRIP_Z)
	add_child(grip)
	# The beam of the dropped torch (the held one uses the player's flashlight light).
	_beam = SpotLight3D.new()
	_beam.name = "Beam"
	_beam.light_color = Color("#ffd98a")
	_beam.light_energy = 4.0
	_beam.spot_range = 14.0
	_beam.spot_angle = 24.0
	_beam.position = Vector3(0.0, 0.0, -0.152)
	# A SpotLight3D shines along its own -Z, and the lens side of the torch is -Z too: no turn needed.
	add_child(_beam)
	set_held(held)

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
