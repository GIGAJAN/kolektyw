# The bike in a room with friends (#1186), owned by ride_bike.gd. It tells the room when this computer's player gets on
# or off, and while a FRIEND rides it draws the bike under his figure (net_avatar.gd), every frame, from nothing but the
# way the figure moves: it stands where the local ride would put it for that body (ride_bike.gd mount()), leans by
# atan(speed x turn rate / 9.81), its bar is turned as that turn needs, its wheels and cranks turn by the metres the figure covered, the lamp burns by the
# same speed. The bike is then no solid thing and cannot be got on; the figure's box stays the solid one.
# Numbers: data/bike.json "net". Test: test/net_bike_seat_test.gd.
extends Node3D

const NetBikeScript := preload("res://scripts/net_bike.gd")
const GameData := preload("res://scripts/game_data.gd")
const G := 9.81
const QUARTER := PI / 2.0     # the model points +X, the rider looks -Z

var ride: Node3D              # ride_bike.gd
var rider := 0                # the friend who rides it, 0 = nobody (or I do)
var speed := 0.0              # m/s of his figure along the way it points, eased; minus = backwards
var yaw_rate := 0.0           # radians a second, plus = left
var lean := 0.0               # radians, plus = left
var steer := 0.0              # radians the bar is turned, plus = left
var _net: NetBike = null
var _figure: NetAvatar = null # the figure that sits on the bike
var _was_at := Vector3.ZERO
var _was_yaw := 0.0
var _settle := 0.0            # seconds left in which the figure is still gliding into the saddle: nothing is measured
var _yaw := 0.0               # the way the drawn bike points (for standing it there if the room closes)

func _ready() -> void:
	process_priority = 1                       # after the figure has glided (net_avatar.gd)
	process_mode = Node.PROCESS_MODE_ALWAYS    # the menu pauses the game; a friend rides on

func _physics_process(delta: float) -> void:
	var now := NetBikeScript.shared(ride)
	if now != _net:
		_net = now
		if _net != null:
			if ride.get("rider") != null:   # in the saddle when the room opened
				var stands := standing()
				_net.mount(self, stands[0], stands[1])
			else:
				_net.arrived(self)
	var lamp := _lamp()
	if rider != 0 and lamp != null:
		lamp.call("tick", delta, absf(speed), true)

# Where the bike is now and which way its model points: [Vector3, yaw].
func standing() -> Array:
	var body := ride.get("rider") as Node3D
	if body == null:
		var look := ride.get("look") as Node3D
		return [look.global_position, look.global_rotation.y]
	return [ride.call("middle"), body.global_rotation.y + QUARTER]

# ---- what ride_bike.gd calls ----

func got_on(stood: Transform3D) -> void:
	if _online():
		_net.mount(self, stood.origin, stood.basis.get_euler().y)

func got_off(at: Transform3D) -> void:
	if _online():
		_net.off(self, at.origin, at.basis.get_euler().y)

func _online() -> bool:
	return _net != null and is_instance_valid(_net) and _net.online()

# ---- what net_bike.gd calls ----

# The host's word: `who` rides it (0 = nobody, then it stands at `pos`, pointing `way`).
func apply(who: int, mine: int, pos: Vector3, way: float) -> void:
	if ride.get("rider") != null:
		if who == 0 or who == mine:
			return
		ride.call("dismount", true)   # a friend was quicker: off again
	if who == 0:
		_release()
		ride.call("stand_at", Transform3D(Basis(Vector3.UP, way), pos))
		(ride.get("look") as Node3D).reset_physics_interpolation()
	elif who != mine:
		if rider == 0:
			_take(pos, way)
		if rider != who:
			_unseat()
		rider = who

# The room closed: a friend's bike stands where it was last seen.
func room_gone() -> void:
	if rider == 0:
		return
	var at := (ride.get("look") as Node3D).global_position
	_release()
	ride.call("stand_at", Transform3D(Basis(Vector3.UP, _yaw), at))
	(ride.get("look") as Node3D).reset_physics_interpolation()

func _take(pos: Vector3, way: float) -> void:
	var look := ride.get("look") as Node3D
	(ride.get("seat") as Node).set("enabled", false)
	(ride.call("_solid_shape") as CollisionShape3D).disabled = true
	look.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF   # placed per drawn frame, as the figure is
	look.global_transform = Transform3D(Basis(Vector3.UP, way), pos)
	_yaw = way
	ride.call("_dress", true)
	# The moving parts and the lamp are driven from here, by the figure, not by this computer's keys and speed.
	for part: Node in [_front(), _lamp()]:
		part.set_process(false)
		part.set_physics_process(false)
	speed = 0.0
	yaw_rate = 0.0
	lean = 0.0
	steer = 0.0

func _release() -> void:
	if rider == 0:
		return
	rider = 0
	_unseat()
	speed = 0.0
	lean = 0.0
	steer = 0.0
	(ride.get("seat") as Node).set("enabled", true)
	(ride.get("look") as Node3D).physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	_lamp().set_physics_process(true)   # it goes out by its own rule; stand_at() parks the parts

func _unseat() -> void:
	if _figure != null and is_instance_valid(_figure):
		_figure.set_riding(false)
	_figure = null

func _exit_tree() -> void:
	_unseat()

func _front() -> Node:
	return (ride.get("look") as Node3D).get_node_or_null("Look/Front")

func _lamp() -> Node:
	return (ride.get("look") as Node3D).get_node_or_null("Look/Lamp")

# ---- every drawn frame ----

func _process(delta: float) -> void:
	if rider == 0 or not _online():
		return
	var figure := _net.avatar(rider)
	if figure == null or not figure.is_shown():
		speed = 0.0
		return
	var at := figure.position
	var way := figure.rotation.y
	var cfg: Dictionary = GameData.load_data("bike")["net"]
	if figure != _figure:
		_unseat()
		_figure = figure
		_figure.set_riding(true)
		_was_at = at
		_was_yaw = way
		_settle = float(cfg["settleS"])
	var went := (at - _was_at).dot(Vector3.FORWARD.rotated(Vector3.UP, way))
	var turned := angle_difference(_was_yaw, way)
	_was_at = at
	_was_yaw = way
	if _settle > 0.0:
		_settle -= delta
		went = 0.0
		turned = 0.0
	var k := 1.0 - exp(-float(cfg["ease"]) * delta)
	speed = lerpf(speed, went / maxf(delta, 0.0001), k)
	yaw_rate = lerpf(yaw_rate, turned / maxf(delta, 0.0001), k)
	var still := float(cfg["stillSpeed"])
	var bike: Dictionary = ride.get("cfg")
	var most := atan(float(bike["maxLateralAccel"]) / G)   # the ridden bike's own largest lean
	lean = 0.0 if absf(speed) < still else clampf(atan(speed * yaw_rate / G), -most, most)
	# The bar as it must be turned for the turn he is seen to make (ride_bike.gd: yaw rate = speed / wheelbase x tan(steer)).
	var bar := deg_to_rad(float(bike["maxSteerDeg"]))
	var want := 0.0 if absf(speed) < still else clampf(atan(float(bike["wheelbase"]) * yaw_rate / speed), -bar, bar)
	steer = lerpf(steer, want, k)
	_turn_wheels(went, went > 0.0 and speed > still)
	_place(at, way, float(bike["seatBackM"]))

func _turn_wheels(went: float, pedalling: bool) -> void:
	var front := _front()
	var spins: Dictionary = front.get("spins")
	spins["front"].roll(went)
	spins["rear"].roll(went)
	spins["cranks"].roll(went if pedalling else 0.0)
	front.call("turn", steer)   # fork, bar, front wheel and lamp
	front.call("_place", 1.0)

# As ride_bike.gd puts the model on the rider's body: leaned about the line the tyres stand on, its middle seatBackM ahead.
func _place(at: Vector3, way: float, back: float) -> void:
	var tipped := Basis(Vector3.BACK, lean)
	(ride.get("look") as Node3D).global_transform = (Transform3D(Basis(Vector3.UP, way), at) * Transform3D(tipped, Vector3.ZERO)
			* Transform3D(Basis(Vector3.UP, QUARTER), Vector3(0.0, 0.0, -back)))
	_yaw = way + QUARTER
	_figure.figure.transform = Transform3D(tipped, Vector3.ZERO)
	_figure.figure.ride_pose((_front().get("spins") as Dictionary)["cranks"].angle, steer)
	_figure.place_name()
