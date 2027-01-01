# The towed cart as a friend who does NOT ride sees it (#1186), a child of the cart, made and freed by bike_tow.gd.
# The cart's poses arrive 10 times a second and late, while the friend's bike is drawn where he is by now: a cart drawn
# from the poses would trail behind it and stretch the bar. So while a friend rides, the cart is DRAWN from the bike that
# is seen, by the trailer's own rule each frame: the axle is pulled along the old drawbar line to one drawbar's length
# behind the hook. Only the picture moves; the body stays where the rider's game says it is (guards, the exit).
# If the two drawbars disagree for a while (it rounded a wall differently), the drawn one is eased to the told one; when
# the rider stops the picture closes up onto the body, and when he gets off or unhitches cart.gd's own glide does.
# Numbers: data/bike.json "net". Test: test/net_bike_cart_test.gd.
extends Node

const GameData := preload("res://scripts/game_data.gd")
const HANDLE_Z := 1.1     # scrap_cart.gd: the drawbar, axle to hook
const AGREED := 0.05      # metres: a correction stops once the two drawbars are this close
const STILL_AFTER := 0.2  # seconds of standing still before the picture closes onto the body

var tow: RefCounted       # bike_tow.gd
var drawing := false
var _at := Vector3.ZERO   # the drawn axle, on the ground
var _yaw := 0.0
var _apart_for := 0.0
var _closing := false
var _still_for := 0.0

func _ready() -> void:
	process_priority = 2                       # after the friend's bike has been placed (bike_remote.gd), before the link
	process_mode = Node.PROCESS_MODE_ALWAYS    # the menu pauses the game; a friend rides on

func _process(delta: float) -> void:
	var bike: Node3D = tow.bike
	var remote: Node = bike.get("remote")
	if bike.get("rider") != null or int(remote.get("rider")) == 0:
		end()
		return
	var cart: CharacterBody3D = tow.cart
	if not drawing:
		_begin(cart)
	var cfg: Dictionary = GameData.load_data("bike")["net"]
	var hook: Vector3 = tow.hitch_point()
	var told := Vector3(sin(cart.rotation.y), 0.0, cos(cart.rotation.y))   # the drawbar as the rider's game has it
	var dir := Vector3(hook.x - _at.x, 0.0, hook.z - _at.z)
	dir = dir.normalized() if dir.length() > 0.0001 else told
	var apart := (told - dir).length() * HANDLE_Z
	_apart_for = _apart_for + delta if apart > float(cfg["cartCorrectM"]) else 0.0
	_closing = _apart_for > float(cfg["cartCorrectS"]) or (_closing and apart > AGREED)
	var speed := float(remote.get("speed"))
	_still_for = _still_for + delta if absf(speed) < float(cfg["stillSpeed"]) else 0.0
	var k := 1.0 - exp(-float(cart.get("cfg")["netSmooth"]) * delta)
	if _still_for > STILL_AFTER:
		_at = _at.lerp(cart.global_position, k)
		_yaw = lerp_angle(_yaw, cart.rotation.y, k)
	else:
		# Backing up, a pushed trailer folds by itself: there the told drawbar leads, as the rider's hand does.
		if _closing or speed < -float(cfg["stillSpeed"]):
			dir = dir.slerp(told, k).normalized()
		var y := lerpf(_at.y, cart.global_position.y, k)
		_at = Vector3(hook.x - dir.x * HANDLE_Z, y, hook.z - dir.z * HANDLE_Z)
		_yaw = atan2(dir.x, dir.z)
	_put(cart)

func _begin(cart: CharacterBody3D) -> void:
	drawing = true
	var look := cart.get("_look") as Node3D
	_at = look.global_position
	_yaw = look.global_rotation.y
	_apart_for = 0.0
	_closing = false
	_still_for = 0.0
	for part: Node3D in [look, cart.get("_load_view") as Node3D]:
		# Placed outright every drawn frame: the body under it jumps with each pose and must not drag it along.
		part.top_level = true
		part.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	look.get_node("Wheels").call("follow_drawn", true)

func _put(cart: CharacterBody3D) -> void:
	var drawn := Transform3D(Basis(Vector3.UP, _yaw), _at)
	for part: Node3D in [cart.get("_look") as Node3D, cart.get("_load_view") as Node3D]:
		part.global_transform = drawn
	cart.set("_lag", cart.global_transform.affine_inverse() * drawn)   # where the glide starts when I stop drawing
	(cart.get("_look") as Node3D).get_node("Wheels").call("roll_drawn")

# Hands the picture back to the cart, where it is now: its own glide (scrap_cart.gd _lag) takes it home.
func end() -> void:
	if not drawing:
		return
	drawing = false
	var cart: CharacterBody3D = tow.cart
	for part: Node3D in [cart.get("_look") as Node3D, cart.get("_load_view") as Node3D]:
		part.top_level = false
		part.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_INHERIT
	cart.call("_show_lag")
	(cart.get("_look") as Node3D).get_node("Wheels").call("follow_drawn", false)
