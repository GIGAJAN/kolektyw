# The towed cart as DRAWN between physics ticks (#1185, scripts/bike_tow_view.gd), on a screen faster than the 60 ticks:
# run with more drawn frames than ticks. The rider's view and the bike are blended between ticks; if the cart and the bar
# to the bike are not, they jump against the view every frame (78 mm at 144 fps before this).
#   godot --headless --path godot -s res://test/bike_cart_blend_test.gd --fixed-fps 144
# Prints the measured numbers and "BIKE CART BLEND OK" (exit 0) or "BIKE CART BLEND FAIL: <reason>" (exit 1).
extends SceneTree

const PlayerScene := preload("res://scenes/player.tscn")
const RideBike := preload("res://scripts/ride_bike.gd")
const Cart := preload("res://scripts/scrap_cart.gd")
const HitchArt := preload("res://scripts/bike_hitch_art.gd")

var _player: CharacterBody3D
var _bike: Node3D
var _cart: CharacterBody3D
var _rows: Array = []   # per drawn frame: [tick, eye to cart's look, link's eye to pin, link's lashed end to handle, cart body off its tick pose]
var _on := false

class Probe extends Node:   # after every other _process of the frame: what is really drawn
	var each: Callable
	func _process(_d: float) -> void:
		each.call()

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	Input.use_accumulated_input = false
	_run.call_deferred()

func _fail(why: String) -> void:
	print("BIKE CART BLEND FAIL: ", why)
	quit(1)

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame

func _frame() -> void:
	if not _on:
		return
	var tow := _bike.get("tow") as RefCounted
	var look := _cart.get("_look") as Node3D
	var link := tow.get("link") as Node3D
	var ends: Array = link.call("ends")
	var pin := link.get("pin") as Node3D
	var cam := root.get_viewport().get_camera_3d()
	_rows.append([Engine.get_physics_frames(), cam.global_position.distance_to(look.global_position), (ends[0] as Vector3).distance_to(pin.global_position),
			(ends[1] as Vector3).distance_to(look.global_transform * HitchArt.GRIP), _player.global_position.distance_to(_cart.global_position)])

# The worst jump of column `col` between drawn frames: the second difference, so steady change (pulling away) does not count.
func _judder(col: int) -> float:
	var worst := 0.0
	for i in range(1, _rows.size() - 1):
		worst = maxf(worst, absf(float(_rows[i + 1][col]) - 2.0 * float(_rows[i][col]) + float(_rows[i - 1][col])))
	return worst

func _most(col: int) -> float:
	var worst := 0.0
	for r: Array in _rows:
		worst = maxf(worst, float(r[col]))
	return worst

func _run() -> void:
	root.get_node("Places").autostart = false
	root.get_node("GameState").reset_state()
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(600, 1, 600)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position = Vector3(0, -0.5, 0)
	world.add_child(floor_body)
	_player = PlayerScene.instantiate() as CharacterBody3D
	_player.position = Vector3(0, 0.02, 4.4)
	world.add_child(_player)
	_bike = RideBike.stand(world, Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3.ZERO))
	_cart = Cart.placed("plots")
	_cart.position = Vector3(0, 0, 2.6)
	world.add_child(_cart)
	await _ticks(20)
	if not _cart.grab(_player) or not _bike.call("hitch", _cart, _player) or not _bike.call("mount", _player):
		return _fail("could not hitch and get on")
	var probe := Probe.new()
	probe.process_priority = 10000
	probe.each = _frame
	root.add_child(probe)
	Input.action_press("move_forward")
	await _ticks(5 * 60)   # at the pair's cruise
	var speed := float(_bike.get("speed"))
	_on = true
	await _ticks(3 * 60)
	_on = false
	var frames := _rows.size()
	var ticks := int(_rows[frames - 1][0]) - int(_rows[0][0])
	var straight := [_judder(1), _most(2), _most(3)]
	if frames < ticks * 2:
		return _fail("only %d drawn frames in %d ticks: run it with --fixed-fps 144" % [frames, ticks])
	if straight[0] > 0.002 or straight[1] > 0.002 or straight[2] > 0.002:
		return _fail("straight at %.2f m/s: the cart jumps %.4f m against the eye between frames, the bar's holed end is up to %.4f m off the pin, its lashed end %.4f m off the handle" % [speed, straight[0], straight[1], straight[2]])
	print("OK: straight at %.2f m/s, %d drawn frames in %d ticks: the cart never jumps more than %.5f m against the eye from frame to frame (the body alone would: %.3f m a tick), the bar's holed end within %.5f m of the pin, its lashed end %.5f m of the handle" % [
			speed, frames, ticks, straight[0], speed / 60.0, straight[1], straight[2]])
	# In a turn the bike leans and the pin, high on it, swings: the bar still ends on it.
	Input.action_press("move_left")
	await _ticks(2 * 60)
	_rows.clear()
	_on = true
	await _ticks(3 * 60)
	_on = false
	var lean := rad_to_deg(absf(float(_bike.get("lean"))))
	if _judder(1) > 0.002 or _most(2) > 0.002 or _most(3) > 0.002:
		return _fail("turning, leaning %.1f deg: the cart jumps %.4f m against the eye, the bar's holed end up to %.4f m off the pin, its lashed end %.4f m off the handle" % [lean, _judder(1), _most(2), _most(3)])
	print("OK: turning, leaning %.1f deg: cart against the eye %.5f m from frame to frame, the bar's holed end within %.5f m of the pin, its lashed end %.5f m of the handle" % [lean, _judder(1), _most(2), _most(3)])
	# Off the bike the cart is drawn exactly where its body is.
	Input.action_release("move_forward")
	Input.action_release("move_left")
	Input.action_press("move_back")
	await _ticks(150)
	Input.action_release("move_back")
	if not _bike.call("dismount"):
		return _fail("could not get off")
	await _ticks(5)
	if (_cart.get("_look") as Node3D).transform != Transform3D.IDENTITY:
		return _fail("off the bike the cart is still drawn away from its body")
	print("BIKE CART BLEND OK")
	quit(0)
