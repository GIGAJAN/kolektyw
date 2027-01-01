# The scrap cart's two wheels turn when it rolls (#1178): pushed by hand, towed by the bike, or moved on a friend's
# screen, each wheel by its OWN way over the ground, so in a turn the outer one turns faster than the inner one and
# rolled backwards they turn back. The way is read from the cart's BODY, tick by tick (its look is moved to a blended
# pose on drawn frames, bike_tow_view.gd: measuring that would judder), and the angle is blended to the drawn frame
# here. While a friend tows it, the picture is placed every drawn frame from the bike you see (bike_tow_remote.gd), and
# then the wheels roll by that picture's way instead (follow_drawn, roll_drawn). A child of the cart's look (scrap_cart_art.gd builds the wheels as "WheelL" and
# "WheelR", each round its own hub). The logic of one wheel: wheel_spin.gd. Test: test/wheel_spin_test.gd.
extends Node3D

const Art := preload("res://scripts/scrap_cart_art.gd")
const Spin := preload("res://scripts/wheel_spin.gd")

var spins := {"L": Spin.new(Art.WHEEL_R), "R": Spin.new(Art.WHEEL_R)}   # L = the cart's -x side
var _was := {}
var _drawn := false

static func attach(look: Node3D) -> Node3D:
	var wheels: Node3D = (load("res://scripts/cart_wheels.gd") as GDScript).new()
	wheels.name = "Wheels"
	look.add_child(wheels)
	return wheels

func _ready() -> void:
	process_physics_priority = 20   # after whoever moves the cart this tick: the hands that push it, the bike that tows it

func _body() -> Node3D:   # the cart itself (scrap_cart.gd), which only moves on physics ticks
	return get_parent().get_parent() as Node3D

func _spot(of: Node3D, side: String) -> Vector3:   # where that wheel stands on the ground
	return of.global_transform * Vector3(-Art.WHEEL_X if side == "L" else Art.WHEEL_X, 0.0, 0.0)

func follow_drawn(on: bool) -> void:
	_drawn = on
	_was.clear()

func roll_drawn() -> void:
	_roll(get_parent() as Node3D)

func _physics_process(_delta: float) -> void:
	if not _drawn:
		_roll(_body())

func _roll(of: Node3D) -> void:
	var ahead := -of.global_basis.z   # the cart's nose
	for side: String in spins:
		var here := _spot(of, side)
		(spins[side] as Spin).roll((here - (_was.get(side, here) as Vector3)).dot(ahead))
		_was[side] = here

func _process(_delta: float) -> void:
	var f := 1.0 if _drawn else Engine.get_physics_interpolation_fraction()
	for side: String in spins:
		var wheel := get_parent().get_node_or_null("Wheel" + side) as Node3D
		if wheel != null:   # forwards is -z: the top of the wheel goes that way
			wheel.rotation.x = -(spins[side] as Spin).at(f)
