# Riding the folding bike (#1178). E on the standing bike sits you on it; from then on the PLAYER's own body is what moves
# (player.gd calls ride_tick instead of walking, as it does for the scrap cart) and the bike's model hangs under him.
# Nothing is pushed by physics forces: one number, the speed along where the bike points, and the bicycle model for the turn
#   turn rate = speed / wheelbase * tan(bar angle),   bar limit = atan(wheelbase * maxLateralAccel / speed^2),
# so the faster you go the gentler it turns, and the lean is what that turn needs: atan(speed * turn rate / 9.81).
# After each move the speed is read back from the ground really covered, so a wall stops the bike.
# The mouse turns the head only. E when slow enough stands you beside it and the bike is a solid thing again, where it stopped.
# In a room with friends (#1186): they see it ridden, bike_remote.gd and net_bike.gd.
# Numbers: data/bike.json. Test: test/bike_ride_test.gd. Not here yet: sound, noise, luggage, falls.
extends Node3D

const GameData := preload("res://scripts/game_data.gd")
const RaidVehicle := preload("res://scripts/raid_vehicle.gd")
const FoldingBike := preload("res://scripts/folding_bike.gd")
const InteractableScript := preload("res://scripts/interactable.gd")
const BikeTow := preload("res://scripts/bike_tow.gd")
const BikeHands := preload("res://scripts/bike_hands.gd")
const BikeGround := preload("res://scripts/bike_ground.gd")
const LookBack := preload("res://scripts/bike_look_back.gd")
const BikeRemote := preload("res://scripts/bike_remote.gd")
const MenuKeys := preload("res://scripts/menu_keys.gd")

const GROUP := "ride_bike"
const G := 9.81                          # the real one: the lean is what a real rider needs, whatever the game's gravity
const PITCH_LIMIT := deg_to_rad(89.0)    # as player.gd
const FLOOR_CLEAR := 0.05   # metres the "can I stand there" sweep is held above the floor, so that the floor is not in its way
const RAY_FROM := 0.5       # metres above the feet the look for ground under a spot starts from
const QUARTER := PI / 2.0                # the model points along +X, the player looks along -Z

var cfg: Dictionary
var solid: StaticBody3D     # the standing bike's box; off while it is ridden (the rider's body is the solid thing then)
var look: Node3D            # the model, RaidVehicle.build("bike")
var seat: InteractableScript
var rider: CharacterBody3D = null
var hands: Node3D = null    # both hands on the bar and the torch strapped to it, while ridden (#1181, bike_hands.gd)
var tow: RefCounted = null  # the scrap cart on the hook (#1179, bike_tow.gd); null = none
var ground: RefCounted = null   # walls, low obstacles, the floor while ridden (#1183, bike_ground.gd)
var look_back := LookBack.new()  # the look over the shoulder (#1185, bike_look_back.gd)
var remote: Node3D = null   # the room's side of it: friends see me ride, I see them (#1186, bike_remote.gd)
var net_bike: Node = null   # tests: the NetBike to use (net_bike.gd shared)
var view_drop := 0.0        # metres the view and the bike's model still lag behind a step of the body (eased away)
var speed := 0.0            # m/s along where the bike points; minus = pushed back with the feet
var steer := 0.0            # radians the bar is turned, plus = left
var yaw_rate := 0.0         # radians a second, plus = left
var lean := 0.0             # radians, plus = to the left
var head_yaw := 0.0         # the head against the bike, plus = left
var pitch := 0.0
var eye := 0.0              # eye height now (eases down into the saddle)
var last_note := ""         # tests
var _head: Node3D
var _pivot: Node3D          # on the ground under the rider: the lean turns about the line the tyres stand on
var _ball: CollisionShape3D # the front wheel, on the rider's body: an upright drum, round to slip along a wall, flat-fronted for a kerb
var _look_home: Node
var _stood_mesh: Mesh       # front turned, as a bike on its stand; the ridden one has it straight
var _ride_mesh: Mesh
var _was_e := true
var _braked := false        # S stopped the bike: it stays put until S is let go, then S pushes back
var _quiet_until := 0       # physics frame: the E that got you off must not sit you back on
var _prev_drop := 0.0
var _now_drop := 0.0
var _prev_eye := 0.0
var _now_eye := 0.0
var _cam: Node3D            # the camera under the head: the eyes' lean offset is put on it (_set_head)
var own_spot: Transform3D    # where my own game has it standing (#1186): a room's word never changes this
# The last two ticks, for the frames drawn between them (see _process).
var _prev_at := Vector3.ZERO
var _prev_yaw := 0.0
var _prev_lean := 0.0
var _now_at := Vector3.ZERO
var _now_yaw := 0.0
var _now_lean := 0.0

# A bike standing at `at` (its +X ahead, on the ground): the solid box "Vehicle", the model "VehicleLook" and me, "BikeRide".
static func stand(parent: Node, at: Transform3D) -> Node3D:
	var size := RaidVehicle.size("bike")
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	var body := StaticBody3D.new()
	body.name = "Vehicle"
	body.transform = at * Transform3D(Basis.IDENTITY, Vector3.UP * size.y * 0.5)
	body.add_child(shape)
	parent.add_child(body)
	var model := RaidVehicle.build("bike")
	model.name = "VehicleLook"
	model.transform = at
	parent.add_child(model)
	var ride: Node3D = (load("res://scripts/ride_bike.gd") as GDScript).new()
	ride.name = "BikeRide"
	ride.set("solid", body)
	ride.set("look", model)
	parent.add_child(ride)
	return ride

func _ready() -> void:
	cfg = GameData.load_data("bike")["BIKE"]
	add_to_group(GROUP)
	_look_home = look.get_parent()
	own_spot = look.global_transform
	global_transform = look.global_transform
	preload("res://scripts/bike_hitch_art.gd").attach(look)   # the home-made bracket the cart hooks onto (#1184)
	preload("res://scripts/bike_lamp.gd").attach(look, self)   # the dynamo and the lamp it feeds (#1182)
	var size := RaidVehicle.size("bike")
	seat = InteractableScript.new()
	seat.name = "Seat"
	seat.prompt_text = String(cfg["text"]["mount"])
	seat.max_distance = float(cfg["mountReach"])
	var grow: Array = cfg["seatBoxGrowM"]
	seat.add_box(size + Vector3(grow[0], grow[1], grow[2]), Vector3.UP * size.y * float(cfg["seatBoxMidShare"]))
	seat.set_meta(BikeTow.HITCH_META, true)   # the cart lets hands on its handle use this (scrap_cart.gd may_use)
	add_child(seat)
	seat.used.connect(_on_used)
	remote = BikeRemote.new()
	remote.name = "BikeRemote"
	remote.set("ride", self)
	add_child(remote)
	process_priority = -1   # before the player's _process: it copies the camera to the hands' camera, so the head must be set by then
	set_process(false)

func _on_used() -> void:
	if rider != null or Engine.get_physics_frames() < _quiet_until:
		return
	var player := get_tree().get_first_node_in_group("player") as CharacterBody3D
	var held: Variant = player.get("cart") if player != null else null
	if held is CharacterBody3D:
		hitch(held as CharacterBody3D, player)
	else:
		mount(player)

# Standing: E on the bike means "hook the cart on" for the one who holds the cart, "get on" for anybody else.
func _physics_process(_delta: float) -> void:
	if rider != null:
		return
	var player := get_tree().get_first_node_in_group("player")
	var hooking := tow == null and player != null and player.get("cart") != null
	seat.prompt_text = String(BikeTow.data()["text"]["hitch"] if hooking else cfg["text"]["mount"])
	seat.max_distance = float(BikeTow.data()["hitchReachM"] if hooking else cfg["mountReach"])   # the cart is between you and the bike

# ---- the cart behind (#1179) ----

# Where the bike's middle stands on the ground, and where it points: standing or ridden.
func middle() -> Vector3:
	return look.global_position if rider == null else rider.global_position + ahead() * float(cfg["seatBackM"])

func ahead() -> Vector3:
	var way := look.global_basis.x if rider == null else -rider.global_basis.z
	return Vector3(way.x, 0.0, way.z).normalized()

func hitch(cart: CharacterBody3D, player: CharacterBody3D) -> bool:
	if rider != null or tow != null or cart == null or int(remote.get("rider")) != 0:
		return false
	tow = BikeTow.hitch(self, cart, player)
	if tow != null:
		cart.call("tell_hitch", true)   # in a room the hitch is the cart's, for everybody (#1186)
	_quiet_until = Engine.get_physics_frames() + _quiet_ticks()   # the same E must not sit you on the bike
	return tow != null

# Called by the cart when E is pressed on its handle: off the hook and into that player's hands.
func unhitch(player: Node) -> bool:
	if tow == null:
		return true
	if int(remote.get("rider")) != 0:
		tow.cart.call("_busy")   # a friend rides with it
		return false
	var cart: Node = tow.cart
	if rider != null or not (player is CharacterBody3D) or not tow.release(player as CharacterBody3D):
		return false
	cart.call("tell_hitch", false)
	return true

# ---- on and off ----

func mount(player: Node3D) -> bool:
	var body := player as CharacterBody3D
	if body == null or rider != null or body.get("hands_free") == false or body.get("ladder_active") == true:
		return false
	if int(remote.get("rider")) != 0:
		return false   # a friend is on it
	_head = body.get_node_or_null("Head") as Node3D
	if _head == null:
		return false
	var at := look.global_transform
	var ahead := Vector3(at.basis.x.x, 0.0, at.basis.x.z).normalized()
	var heading := atan2(-ahead.x, -ahead.z)
	var back := float(cfg["seatBackM"])
	_solid_shape().disabled = true
	# You go on looking where you looked, as far as the neck allows.
	var limit := deg_to_rad(float(cfg["headYawLimitDeg"]))
	head_yaw = clampf(wrapf(body.rotation.y - heading, -PI, PI), -limit, limit)
	pitch = _head.rotation.x
	eye = _head.position.y
	_prev_eye = eye
	_now_eye = eye
	_cam = _head.get_node("Camera3D") as Node3D
	if not get_tree().physics_frame.is_connected(_back_to_tick):
		get_tree().physics_frame.connect(_back_to_tick)
	body.global_position = at.origin - ahead * back
	body.rotation.y = heading
	body.velocity = Vector3.ZERO
	_pivot = Node3D.new()
	_pivot.name = "BikePivot"
	body.add_child(_pivot)
	look.reparent(_pivot, false)
	look.transform = Transform3D(Basis(Vector3.UP, QUARTER), Vector3(0.0, 0.0, -back))
	seat.reparent(_pivot, false)
	seat.transform = look.transform
	seat.prompt_text = String(cfg["text"]["dismount"])
	_dress(true)
	hands = BikeHands.put_on(look, body, cfg)
	var wheel: Dictionary = cfg["frontWheel"]
	var ball := CylinderShape3D.new()
	ball.radius = float(wheel["radius"])
	ball.height = float(wheel["tall"])
	_ball = CollisionShape3D.new()
	_ball.name = "BikeFrontWheel"
	_ball.shape = ball
	_ball.position = Vector3(0.0, float(wheel["height"]), -(back + FoldingBike.FRONT.x + FoldingBike.WHEEL - ball.radius))
	body.add_child(_ball)
	rider = body
	ground = BikeGround.new()
	ground.set("bike", self)
	view_drop = 0.0
	look_back = LookBack.new()
	_prev_drop = 0.0
	_now_drop = 0.0
	ground.start(body)
	if tow != null:
		tow.ride(body, true)
	speed = 0.0
	steer = 0.0
	yaw_rate = 0.0
	lean = 0.0
	_was_e = true
	_braked = false
	body.set("bike", self)
	var throwing := body.get_node_or_null("Throwing")
	if throwing != null:
		throwing.call("cancel")
	_mark_tick()
	_mark_tick()
	pose_view(0.0)
	set_process(true)
	_note(String(cfg["text"]["riding"]).format({"look": MenuKeys.key_name("crouch_hold")}))
	remote.call("got_on", at)
	return true

# Off the bike: beside it, on the left as people do, else on the right. `forced` (a guard has you): even with no room.
func dismount(forced := false) -> bool:
	if rider == null:
		return false
	var body := rider
	if tow != null:
		tow.ride(body, false)   # beside the bike the cart is in the way like anything else
		tow.view.clear()
	_ball.disabled = true   # it is the rider who steps aside, not the wheel
	var step: Variant = null
	for side: float in [-1.0, 1.0]:
		var motion := body.global_basis.x * side * float(cfg["dismountSideM"])
		if _can_stand(body, motion):
			step = motion
			break
	if step == null and not forced:
		_ball.disabled = false
		if tow != null:
			tow.ride(body, true)
		_note(String(cfg["text"]["noRoom"]))
		return false
	var ahead := -body.global_basis.z
	var at := Transform3D(Basis(Vector3.UP, body.rotation.y + QUARTER), body.global_position + ahead * float(cfg["seatBackM"]))
	if is_instance_valid(hands):
		hands.call("take_off")
	look.reparent(_look_home, false)
	stand_at(at)
	seat.reparent(self, false)
	seat.transform = Transform3D.IDENTITY
	seat.prompt_text = String(cfg["text"]["mount"])
	seat.enabled = true
	_ball.queue_free()
	_pivot.queue_free()
	if step != null:
		body.global_position += step as Vector3
	body.rotation.y += head_yaw   # you face where you were looking
	_head.rotation = Vector3(pitch, 0.0, 0.0)
	_cam.position = Vector3.ZERO
	get_tree().physics_frame.disconnect(_back_to_tick)
	body.velocity = Vector3.ZERO
	ground.stop(body)
	body.set("bike", null)
	rider = null
	speed = 0.0
	lean = 0.0
	_quiet_until = Engine.get_physics_frames() + _quiet_ticks()
	set_process(false)
	if tow != null:
		tow.cart.call("flush_pose")   # where the cart stopped, while the room still has me as the rider
	if not remote.call("_online"):
		own_spot = at
	remote.call("got_off", at)
	return true

# The room is gone and I was its guest (net_bike.gd): the bike goes back where my own game had it, and with the room's
# cart on the hook I am put off first. Riding without one I ride on: it is my own bike under me now.
func go_home() -> void:
	if rider != null and tow == null:
		return
	var at := own_spot
	dismount(true)
	stand_at(at)
	own_spot = at
	look.reset_physics_interpolation()

# The bike on its stand at `at`, solid: where a rider has left it, this computer's or a friend's.
func stand_at(at: Transform3D) -> void:
	look.global_transform = at
	_dress(false)
	solid.global_transform = at * Transform3D(Basis.IDENTITY, Vector3.UP * RaidVehicle.size("bike").y * 0.5)
	_solid_shape().disabled = false
	global_transform = at

# The place is left while I ride: for friends the bike stays where I last was.
func _exit_tree() -> void:
	if rider != null:
		var ahead := Vector3.FORWARD.rotated(Vector3.UP, _now_yaw)
		remote.call("got_off", Transform3D(Basis(Vector3.UP, _now_yaw + QUARTER), _now_at + ahead * float(cfg["seatBackM"])))

# Free air all the way to the spot, and ground under it.
func _can_stand(body: CharacterBody3D, motion: Vector3) -> bool:
	var from := body.global_transform
	from.origin.y += FLOOR_CLEAR
	if body.test_move(from, motion):
		return false
	var to := body.global_position + motion
	var ray := PhysicsRayQueryParameters3D.create(to + Vector3.UP * RAY_FROM, to - Vector3.UP * float(cfg["dismountDropM"]), body.collision_mask, [body.get_rid()])
	return not body.get_world_3d().direct_space_state.intersect_ray(ray).is_empty()

func _solid_shape() -> CollisionShape3D:
	return solid.get_child(0) as CollisionShape3D

# Ridden: upright, the front straight. Standing: leaning on its stand with the front turned, as it was built.
func _dress(ridden: bool) -> void:
	var mesh := look.get_node_or_null("Look") as MeshInstance3D
	if mesh == null:
		return
	if _stood_mesh == null:
		_stood_mesh = mesh.mesh
		_ride_mesh = FoldingBike.new(0.0).mesh("body")   # its front is a part of its own, turned by the bar (bike_front.gd)
	mesh.mesh = _ride_mesh if ridden else _stood_mesh
	preload("res://scripts/bike_front.gd").dress(mesh, self, ridden)
	mesh.rotation.x = 0.0 if ridden else FoldingBike.LEAN

# ---- riding ----

# The bar's limit at this speed: never more sideways pull than maxLateralAccel.
func max_steer(at_speed: float) -> float:
	var limit := deg_to_rad(float(cfg["maxSteerDeg"]))
	var v2 := at_speed * at_speed
	# (With the cart on the hook the limit is gentler: the pair leans less and turns wider, bike.json TOW.)
	var pull := float(tow.cfg["maxLateralAccel"] if tow != null else cfg["maxLateralAccel"])
	# At walking pace the bar turns all the way, cart or no cart: tight places are got out of slowly.
	return limit if absf(at_speed) < float(cfg["fullSteerBelow"]) else minf(limit, atan(float(cfg["wheelbase"]) * pull / v2))

# One physics tick in the saddle, called by player.gd instead of its own walking. True = pedalling hard (costs breath).
func ride_tick(body: CharacterBody3D, delta: float, speed_factor: float, can_sprint: bool, gravity: float) -> bool:
	var e := Input.is_action_pressed("interact")
	var slow := absf(speed) <= float(cfg["dismountMaxSpeed"])
	if e and not _was_e and slow and bool(ground.get("grounded")) and dismount():
		return false
	_was_e = e
	seat.enabled = slow   # "[E] Zsiądź" shows on the bike only when E would work
	var pedal := Input.is_action_pressed("move_forward")
	var brake := Input.is_action_pressed("move_back")
	var hard := pedal and not brake and can_sprint and Input.is_action_pressed("sprint")
	if not brake:
		_braked = false
	# S is the brake only while the bike really rolls forward. A trace of speed left over (a glance off a wall leaves
	# 0.0001 m/s) is standing: it must not count as "braked to a stop", or S held would do nothing until pressed again.
	if brake and speed > float(cfg["ground"]["stoppedSpeed"]):
		speed = maxf(0.0, speed - float(cfg["brakeDecel"]) * delta)
		_braked = true
	elif brake:
		speed = minf(speed, 0.0)
		if not _braked:
			speed = move_toward(speed, -float(cfg["reverseSpeed"]), float(cfg["accel"]) * delta)
	elif pedal:
		var pull: float = tow.speed_share() if tow != null else 1.0   # a cart behind: slower off the mark, lower top speed
		var top := float(cfg["sprintSpeed"] if hard else cfg["cruiseSpeed"]) * speed_factor * pull
		speed = move_toward(speed, top, (float(cfg["accel"]) * pull if speed < top else float(cfg["coastDecel"])) * delta)
	else:
		speed = move_toward(speed, 0.0, float(cfg["coastDecel"]) * delta)

	var limit := max_steer(speed)
	look_back.tick(cfg, delta, Input.get_axis("move_right", "move_left"))
	var want := Input.get_axis("move_right", "move_left") * limit
	steer = clampf(lerpf(steer, want, 1.0 - exp(-float(cfg["steerEase"]) * delta)), -limit, limit)
	yaw_rate = speed / float(cfg["wheelbase"]) * tan(steer)
	var stood := body.global_transform   # where the tick began: a cart that cannot follow takes it back
	var speed_was := speed
	body.rotation.y += yaw_rate * delta
	if yaw_rate != 0.0 and not ground.wheel_free(body):
		body.rotation.y = stood.basis.get_euler().y   # the front wheel is against a wall on that side: no turning into it
		yaw_rate = 0.0
	var was_grounded := bool(ground.get("grounded"))
	ground.move(body, delta, gravity)
	if tow != null and not tow.follow(body, delta):
		body.global_transform = stood
		body.velocity = Vector3.ZERO
		speed = 0.0
		yaw_rate = 0.0
		tow.blocked(body, delta, speed_was)
	# The lean is what the turn needs, but it gets there at leanRateDeg: a hit that stops the turn does not snap the view upright.
	lean = move_toward(lean, atan(speed * yaw_rate / G), deg_to_rad(float(cfg["leanRateDeg"])) * delta)
	# A step of the body onto an obstacle or off it: the view and the model follow it smoothly (pose_view).
	# (What a slope alone raises it by is no step: the view goes up a ramp with the body.)
	var stepped := body.global_position.y - stood.origin.y - float(ground.get("slope_dy"))
	if was_grounded and bool(ground.get("grounded")) and absf(stepped) <= float(cfg["rollOverM"]) + float(cfg["ground"]["stepSlackM"]):
		var most := float(cfg["ground"]["viewDropMaxM"])
		view_drop = clampf(view_drop + stepped, -most, most)
	_mark_tick()
	return hard and speed > 0.0

# The front wheel's drum on the rider's body (bike_ground.gd).
func front_ball() -> CollisionShape3D:
	return _ball

# The mouse (player.look): radians, x = right, y = down. The head only.
func turn_head(by: Vector2) -> void:
	if look_back.held:
		return   # looking over the shoulder: the mouse waits
	look_back.turned(-by.x)
	var limit := deg_to_rad(float(cfg["headYawLimitDeg"]))
	head_yaw = clampf(head_yaw - by.x, -limit, limit)
	pitch = clampf(pitch - by.y * (-1.0 if bool(Engine.get_meta("invert_y", false)) else 1.0), -PITCH_LIMIT, PITCH_LIMIT)
	_set_head(view_roll(), 0.0, 1.0)

# The view's share of the lean; none with the menu's "no tilt".
func view_roll(of_lean := lean) -> float:
	return of_lean * float(cfg["cameraLeanShare"]) if bool(Engine.get_meta("tilt_on", true)) else 0.0

# The head leans with the bike (about the bike's line, so looking sideways in a turn it nods, it does not roll), then turns, then nods.
func _head_basis(roll: float, extra_yaw: float, f := 1.0) -> Basis:
	return Basis(Vector3.UP, extra_yaw) * Basis(Vector3.BACK, roll) * Basis(Vector3.UP, look_back.yaw(head_yaw, cfg, f)) * Basis(Vector3.RIGHT, look_back.pitch(pitch, cfg, f))

# The head's turn, and the eyes' place against the head: leaned over with the bike and down by a step not yet followed.
# That offset sits on the camera, not on the head: player.gd blends the head's own position between two ticks in the
# body's frame, which only turns on ticks, so an offset to the side there would swing ahead of the blended turn (the eye
# sawed 2.5 mm a frame in turns above 60 fps). Here it is turned back by the same `yaw_back` as the view.
func _set_head(roll: float, yaw_back: float, f: float) -> void:
	_head.basis = _head_basis(roll, yaw_back, f)
	var eye_now := lerpf(_prev_eye, _now_eye, f)
	var off := Vector3(-sin(roll) * eye_now, cos(roll) * eye_now - eye_now - lerpf(_prev_drop, _now_drop, f), 0.0)
	_cam.position = _head.basis.inverse() * (Basis(Vector3.UP, yaw_back) * off)

# Before every physics tick: the head and the eyes as the last tick left them, not as the last drawn frame blended
# them (player.gd does the same for what it blends), so a tick never reads a pose from between two ticks.
func _back_to_tick() -> void:
	if rider != null and is_instance_valid(_head) and _head.is_inside_tree():
		_set_head(view_roll(_now_lean), 0.0, 1.0)

# Where the head points against the bike right now, the look over the shoulder included (radians, plus = left).
func looking_yaw() -> float:
	return look_back.yaw(head_yaw, cfg)

# Where the eyes are this tick (player.gd, after its own camera step and before it stores the view).
func pose_view(delta: float) -> void:
	if rider == null:
		return
	eye = lerpf(eye, float(cfg["eyeHeight"]), 1.0 - exp(-float(cfg["eyeEase"]) * delta))
	var roll := view_roll()
	view_drop = lerpf(view_drop, 0.0, 1.0 - exp(-float(cfg["eyeEase"]) * delta))
	_prev_drop = _now_drop
	_now_drop = view_drop
	_prev_eye = _now_eye
	_now_eye = eye
	_head.position = Vector3(0.0, eye, 0.0)   # straight above the tyres' line; the lean is on the camera (_set_head)
	_set_head(roll, 0.0, 1.0)
	_pivot.transform = Transform3D(_tipped(lean), Vector3.DOWN * view_drop)

# The model's lean into the turn, and its nose up or down with a slope (bike_pitch.gd).
func _tipped(lean_now: float) -> Basis:
	return Basis(Vector3.RIGHT, float(ground.get("pitch").get("angle")) if ground != null else 0.0) * Basis(Vector3.BACK, lean_now)

func _mark_tick() -> void:
	_prev_at = _now_at
	_prev_yaw = _now_yaw
	_prev_lean = _now_lean
	_now_at = rider.global_position
	_now_yaw = rider.rotation.y
	_now_lean = lean

# Frames drawn between two ticks: the body only moves and turns on ticks, the player's camera is blended between them
# (player.gd _place_view), so the bike and the turn of the view are blended the same way, or the bar would judder in the view.
func _process(_delta: float) -> void:
	if rider == null or rider.global_position != _now_at:
		return
	var f := Engine.get_physics_interpolation_fraction()
	var yaw_back := angle_difference(_now_yaw, lerp_angle(_prev_yaw, _now_yaw, f))
	var behind := rider.global_basis.inverse() * (_prev_at.lerp(_now_at, f) - _now_at)
	var lean_now := lerpf(_prev_lean, _now_lean, f)
	_pivot.transform = Transform3D(Basis(Vector3.UP, yaw_back) * _tipped(lean_now), behind + Vector3.DOWN * lerpf(_prev_drop, _now_drop, f))
	_set_head(view_roll(lean_now), yaw_back, f)
	if tow != null:
		tow.view.show(f)   # the cart is drawn between its ticks as the bike is

func _quiet_ticks() -> int:
	return roundi(float(cfg["regrabQuietS"]) * Engine.physics_ticks_per_second)

func _note(text: String) -> void:
	last_note = text
	var places := get_node_or_null("/root/Places")
	if places != null and DisplayServer.get_name() != "headless":
		places.show_note(text, float(cfg["hintSeconds"]))
