# The scrap cart (#850): a handcart by your vehicle. E on the handle takes it, E or Esc lets go. While you hold it, this
# script moves both of you (player.gd calls push_tick): the cart goes where its nose points, you walk behind the handle.
# Nothing is pushed by physics forces, so nothing can jitter or be thrown through a wall: each tick a new pose is tried and
# taken only if the cart's box is free, the floor under it has no step, and you can walk to the handle. Down a ledge of
# up to maxDropM it does roll, where it can get all the way down (#1234, cart_descent.gd).
# Its load is not the bag: it is the take-home only if the cart stands at the exit when you leave (raid_run.gd).
# Online the host's cart is the truth (net_loot.gd section 4). Numbers: data/cart.json. Test: test/cart_test.gd.
extends CharacterBody3D

const GameData := preload("res://scripts/game_data.gd")
const InteractableScript := preload("res://scripts/interactable.gd")
const Art := preload("res://scripts/scrap_cart_art.gd")
const SackItems := preload("res://scripts/bag_sack_items.gd")
const Sfx := preload("res://scripts/sfx.gd")
const CartSound := preload("res://scripts/cart_sound.gd")
const Throwing := preload("res://scripts/throwing.gd")
const MenuKeys := preload("res://scripts/menu_keys.gd")
const Descent := preload("res://scripts/cart_descent.gd")
const Tug := preload("res://scripts/cart_tug.gd")

const GROUP := "scrap_cart"
const HANDLE_Z := 1.1       # where your feet are, behind the axle
const BOX_SIZE := Vector3(0.84, 0.67, 1.2)
const BOX_AT := Vector3(0.0, 0.465, -0.1)  # bottom at 0.13: kerbs are judged by the floor rays, not by the box
const SAMPLE_X := [-0.38, 0.0, 0.38]
const SAMPLE_Z := [-0.66, -0.44, -0.22, 0.0, 0.23, 0.45]
const AXLE_ROW := 3          # SAMPLE_Z[3] = 0: the row under the wheels
const MASK := WorldLayers.BODY | (1 << 2)  # world, wire mesh and the guard's dog

# The wheels turned (#851): the sound listens (cart_sound.gd); the noise guards hear is _rattle() below.
signal rolled(metres: float, load_kg: float)

var place_id := ""
var load_ids: Array = []    # item ids on the bed, bottom first
var pusher: Node3D = null   # my player while I hold it
var holder := 0             # online: who holds it (player id, 0 = nobody)
var last_pusher := 0        # host / lone: who pushed it last, and how long ago (s); a cuffed player loses that load (#965)
var last_ago := 0.0
var net_loot: Node = null   # tests only, as in pickup_item.gd
var gs_node: Node = null    # tests only: each side of a room has its own save
var slow := false           # crouch key held while pushing (#925): half speed, quieter
var hitch: Node = null      # the bike that tows me (#1179, ride_bike.gd / bike_tow.gd): my handle hangs on its hook
var finished := false       # the raid is over: nothing is written to the save any more
var _left_early := false    # host: I walked out while a friend is still on the raid; the cart stays in use until he is out too
var _exit_at := Vector3.ZERO
var cfg: Dictionary
var _speed := 0.0
var _want_yaw := 0.0
var _was_e := true
var _let_go_frame := -1
var _pose_left := 0.0
var _load_view: Node3D
var _shown_load: Array = []
var _look: Node3D
var _lag := Transform3D.IDENTITY  # where the picture still is behind a pose from the network (#852); it closes up at netSmooth
var _wanted := false        # guest: I asked for the handle and wait for the host's yes (a late echo must not re-grab)
var _clank_news := false    # a knock the others have not been told of yet
var last_note := ""         # the last line said about the cart (tests)
var sound: Node3D           # cart_sound.gd
var rattle := 0.0           # the noise the cart makes right now (the player's noise scale: 1 = a sprint, may pass it)
var ground := ""            # what the wheels stand on (a NOISE.rough key)
var clanks := 0             # hard knocks so far: a wall, a step, a rail (tests)
var _noise: Dictionary
var _spot: Dictionary = {}
var spot_override: Dictionary = {}  # "pos" / "yawDeg" instead of data/cart.json's (depot 6 entries, #1157); set before _ready
var _ground_left := 0.0     # metres until the ground is looked at again
var _clear_m := 0.0         # metres rolled since the last blocked knock
var _clank_left := 0.0
var tug: RefCounted          # the way out when it is wedged (cart_tug.gd)

static func placed(id: String) -> Node:
	var cart: Node = load("res://scripts/scrap_cart.gd").new()
	cart.place_id = id
	return cart

# The place's cart (null = none here).
static func of(node: Node) -> Node:
	return node.get_tree().get_first_node_in_group(GROUP) if node.is_inside_tree() else null

# The cart close enough to the player to load onto (null = none).
static func reachable(node: Node) -> Node:
	var cart := of(node)
	if cart == null:
		return null
	var player := node.get_tree().get_first_node_in_group("player") as Node3D
	if player == null or player.global_position.distance_to(cart.global_position) > float(cart.cfg["loadReachM"]):
		return null
	return cart

func _ready() -> void:
	name = "ScrapCart"
	add_to_group(GROUP)
	var data := GameData.load_data("cart")
	cfg = data["CART"]
	_noise = data["NOISE"]
	collision_layer = 1
	collision_mask = 0
	set_meta("no_climb", true)
	set_meta("surface", "metal")
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = BOX_SIZE
	shape.shape = box
	shape.position = BOX_AT
	add_child(shape)
	_look = Art.build()
	add_child(_look)
	preload("res://scripts/cart_wheels.gd").attach(_look)   # the wheels turn when it rolls (#1178)
	_load_view = Node3D.new()
	_load_view.name = "Load"
	add_child(_load_view)
	tug = Tug.new(self)
	sound = CartSound.new()
	sound.name = "Sound"
	add_child(sound)
	rolled.connect(func(metres: float, _kg: float) -> void:
		sound.roll(metres, load_share(), float((_noise["rough"] as Dictionary).get(ground, 1.0)) * (float(_noise["slowNoiseFactor"]) if slow else 1.0)))
	var it := InteractableScript.new()
	it.name = "Handle"
	it.prompt_text = "Złap wózek"
	it.max_distance = float(cfg["grabM"])
	it.add_box(Vector3(0.9, 0.5, 0.45), Vector3(0, 0.8, Art.HANDLE.z))
	add_child(it)
	it.used.connect(_on_handle)
	var spot: Dictionary = (data["PLACES"] as Dictionary).get(place_id, {})
	if not spot_override.is_empty():
		spot = spot.duplicate()   # never into the GameData cache
		spot.merge(spot_override, true)
	_spot = spot
	var entry: Dictionary = {}
	var loot := _link()
	if loot == null or loot.is_host():
		entry = (_gs().state["cart"] as Dictionary).get(place_id, {})
	if _valid(entry):
		_apply(entry)
	elif not spot.is_empty():
		var p: Array = spot["pos"]
		position = Vector3(p[0], p[1], p[2])
		rotation.y = deg_to_rad(float(spot["yawDeg"]))
		_show_load()
	if loot != null:
		loot.cart = self
		if not loot.is_host():
			loot.cart_send("hello", {})

func _gs() -> Node:
	return gs_node if gs_node != null else get_node("/root/GameState")

func _link() -> Node:
	return net_loot if net_loot != null else NetLoot.shared(self)

func _my_id() -> int:
	var loot := _link()
	return 1 if loot == null else int(loot.my_id())

# ---- the load ----

func weight_of(id: String) -> float:
	return float(GameData.load_data("items")["ITEMS"][id]["weightKg"])

func load_kg() -> float:
	var kg := 0.0
	for id in load_ids:
		kg += weight_of(String(id))
	return kg

func capacity() -> float:
	return float(cfg["capacityKg"])

func has_room(id: String) -> bool:
	return not finished and load_kg() + weight_of(id) <= capacity() + 1e-9

func load_share() -> float:
	return clampf(load_kg() / capacity(), 0.0, 1.0)

func push_speed() -> float:
	return lerpf(float(cfg["pushSpeed"]), float(cfg["fullSpeed"]), load_share())

# The speed a full push aims for right now (the slow push of #925 included).
func top_speed() -> float:
	return push_speed() * (float(cfg["slowSpeedFactor"]) if slow else 1.0)

func add_item(id: String) -> bool:
	if not has_room(id):
		return false
	load_ids.append(id)
	_changed()
	var loot := _link()
	if loot != null and not loot.is_host():
		loot.cart_send("add", {"item": id})
	return true

# The top piece goes back into the bag. Online a guest asks the host, so two friends cannot get the same piece.
func take_top() -> bool:
	if load_ids.is_empty():
		return false
	var id := String(load_ids.back())
	if not _gs().bag_fits(id):
		return false
	var loot := _link()
	if loot != null and not loot.is_host():
		loot.cart_send("take", {"item": id})
		return true
	load_ids.pop_back()
	_gs().bag_add(id)
	_changed()
	return true

# Caught: what was on the bed is gone. A guest only loses it if it was in his hands.
func lose_load() -> void:
	var loot := _link()
	var mine := pusher != null
	if not mine and loot != null and loot.is_host() and loot.others_inside():
		return  # caught elsewhere while a friend still has the cart: its load is his to bring (#852)
	release()
	if loot != null and not loot.is_host():
		if mine:
			loot.cart_send("lost", {})
		return
	load_ids.clear()
	_changed()

func _mark(id: int) -> void:
	last_pusher = id
	last_ago = 0.0

# Cuffed (RaidRun.cuffed, on the caught player's machine): the load goes only if he pushes it or was the last to, within
# caughtAfterPushS. The host owns the cart, so a guest asks him.
func cuffed_player() -> void:
	var loot := _link()
	release()
	if loot != null and not loot.is_host():
		loot.cart_send("caught", {})
		return
	_confiscate(_my_id())

func _confiscate(id: int) -> void:
	if finished or last_pusher != id or last_ago > float(cfg["caughtAfterPushS"]):
		return
	load_ids.clear()
	_changed()

# The raid is over. `collect`: a clean exit; with the cart at `exit_at` its load goes into the bag, past the bag's limit.
# Either way the next raid finds an empty cart by the vehicle again.
func finish_raid(exit_at: Vector3, collect: bool) -> Array:
	release()
	var loot := _link()
	if loot != null and not loot.is_host():
		finished = true
		return []
	if loot != null and loot.others_inside():  # I am only the first out: the cart pays out when the last one is (#852)
		_left_early = true
		_exit_at = exit_at
		return []
	return _pay_out(exit_at, collect)

# Host, from net_raid.gd when the last of the raid is out: the cart I left behind counts where it stands now.
func raid_done(states: Dictionary) -> void:
	if _left_early and not finished:
		_pay_out(_exit_at, states.values().has("clean"))

func _pay_out(exit_at: Vector3, collect: bool) -> Array:
	var loot := _link()
	var brought: Array = []
	if collect and Vector2(global_position.x - exit_at.x, global_position.z - exit_at.z).length() <= float(cfg["exitRadiusM"]):
		brought = load_ids.duplicate()
		if loot != null:  # a joint raid: the cart is everybody's, so is what came home on it (#852)
			for id: String in brought:
				_gs().add_item(id)
			if not brought.is_empty():
				loot.cart_home(brought)
		else:
			(_gs().state["bag"] as Array).append_array(brought)
			if not brought.is_empty():
				_gs().bag_changed.emit()
	load_ids.clear()
	_changed()
	finished = true
	(_gs().state["cart"] as Dictionary).erase(place_id)
	return brought

# ---- holding ----

func _on_handle() -> void:
	if Engine.get_physics_frames() == _let_go_frame or pusher != null or finished:
		return
	if hitch != null and not hitch.call("unhitch", get_tree().get_first_node_in_group("player")):
		return  # "Odczep wózek": no room to take it off the hook (the bike says so)
	var loot := _link()
	if loot != null:
		if holder != 0 and holder != _my_id():
			_busy()  # a friend has it
			return
		if not loot.is_host():
			_wanted = true
			loot.cart_send("grab", {})
			return
	grab(get_tree().get_first_node_in_group("player") as Node3D)

func handle_spot() -> Vector3:
	return global_position + global_basis.z * HANDLE_Z

func grab(player: Node3D) -> bool:
	if player == null or pusher != null or player.get("hands_free") == false or player.get("ladder_active") == true:
		return false
	var body := player as CharacterBody3D
	add_collision_exception_with(body)
	body.add_collision_exception_with(self)
	var motion := handle_spot() - body.global_position
	motion.y = 0.0
	var from := body.global_transform
	from.origin.y += float(cfg["maxStepM"]) + 0.03
	if body.test_move(from, motion):
		_free_player(body)
		_note("Nie ma jak stanąć za wózkiem.")
		return false
	_close_up()  # the one who pushes sees the cart where it is
	body.global_position += motion
	body.rotation.y = rotation.y
	body.velocity = Vector3.ZERO
	pusher = body
	holder = _my_id()
	_mark(holder)
	_speed = 0.0
	_want_yaw = rotation.y
	_was_e = true
	ground = ""  # moved here by hand: standing on a rail is not crossing it
	_clear_m = float(_noise["rearmM"])
	body.set("cart", self)
	tug.call("start")
	var throwing := body.get_node_or_null("Throwing")
	if throwing != null:
		throwing.call("cancel")
	_note("Pchasz wózek. %s albo %s: cicho. E albo Esc: puść." % [MenuKeys.key_name("crouch_hold"), MenuKeys.key_name("crouch_toggle")])
	var loot := _link()
	if loot != null and loot.is_host():
		loot.cart_broadcast(entry())
	return true

func release() -> void:
	_wanted = false
	if pusher == null:
		return
	var body := pusher as CharacterBody3D
	pusher = null
	slow = false
	_mark(_my_id())
	holder = 0
	_let_go_frame = Engine.get_physics_frames()
	_speed = 0.0
	tug.call("rest")
	if is_instance_valid(body):
		body.set("cart", null)
		body.velocity = Vector3.ZERO
		_free_player(body)
	_changed()
	var loot := _link()
	if loot != null and not loot.is_host():
		loot.cart_send("release", _pose())

func _free_player(body: CharacterBody3D) -> void:
	remove_collision_exception_with(body)
	body.remove_collision_exception_with(self)

func _input(event: InputEvent) -> void:
	var k := event as InputEventKey
	if pusher != null and k != null and k.pressed and not k.echo and k.physical_keycode == KEY_ESCAPE:
		release()
		get_viewport().set_input_as_handled()  # Esc lets go; it does not open the pause as well

# With the handle in your hands one thing can still be used: a bike's hitch (#1179). E on it hooks the cart on
# (ride_bike.gd does it), so that press does not let go.
func may_use(it: Variant) -> bool:
	return it is Node and (it as Node).has_meta("cart_hitch")

# The mouse (player.look): it only says where you want to go, the cart turns there at its own pace.
func turn(radians: float) -> void:
	_want_yaw += radians

# One physics tick of pushing, called by player.gd instead of its own walking.
func push_tick(body: CharacterBody3D, delta: float, speed_factor: float, gravity: float) -> void:
	var e := Input.is_action_pressed("interact")
	if e and not _was_e and not may_use(body.get("aimed")):
		release()
		return
	_was_e = e
	# Crouching is off while pushing, so either crouch key is free: held, it means "gently".
	slow = Input.is_action_pressed("crouch_hold") or Input.is_action_pressed("crouch_toggle")
	tug.call("pull", body, delta)  # Space on a wedged cart jerks it free (cart_tug.gd)
	var before := global_position
	var drive := Input.get_axis("move_back", "move_forward")
	var turn_in := Input.get_axis("move_right", "move_left")
	var step := _advance(body, delta, drive, turn_in, speed_factor)
	var motion: Vector3 = step[0]
	var stopped: bool = step[1]  # could not roll on: a wall, a step, a door frame
	var speed_was: float = step[2]
	body.rotation.y = rotation.y
	body.velocity = Vector3(motion.x / delta, 0.0 if body.is_on_floor() else body.velocity.y - gravity * delta, motion.z / delta)
	# What _try let me walk over (the ledge the cart came down) is higher than the round feet roll onto: step up.
	var stairs: Variant = body.get("_stairs")
	if stairs != null and body.is_on_floor():
		stairs.call("step_up", body, motion)
	body.move_and_slide()
	var went := Vector2(global_position.x - before.x, global_position.z - before.z).length()
	_rattle(delta, went, stopped and speed_was >= float(_noise["hitSpeed"]))
	if went > 0.001:
		rolled.emit(went, load_kg())
	_send_pose(delta)
	tug.call("watch", body, delta, drive, turn_in)

# One tick of the cart itself for this drive (+1 nose first) and turn (+1 left): as much of both as is free. Returns
# [the walk the one who pushes has to make, whether it could not roll on, the speed it tried]. `dry`: only tried out,
# by the tug asking whether the hands could get away (cart_tug.gd), which puts the cart back.
func _advance(body: CharacterBody3D, delta: float, drive: float, turn_in: float, speed_factor: float, dry := false) -> Array:
	var rate := deg_to_rad(float(cfg["turnRateDeg"]))
	var lead_max := deg_to_rad(float(cfg["maxTurnLeadDeg"]))
	var lead := clampf(wrapf(_want_yaw + turn_in * rate * delta - rotation.y, -PI, PI), -lead_max, lead_max)
	_want_yaw = rotation.y + lead
	var yaw_step := clampf(lead, -rate * delta, rate * delta)
	_speed = move_toward(_speed, drive * top_speed() * speed_factor, float(cfg["accel"]) * delta)
	var speed_was := absf(_speed)
	for attempt: Array in [[_speed, yaw_step], [_speed, 0.0], [0.0, yaw_step]]:
		var found: Variant = _try(body, float(attempt[0]) * delta, float(attempt[1]), dry)
		if found != null:
			return [found, float(attempt[0]) == 0.0, speed_was]
	_speed = 0.0
	_want_yaw = rotation.y
	return [Vector3.ZERO, true, speed_was]

# Moves the cart if it can go there and returns the walk the player has to make; null = blocked (nothing changes).
# `dry`: nobody is at the handle yet, so the walk is asked of the place he would stand, not of where he is now.
func _try(body: CharacterBody3D, dist: float, dyaw: float, dry := false) -> Variant:
	var yaw := rotation.y + dyaw
	var back := Basis(Vector3.UP, yaw).z
	var to := global_position - back * dist
	if not _lead_free(body, global_position, to, yaw, dist):
		return null
	var ground: Variant = _ground(body, to, yaw)
	var free: bool = ground != null and _clear(body, Vector3(to.x, ground, to.z), yaw)
	if not free:
		# Not a floor it rolls on as it is: it may still be the way down off a low ledge (#1234, cart_descent.gd).
		var down: Variant = Descent.ground(self, body, to, yaw, dist)
		if down != null:
			ground = down
			free = true
	if ground == null:
		return null
	to.y = ground
	var stands := body.global_transform
	if dry:
		stands.origin = handle_spot()
		stands.origin.y = maxf(global_position.y, _stand_y(body, stands.origin))
	var walk := to + back * HANDLE_Z - stands.origin
	walk.y = 0.0
	# The one who pushes walks over what the cart came down from (maxDropM), so he is never the reason it stays
	# half way down; he does not climb on: the floor at the handle is at most a ledge and a step above the wheels.
	var from := stands
	from.origin.y += float(cfg["maxDropM"]) + 0.03
	# A dry try asks whether his capsule would be free there: test_move would take along whatever else is on him now.
	if walk.length() > 0.0005 and ((not _stand_free(body, from.origin + walk) if dry else body.test_move(from, walk)) or _stand_y(body, to + back * HANDLE_Z) > to.y + float(cfg["maxDropM"]) + float(cfg["maxStepM"]) + Descent.TOL):
		return null
	# Already stuck in something (a door shut on it): backing out is allowed.
	if not free and (dist >= 0.0 or _clear(body, global_position, rotation.y)):
		return null
	global_position = to
	rotation.y = yaw
	return walk

# Between two ticks the floor points jump up to 4 cm, so a thing thinner than that (a rod, a pipe on the ground) could
# pass between them unseen and leave the cart astride it, unable to roll either way (#1234). The leading row of points
# is therefore also asked every centimetre of the way from `a` to `b`: nothing there may stand a step above it.
const SWEEP_M := 0.01
func _lead_free(body: CharacterBody3D, a: Vector3, b: Vector3, yaw: float, dist: float, every := SWEEP_M) -> bool:
	if dist == 0.0:
		return true
	var space := get_world_3d().direct_space_state
	var basis_at := Basis(Vector3.UP, yaw)
	var lead: float = SAMPLE_Z[0] if dist > 0.0 else SAMPLE_Z[-1]
	var most := float(cfg["maxStepM"]) + tan(deg_to_rad(float(cfg["maxSlopeDeg"]))) * 0.22
	var n := maxi(1, ceili(absf(dist) / every))
	var q := PhysicsRayQueryParameters3D.create(a, b, 1, [get_rid(), body.get_rid()])   # one query, aimed anew for each ray
	for x: float in SAMPLE_X:
		var ref := INF
		for k in n:
			var p := a.lerp(b, float(k) / n) + basis_at * Vector3(x, 0.0, lead)
			p.y = a.y
			q.from = p + Vector3.UP * 0.8
			q.to = p + Vector3.DOWN * 0.6
			var hit := space.intersect_ray(q)
			if hit.is_empty():
				continue
			var y: float = (hit["position"] as Vector3).y
			if y > ref + most:
				return false
			ref = minf(ref, y) if k > 0 else y
	return true

# Would the pusher's capsule, feet at `at`, touch nothing (the cart itself aside)?
func _stand_free(body: CharacterBody3D, at: Vector3) -> bool:
	var shape := body.get_node("CollisionShape3D") as CollisionShape3D
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape.shape
	q.transform = Transform3D(Basis.IDENTITY, at + shape.position)
	q.collision_mask = body.collision_mask
	q.exclude = [get_rid(), body.get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

# The floor where the one who pushes would stand (far below when there is none: he may walk off an edge as before).
func _stand_y(body: CharacterBody3D, at: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.8, at + Vector3.DOWN * 0.6, 1, [get_rid(), body.get_rid()])
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	return -INF if hit.is_empty() else (hit["position"] as Vector3).y

# `lift`: the box's bottom is this much higher (on the way down a ledge of exactly 13 cm it only touches the edge).
func _clear(body: CharacterBody3D, at: Vector3, yaw: float, lift := 0.0) -> bool:
	var box := BoxShape3D.new()
	box.size = BOX_SIZE - Vector3(0.0, lift, 0.0)
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.transform = Transform3D(Basis(Vector3.UP, yaw), at) * Transform3D(Basis.IDENTITY, BOX_AT + Vector3(0.0, lift * 0.5, 0.0))
	q.collision_mask = MASK
	q.exclude = [get_rid(), body.get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

# The floor height under the axle at this pose; null when there is a step, a kerb, too steep a slope or no floor.
func _ground(body: CharacterBody3D, at: Vector3, yaw: float) -> Variant:
	var h: Variant = _heights(body, at, yaw)
	return null if h == null else _flat(h, global_position.y)

# The floor under the cart's 6 x 3 points at this pose (rows front to back); null when one of them has none.
func _heights(body: CharacterBody3D, at: Vector3, yaw: float) -> Variant:
	var space := get_world_3d().direct_space_state
	var basis_at := Basis(Vector3.UP, yaw)
	var h: Array = []
	var q := PhysicsRayQueryParameters3D.create(at, at, 1, [get_rid(), body.get_rid()])   # one query, aimed anew for each ray
	for z: float in SAMPLE_Z:
		var row: Array = []
		for x: float in SAMPLE_X:
			var p := at + basis_at * Vector3(x, 0.0, z)
			q.from = p + Vector3.UP * 0.8
			q.to = p + Vector3.DOWN * 0.6
			var hit := space.intersect_ray(q)
			if hit.is_empty():
				return null
			row.append((hit["position"] as Vector3).y)
		h.append(row)
	return h

# Those heights as a floor to roll on, coming from the height `from_y`: the axle's height, or null (a step, a slope).
func _flat(h: Array, from_y: float) -> Variant:
	var slope := tan(deg_to_rad(float(cfg["maxSlopeDeg"])))
	var step := float(cfg["maxStepM"])
	for i in SAMPLE_Z.size():
		for j in SAMPLE_X.size():
			if i > 0 and absf(h[i][j] - h[i - 1][j]) > step + slope * (SAMPLE_Z[i] - SAMPLE_Z[i - 1]):
				return null
			if j > 0 and absf(h[i][j] - h[i][j - 1]) > step + slope * (SAMPLE_X[j] - SAMPLE_X[j - 1]):
				return null
	var axle: float = h[AXLE_ROW][1]
	if absf(axle - from_y) > step + slope * 0.1:
		return null
	return axle

# ---- the rattle (#851) ----

# How loud the rolling cart is: empty..full by load, times the ground, quieter the slower you push. Numbers: cart.json NOISE.
func noise_level(on: String, speed_share: float, gently := false) -> float:
	var loud := lerpf(float(_noise["empty"]), float(_noise["full"]), load_share())
	loud *= float((_noise["rough"] as Dictionary).get(on, 1.0))
	loud = minf(float(_noise["max"]), loud * lerpf(float(_noise["slowShare"]), 1.0, clampf(speed_share, 0.0, 1.0)))
	return loud * (float(_noise["slowNoiseFactor"]) if gently else 1.0)

func clank_level() -> float:
	return lerpf(float(_noise["clankEmpty"]), float(_noise["clankFull"]), load_share())

# One tick of the pushed cart: what it sounds like and what the guards hear (through the player's noise, like his steps).
func _rattle(delta: float, went: float, hit: bool) -> void:
	_clank_left = maxf(0.0, _clank_left - delta)
	_clear_m += went
	_ground_left -= went
	if went > 0.001 and (ground == "" or _ground_left <= 0.0):
		_ground_left = float(_noise["sampleM"])
		var now := ground_kind()
		if now == "metal" and ground != "" and ground != "metal":
			_clank()  # a wheel over a rail
		ground = now
	if hit and _clear_m >= float(_noise["rearmM"]):  # held against the wall it knocks once, not every tick
		_clear_m = 0.0
		_clank()
	rattle = noise_level(ground, went / delta / top_speed(), slow) if went > 0.001 else 0.0
	if _clank_left > 0.0:
		rattle = maxf(rattle, clank_level())
	var ears: Variant = pusher.get("stealth") if pusher != null else null
	if rattle > 0.0 and ears is Node:
		(ears as Node).call("report_cart", rattle, float(_noise["hold"]))

func _clank() -> void:
	clanks += 1
	_clank_news = true
	_clank_left = float(_noise["clankHold"])
	sound.clank(load_share())

# What is under the wheels: a "surface" tag of the floor, else the place's floor map (rails, ballast ...), and concrete inside
# one of the place's slab yards is "slabs" (the joints knock).
func ground_kind() -> String:
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3.UP * 0.5, global_position + Vector3.DOWN * 0.6, 1, [get_rid()])
	if pusher is CollisionObject3D:
		q.exclude = [get_rid(), (pusher as CollisionObject3D).get_rid()]
	var hit := get_world_3d().direct_space_state.intersect_ray(q)
	if hit.is_empty():
		return "concrete"
	var n: Node = hit.get("collider") as Node
	for _k in 4:
		if n == null:
			break
		if n.has_meta("surface") and (_noise["rough"] as Dictionary).has(String(n.get_meta("surface"))):
			return String(n.get_meta("surface"))
		n = n.get_parent()
	var found := Throwing.surface_of_hit(hit, self)
	if found == "concrete":
		for r: Array in _spot.get("slabs", []):
			if global_position.x >= float(r[0]) and global_position.z >= float(r[1]) and global_position.x <= float(r[2]) and global_position.z <= float(r[3]):
				return "slabs"
	return found

# ---- save and the room ----

func entry() -> Dictionary:
	var e := _pose()
	e["load"] = load_ids.duplicate()
	e["holder"] = holder
	return e

# Where it is, how it is pushed and whether it has just knocked: what the others need to see and hear it.
func _pose() -> Dictionary:
	return {"pos": [global_position.x, global_position.y, global_position.z], "yaw": rotation.y, "slow": slow, "clank": _clank_news}

static func _valid(e: Dictionary) -> bool:
	var pos: Variant = e.get("pos")
	if not (pos is Array and (pos as Array).size() == 3 and e.get("load") is Array):
		return false
	var items: Dictionary = GameData.load_data("items")["ITEMS"]
	return (e["load"] as Array).all(func(id: Variant) -> bool: return id is String and items.has(id))

func _apply(e: Dictionary) -> void:
	var p: Array = e["pos"]
	position = Vector3(p[0], p[1], p[2])
	rotation.y = float(e.get("yaw", 0.0))
	load_ids = (e["load"] as Array).duplicate()
	_show_load()

# Kept in the save the way thrown-out things are (in place; the game writes the file). Online the host tells the room.
func _persist() -> void:
	if finished:
		return
	var loot := _link()
	if loot != null and not loot.is_host():
		return
	(_gs().state["cart"] as Dictionary)[place_id] = {"pos": _pose()["pos"], "yaw": rotation.y, "load": load_ids.duplicate()}

func _changed() -> void:
	_show_load()
	_persist()
	var loot := _link()
	if loot != null and loot.is_host():
		loot.cart_broadcast(entry())
		_clank_news = false

func _send_pose(delta: float) -> void:
	_persist()
	var loot := _link()
	_pose_left -= delta
	if loot == null or _pose_left > 0.0:
		return
	_pose_left = 1.0 / float(cfg["netPosesPerSecond"])
	if loot.is_host():
		loot.cart_broadcast(entry())
	else:
		loot.cart_send("pose", _pose())
	_clank_news = false

# A friend pushes it and here is where to: the body goes there at once (guards, exit), the picture follows smoothly, and the
# wheels are heard from here. A jump of over 2 m (a late joiner) is not rolled.
func _follow(e: Dictionary, pos: Vector3, yaw: float) -> void:
	var seen := global_transform * _lag
	var from := global_position
	position = pos
	rotation.y = yaw
	var went := Vector2(global_position.x - from.x, global_position.z - from.z).length()
	_lag = global_transform.affine_inverse() * seen
	slow = bool(e.get("slow", false))
	if bool(e.get("clank", false)):
		_clank_news = true  # the host passes it on
		sound.clank(load_share())
	if went > 2.0:
		_close_up()
		return
	if went > 0.001:
		_ground_left -= went
		if ground == "" or _ground_left <= 0.0:
			_ground_left = float(_noise["sampleM"])
			ground = ground_kind()
		rolled.emit(went, load_kg())
	_show_lag()

func _close_up() -> void:
	_lag = Transform3D.IDENTITY
	_show_lag()

func _show_lag() -> void:
	_look.transform = _lag
	_load_view.transform = _lag

func _process(delta: float) -> void:
	if _lag != Transform3D.IDENTITY:
		_lag = _lag.interpolate_with(Transform3D.IDENTITY, 1.0 - exp(-delta * float(cfg["netSmooth"])))
		if _lag.origin.length() < 0.001 and _lag.basis.is_equal_approx(Basis.IDENTITY):
			_lag = Transform3D.IDENTITY
		_show_lag()

func _busy() -> void:
	_note("Ktoś już pcha")

# Host: a guest's wish (net_loot.gd has checked he is in the room).
func net_op(from: int, op: String, data: Dictionary) -> void:
	var loot := _link()
	if loot == null or finished:
		return
	var id := String(data.get("item", ""))
	var known: bool = (GameData.load_data("items")["ITEMS"] as Dictionary).has(id)
	match op:
		"grab":
			if holder == 0:
				holder = from
				_mark(from)
			elif holder != from:
				loot.cart_to(from, "busy", {})
		"release", "pose":
			if holder != from:
				return
			var pos: Variant = data.get("pos")
			if pos is Array and (pos as Array).size() == 3 and (pos as Array).all(func(c: Variant) -> bool: return (c is float or c is int) and is_finite(float(c))):
				_follow(data, Vector3(pos[0], pos[1], pos[2]), float(data.get("yaw", rotation.y)))
			_mark(from)
			if op == "release":
				holder = 0
		"add":
			if known:
				load_ids.append(id)  # he has it off the floor already: never lose it, even a little over the limit
		"take":
			var i := load_ids.rfind(id)
			if i >= 0:
				load_ids.remove_at(i)
				loot.cart_to(from, "give", {"item": id})
		"lost":
			load_ids.clear()
			holder = 0
		"caught":
			if holder == from:
				holder = 0
				_mark(from)
			_confiscate(from)
			return
		"hello":
			pass
		_:
			return
	_changed()

# Guest: what the host says.
func net_down(op: String, data: Dictionary) -> void:
	if op == "give":
		var id := String(data.get("item", ""))
		if not _gs().bag_add(id):
			_link().cart_send("add", {"item": id})
		return
	if op == "busy":
		_wanted = false
		_busy()
		return
	if op != "sync" or not _valid(data):
		return
	var who := int(data.get("holder", 0))
	if pusher != null and who == _my_id():
		load_ids = (data["load"] as Array).duplicate()  # I drive: only the load is news
		_show_load()
		return
	var p: Array = data["pos"]
	load_ids = (data["load"] as Array).duplicate()
	_show_load()
	_follow(data, Vector3(p[0], p[1], p[2]), float(data.get("yaw", 0.0)))
	holder = who
	if who == _my_id() and _wanted:
		_wanted = false
		if not grab(get_tree().get_first_node_in_group("player") as Node3D):
			_link().cart_send("release", _pose())

func _physics_process(delta: float) -> void:
	last_ago += delta
	if holder != 0:
		_mark(holder)
	var loot := _link()
	if loot != null and loot.is_host() and holder > 1 and not loot.has_player(holder):
		holder = 0  # he left the room with it
		_changed()

# A thing the bag could not take landed here (pickup_item.gd, cable_run.gd): say where it went.
func tell_loaded(id: String) -> void:
	var places := get_node_or_null("/root/Places")
	if places != null:
		places.show_note("Na wózek: %s" % String(GameData.load_data("items")["ITEMS"][id]["name"]), 2.5)

# A simple stack of the things' own models on the bed: rows from the front, then the next layer.
func _show_load() -> void:
	if _load_view == null or _shown_load == load_ids:
		return
	_shown_load = load_ids.duplicate()
	for c in _load_view.get_children():
		_load_view.remove_child(c)
		c.queue_free()
	var at := Vector3(-0.31, Art.BED_Y, -0.62)
	var row_d := 0.0
	var layer_h := 0.0
	for id in load_ids:
		var mi := MeshInstance3D.new()
		mi.mesh = SackItems.mesh_of(String(id))
		mi.material_override = SackItems.material()
		var box := mi.mesh.get_aabb()
		var k := minf(1.0, minf(0.62 / maxf(box.size.x, 0.01), 0.6 / maxf(box.size.z, 0.01)))
		var s := box.size * k
		if at.x + s.x > 0.32:
			at.x = -0.31
			at.z += row_d
			row_d = 0.0
		if at.z + s.z > 0.42:
			at = Vector3(-0.31, at.y + layer_h, -0.62)
			row_d = 0.0
			layer_h = 0.0
		mi.scale = Vector3.ONE * k
		mi.position = at - box.position * k
		_load_view.add_child(mi)
		at.x += s.x + 0.02
		row_d = maxf(row_d, s.z + 0.02)
		layer_h = maxf(layer_h, s.y * 0.9)

func _note(text: String) -> void:
	last_note = text
	var places := get_node_or_null("/root/Places")
	if places != null and DisplayServer.get_name() != "headless":
		places.show_note(text, 2.5)
