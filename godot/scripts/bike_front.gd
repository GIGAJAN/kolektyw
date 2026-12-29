# The front of the bike you ride, as a part of its own that turns with the bar (#1181): wheel, fork, mudguard, bar
# and lamp (folding_bike.gd mesh("front")), turned about the head tube by ride_bike.gd's `steer`. The parked bike
# stays one mesh; this exists only while somebody rides. The dynamo lamp (bike_lamp.gd, a sibling) is turned with it,
# and bike_hands.gd reads this node's transform for the fists and the torch on the bar.
# The bar's angle only changes on physics ticks; between them it is blended with the physics interpolation fraction,
# as ride_bike.gd blends the bike's own turn and lean, or the bar would judder in the view above 60 Hz.
extends MeshInstance3D

const Bike := preload("res://scripts/folding_bike.gd")
const NAME := "Front"

static var _mesh_cache: ArrayMesh

var ride: Node              # ride_bike.gd: its `steer`, radians, plus = left
var _prev := 0.0
var _now := 0.0

# `body` is the bike's leaning mesh (it has just been given the ridden or the standing mesh by ride_bike.gd _dress).
static func dress(body: MeshInstance3D, rider_of: Node, ridden: bool) -> void:
	var front := body.get_node_or_null(NAME)
	if not ridden:
		if front != null:
			body.remove_child(front)
			front.queue_free()
		return
	if front != null:
		return
	if _mesh_cache == null:
		_mesh_cache = Bike.new(0.0).mesh("front")
	var mi: MeshInstance3D = (load("res://scripts/bike_front.gd") as GDScript).new()
	mi.name = NAME
	mi.mesh = _mesh_cache
	mi.material_override = body.material_override
	mi.set("ride", rider_of)
	body.add_child(mi)

func _ready() -> void:
	process_priority = -1          # with ride_bike.gd: before the hands and the lights that stand on the bar
	process_physics_priority = 10  # after the player's tick has moved the bar
	_now = float(ride.get("steer")) if is_instance_valid(ride) else 0.0
	_prev = _now
	turn(_now)

func _physics_process(_delta: float) -> void:
	if is_instance_valid(ride):
		_prev = _now
		_now = float(ride.get("steer"))

func _process(_delta: float) -> void:
	turn(angle_at(Engine.get_physics_interpolation_fraction()))

# The bar's angle a share `f` of the way from the last tick to this one.
func angle_at(f: float) -> float:
	return lerpf(_prev, _now, clampf(f, 0.0, 1.0))

func turn(angle: float) -> void:
	transform = Bike.front_turn(rad_to_deg(angle))
	var lamp := get_parent().get_node_or_null("Lamp") as Node3D
	if lamp != null:
		lamp.transform = transform
