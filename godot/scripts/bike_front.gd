# The moving parts of the bike you ride (#1181, #1178), as meshes of their own on the bike's leaning mesh:
#   - "Front": fork, mudguard, bar and lamp (folding_bike.gd mesh("front")), turned about the head tube by
#     ride_bike.gd's `steer`; the dynamo lamp (bike_lamp.gd, a sibling) is turned with it, and bike_hands.gd reads this
#     node's transform for the fists and the torch on the bar;
#   - "Front/FrontWheel" and "RearWheel": each turns on its axle by the ground that passed under the bike;
#   - "Cranks": cranks, pedals and chainring, round once per WHEELS.metresPerCrankTurn while you pedal forwards
#     (W held, not braking), still when you coast, brake or push back with your feet.
# A bike nobody has ridden yet is one mesh. Once ridden it stays in these parts when it is parked again (the front back
# at the kickstand's turn), so that the wheels and the cranks stay as they stopped and do not snap back.
# The front is drawn turned less than the bike steers (shown(), BIKE.shownSteerDeg): with the bar really hard over a fist on
# it looks broken. Everything on the bar reads this node, so it all stays together; the steering itself is ride_bike.gd's.
# Angles only change on physics ticks; between them they are blended with the physics interpolation fraction, as
# ride_bike.gd blends the bike's own turn and lean, or bar and wheels would judder in the view above 60 Hz.
# One wheel's logic: wheel_spin.gd. Numbers: data/bike.json WHEELS. Tests: test/bike_hands_test.gd, wheel_spin_test.gd.
extends MeshInstance3D

const Bike := preload("res://scripts/folding_bike.gd")
const Spin := preload("res://scripts/wheel_spin.gd")
const GameData := preload("res://scripts/game_data.gd")
const NAME := "Front"
const PARTS := ["body", "front", "front_wheel", "rear_wheel", "cranks"]

static var _meshes := {}

var ride: Node              # ride_bike.gd: its `steer` (radians, plus = left), `rider`, ahead()
var ridden := false
var spins := {"front": Spin.new(Bike.WHEEL), "rear": Spin.new(Bike.WHEEL), "cranks": Spin.new(1.0)}   # the cranks' "radius": metres a radian
var _prev := 0.0            # the drawn turn a tick ago and now, radians
var _now := 0.0
var _was: Variant = null    # where the two tyres stood on the ground a tick ago: [front, rear]
var _parts := {}

# `body` is the bike's leaning mesh (it has just been given the ridden or the standing mesh by ride_bike.gd _dress).
static func dress(body: MeshInstance3D, rider_of: Node, now_ridden: bool) -> void:
	var front := body.get_node_or_null(NAME)
	if front == null:
		if not now_ridden:
			return   # never ridden: one mesh, as it was built
		if _meshes.is_empty():
			var bike := Bike.new(0.0, true)   # ridden: the kickstand folded up, clear of the crank
			for part: String in PARTS:
				_meshes[part] = bike.mesh(part)
			_meshes["body_parked"] = Bike.new(0.0).mesh("body")   # parked again: the stand is down
		front = (load("res://scripts/bike_front.gd") as GDScript).new()
		front.name = NAME
		front.mesh = _meshes["front"]
		front.material_override = body.material_override
		front.set("ride", rider_of)
		body.add_child(front)
		for q: Array in [["FrontWheel", "front_wheel", front], ["RearWheel", "rear_wheel", body], ["Cranks", "cranks", body]]:
			var mi := MeshInstance3D.new()
			mi.name = q[0]
			mi.mesh = _meshes[q[1]]
			mi.material_override = body.material_override
			(q[2] as Node).add_child(mi)
			(front.get("_parts") as Dictionary)[q[0]] = mi
	body.mesh = _meshes["body" if now_ridden else "body_parked"]   # parked again too: the parts stay as they stopped
	front.call("_set_ridden", now_ridden)

func _ready() -> void:
	process_priority = -1          # with ride_bike.gd: before the hands and the lights that stand on the bar
	process_physics_priority = 10  # after the player's tick has moved the bike and its bar
	(spins["cranks"] as Spin).radius = float(GameData.load_data("bike")["WHEELS"]["metresPerCrankTurn"]) / TAU

func _set_ridden(now: bool) -> void:
	ridden = now
	_was = null
	set_process(now)
	set_physics_process(now)
	if now:
		_now = shown(float(ride.get("steer"))) if is_instance_valid(ride) else 0.0
		_prev = _now
		turn(_now)
	else:   # on its kickstand, the front turned as a bike left standing always is; wheels and cranks as they stopped
		for spin: Spin in spins.values():
			spin.roll(0.0)
		turn(deg_to_rad(Bike.TURN))
		_place(1.0)

func _physics_process(_delta: float) -> void:
	if not is_instance_valid(ride):
		return
	_prev = _now
	var steer := float(ride.get("steer"))
	_now = shown(steer)
	var rider := ride.get("rider") as Node3D
	if rider == null:
		return
	# The ground that really passed under each tyre this tick, along the way that wheel points: a tick taken back by a
	# wall is no rolling, and in a turn the front wheel, which runs on the wider circle, turns more than the rear.
	var ahead: Vector3 = ride.call("ahead")
	var middle: Vector3 = ride.call("middle")
	var here := [middle + ahead * Bike.FRONT.x, middle + ahead * Bike.REAR.x]
	var went_front := 0.0
	var went := 0.0
	if _was != null:
		var front_step: Vector3 = (here[0] as Vector3) - (_was[0] as Vector3)
		var rear_step: Vector3 = (here[1] as Vector3) - (_was[1] as Vector3)
		went_front = front_step.length() * signf(front_step.dot(ahead.rotated(Vector3.UP, steer)))   # its own way, forwards or back
		went = rear_step.length() * signf(rear_step.dot(ahead))
	_was = here
	(spins["front"] as Spin).roll(went_front)
	(spins["rear"] as Spin).roll(went)
	var pedalling := went > 0.0 and Input.is_action_pressed("move_forward") and not Input.is_action_pressed("move_back")
	(spins["cranks"] as Spin).roll(went if pedalling else 0.0)

func _process(_delta: float) -> void:
	var f := Engine.get_physics_interpolation_fraction()
	turn(angle_at(f))
	_place(f)

# The turn that is drawn for a steering angle, radians: as good as the same for small turns, then softly up to the limit.
static func shown(steer: float) -> float:
	var limit := deg_to_rad(float(GameData.load_data("bike")["BIKE"]["shownSteerDeg"]))
	return limit * tanh(steer / limit)

# The bar's drawn angle a share `f` of the way from the last tick to this one.
func angle_at(f: float) -> float:
	return lerpf(_prev, _now, clampf(f, 0.0, 1.0))

func turn(angle: float) -> void:
	transform = Bike.front_turn(rad_to_deg(angle))
	var lamp := get_parent().get_node_or_null("Lamp") as Node3D
	if lamp != null:
		lamp.transform = transform

# Wheels and cranks round their axles. The bike points along +X and the axles along +Z: rolling forwards, the top
# of a wheel goes forwards, which is a turn the other way round +Z.
func _place(f: float) -> void:
	for q: Array in [["FrontWheel", "front", Bike.FRONT], ["RearWheel", "rear", Bike.REAR], ["Cranks", "cranks", Bike.BB]]:
		var part := _parts.get(q[0]) as Node3D
		if part != null:
			part.transform = Spin.about(q[2], Vector3.BACK, -(spins[q[1]] as Spin).at(f))
