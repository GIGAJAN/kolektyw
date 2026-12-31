# The scrap cart (#850): a handcart by your vehicle. E on the handle takes it, E or Esc lets go. While you hold it, this
# script moves both of you (player.gd calls push_tick): the cart goes where its nose points, you walk behind the handle.
# Nothing is pushed by physics forces, so nothing can jitter or be thrown through a wall: each tick a new pose is tried and
# taken only if the cart's box is free, the floor under it has no step, and you can walk to the handle.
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

const GROUP := "scrap_cart"
const HANDLE_Z := 1.1       # where your feet are, behind the axle
const BOX_SIZE := Vector3(0.84, 0.67, 1.2)
const BOX_AT := Vector3(0.0, 0.465, -0.1)  # bottom at 0.13: kerbs are judged by the floor rays, not by the box
const SAMPLE_X := [-0.38, 0.0, 0.38]
const SAMPLE_Z := [-0.66, -0.44, -0.22, 0.0, 0.23, 0.45]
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
var hitched := false        # on that hook, the room's word (#1186): while true every computer has `hitch` (_match_hitch)
var _waiting: CharacterBody3D = null   # guest: my player, let through me until the host answers (_hold_off)
var _asks := 0              # guest: hitch wishes the host has not answered; what I did myself is newer than what he sends
var finished := false       # the raid is over: nothing is written to the save any more
var _linked: Node = null     # the room I have told about myself (null = offline): see _check_room
var _was_host := false
var _borrowed := false       # guest: what I show is the room's cart, never into my save (until mine is back)
var _quiet_pose := 0.0      # seconds a pose has been waiting to go out
var _unsent := false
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
		_join_room(loot)
	# The room may open or close while I stand here (at home, from the menu): looked at every frame, paused or not.
	get_tree().process_frame.connect(_check_room)

func _exit_tree() -> void:
	get_tree().process_frame.disconnect(_check_room)
	# Leaving the allotments with the handle: the room must not think I still push.
	var loot := _link()
	if loot == null or place_id != NetLoot.HOME or pusher == null or finished:
		return
	if loot.is_host():
		holder = 0
		_keep_home(loot)
		loot.cart_broadcast(entry())
	else:
		loot.cart_send("release", _pose())

func _check_room() -> void:
	var loot := _link()
	if loot == _linked or not is_in_group(GROUP):
		return
	_linked = loot
	if loot != null:
		_join_room(loot)
	elif place_id == NetLoot.HOME:
		_leave_room()

# I am in a room from now on. The host's cart is the room's; a guest lets go of his own and asks for that one.
func _join_room(loot: Node) -> void:
	_linked = loot
	_was_host = loot.is_host()
	_asks = 0
	if not loot.is_host():
		_borrowed = true
		_unhook()
		release()
		_wanted = false
		loot.cart = self
		loot.cart_send("hello", {})
		return
	loot.cart = self
	if place_id == NetLoot.HOME and loot is NetLoot:
		if holder == 0:
			holder = int(loot.home["holder"])   # a friend may have it in his hands already
		hitched = hitched or bool(loot.home["hitched"])   # ... or on the bike
		_keep_home(loot)

# The room closed. A guest's cart is his own again, as his own save has it; the host's stays.
func _leave_room() -> void:
	_wanted = false
	_asks = 0
	if _was_host:
		if holder != 1:
			holder = 0
		return
	_unhook()
	release()   # still borrowed: the room's cart let go of here is not written down
	_let_in()
	holder = 0
	last_pusher = 0
	_unsent = false
	var mine: Dictionary = (_gs().state["cart"] as Dictionary).get(place_id, {})
	if _valid(mine):
		_apply(mine)
	elif not _spot.is_empty():
		var p: Array = _spot["pos"]
		position = Vector3(p[0], p[1], p[2])
		rotation.y = deg_to_rad(float(_spot["yawDeg"]))
		load_ids = []
		_show_load()
	_close_up()
	_borrowed = false

func _keep_home(loot: Node) -> void:
	if place_id == NetLoot.HOME and loot is NetLoot:
		loot.home["holder"] = holder
		loot.home["hitched"] = hitched

func _gs() -> Node:
	return gs_node if gs_node != null else get_node("/root/GameState")

func _link() -> Node:
	return NetLoot.for_cart(self, place_id)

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

# A friend sits on the bike I hang on (#1186): the handle is his business until he is off.
func _friend_tows() -> bool:
	return hitch != null and int(hitch.get("remote").get("rider")) != 0

func _on_handle() -> void:
	if Engine.get_physics_frames() == _let_go_frame or pusher != null or finished or _friend_tows():
		return
	var was_hooked := hitch != null
	if was_hooked and not hitch.call("unhitch", get_tree().get_first_node_in_group("player")):
		return  # "Odczep wózek": no room to take it off the hook (the bike says so)
	var loot := _link()
	if loot != null and hitched:
		return  # on a hook I do not have here: nobody takes it by hand
	if loot != null:
		if holder != 0 and holder != _my_id():
			_busy()  # a friend has it
			return
		if not loot.is_host():
			if was_hooked:
				_hold_off(get_tree().get_first_node_in_group("player") as CharacterBody3D)
			_wanted = true
			loot.cart_send("grab", {})
			return
	grab(get_tree().get_first_node_in_group("player") as Node3D)

# Guest, just off the hook and waiting for the host's yes: I stand where the cart was a moment ago. Until physics has
# heard that it rolled back it must not shove me into the bike, or there is no room to take the handle.
func _hold_off(body: CharacterBody3D) -> void:
	_let_in()
	if body == null:
		return
	_waiting = body
	add_collision_exception_with(body)
	body.add_collision_exception_with(self)

func _let_in() -> void:
	if _waiting != null and is_instance_valid(_waiting) and pusher != _waiting:
		_free_player(_waiting)
	_waiting = null

func handle_spot() -> Vector3:
	return global_position + global_basis.z * HANDLE_Z

func grab(player: Node3D) -> bool:
	if player == null or pusher != null or hitched or player.get("hands_free") == false or player.get("ladder_active") == true:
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
	var drive := Input.get_axis("move_back", "move_forward")
	var rate := deg_to_rad(float(cfg["turnRateDeg"]))
	var lead_max := deg_to_rad(float(cfg["maxTurnLeadDeg"]))
	var lead := clampf(wrapf(_want_yaw + Input.get_axis("move_right", "move_left") * rate * delta - rotation.y, -PI, PI), -lead_max, lead_max)
	_want_yaw = rotation.y + lead
	var yaw_step := clampf(lead, -rate * delta, rate * delta)
	_speed = move_toward(_speed, drive * top_speed() * speed_factor, float(cfg["accel"]) * delta)
	var before := global_position
	var motion := Vector3.ZERO
	var moved := false
	var stopped := false  # could not roll on: a wall, a step, a door frame
	var speed_was := absf(_speed)
	for attempt: Array in [[_speed, yaw_step], [_speed, 0.0], [0.0, yaw_step]]:
		var found: Variant = _try(body, float(attempt[0]) * delta, float(attempt[1]))
		if found != null:
			motion = found
			moved = true
			stopped = float(attempt[0]) == 0.0
			break
	if not moved:
		stopped = true
		_speed = 0.0
		_want_yaw = rotation.y
	body.rotation.y = rotation.y
	body.velocity = Vector3(motion.x / delta, 0.0 if body.is_on_floor() else body.velocity.y - gravity * delta, motion.z / delta)
	body.move_and_slide()
	var went := Vector2(global_position.x - before.x, global_position.z - before.z).length()
	_rattle(delta, went, stopped and speed_was >= float(_noise["hitSpeed"]))
	if went > 0.001:
		rolled.emit(went, load_kg())
	_send_pose(delta)

# Moves the cart if it can go there and returns the walk the player has to make; null = blocked (nothing changes).
func _try(body: CharacterBody3D, dist: float, dyaw: float) -> Variant:
	var yaw := rotation.y + dyaw
	var back := Basis(Vector3.UP, yaw).z
	var to := global_position - back * dist
	var ground: Variant = _ground(body, to, yaw)
	if ground == null:
		return null
	to.y = ground
	var walk := to + back * HANDLE_Z - body.global_position
	walk.y = 0.0
	var from := body.global_transform
	from.origin.y += float(cfg["maxStepM"]) + 0.03
	if walk.length() > 0.0005 and body.test_move(from, walk):
		return null
	# Already stuck in something (a door shut on it): backing out is allowed.
	if not _clear(body, to, yaw) and (dist >= 0.0 or _clear(body, global_position, rotation.y)):
		return null
	global_position = to
	rotation.y = yaw
	return walk

func _clear(body: CharacterBody3D, at: Vector3, yaw: float) -> bool:
	var box := BoxShape3D.new()
	box.size = BOX_SIZE
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.transform = Transform3D(Basis(Vector3.UP, yaw), at) * Transform3D(Basis.IDENTITY, BOX_AT)
	q.collision_mask = MASK
	q.exclude = [get_rid(), body.get_rid()]
	return get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()

# The floor height under the axle at this pose; null when there is a step, a kerb, too steep a slope or no floor.
# Down it takes a higher ledge than up (maxDropM): what the bike took it up, the hands can always take down (#1185).
func _ground(body: CharacterBody3D, at: Vector3, yaw: float) -> Variant:
	var space := get_world_3d().direct_space_state
	var basis_at := Basis(Vector3.UP, yaw)
	var slope := tan(deg_to_rad(float(cfg["maxSlopeDeg"])))
	var step := float(cfg["maxStepM"])
	var drop := maxf(step, float(cfg.get("maxDropM", step)))   # max: on the hook the step is already the bike's
	var h: Array = []
	for z: float in SAMPLE_Z:
		var row: Array = []
		for x: float in SAMPLE_X:
			var p := at + basis_at * Vector3(x, 0.0, z)
			var q := PhysicsRayQueryParameters3D.create(p + Vector3.UP * 0.8, p + Vector3.DOWN * 0.6, 1, [get_rid(), body.get_rid()])
			var hit := space.intersect_ray(q)
			if hit.is_empty():
				return null
			row.append((hit["position"] as Vector3).y)
		h.append(row)
	for i in SAMPLE_Z.size():
		for j in SAMPLE_X.size():
			if i > 0 and absf(h[i][j] - h[i - 1][j]) > drop + slope * (SAMPLE_Z[i] - SAMPLE_Z[i - 1]):
				return null
			if j > 0 and absf(h[i][j] - h[i][j - 1]) > drop + slope * (SAMPLE_X[j] - SAMPLE_X[j - 1]):
				return null
	var axle: float = h[3][1]
	var rise := axle - global_position.y
	if rise > step + slope * 0.1 or -rise > drop + slope * 0.1:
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
	e["hitched"] = hitched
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
# A guest writes nothing while the cart is the room's. That lasts past the line going: the frame after, _link() is null
# already, but the cart still stands where the host had it, with the host's load (_leave_room has not run yet).
func _persist() -> void:
	if finished or _borrowed:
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
		_keep_home(loot)
		loot.cart_broadcast(entry())
		_clank_news = false

func _send_pose(delta: float) -> void:
	_persist()
	var loot := _link()
	_pose_left -= delta
	_quiet_pose = 0.0
	_unsent = loot != null
	if loot == null or _pose_left > 0.0:
		return
	_ship_pose(loot)

func _ship_pose(loot: Node) -> void:
	_pose_left = 1.0 / float(cfg["netPosesPerSecond"])
	_unsent = false
	if loot.is_host():
		loot.cart_broadcast(entry())
	else:
		loot.cart_send("pose", _pose())
	_clank_news = false

# The last move since the last message goes out now (the cart has stopped, or I am getting off the bike).
func flush_pose() -> void:
	var loot := _link()
	if _unsent and loot != null:
		_ship_pose(loot)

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
	if went > 2.0:
		_close_up()
		return
	if bool(e.get("clank", false)):
		_clank_news = true  # the host passes it on
		sound.clank(load_share())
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
	if _look.top_level:
		return  # bike_tow_remote.gd is placing the picture: it has my _lag from there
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
			if hitched:
				loot.cart_to(from, "busy", {})
			elif holder == 0:
				holder = from
				_mark(from)
			elif holder != from:
				loot.cart_to(from, "busy", {})
		"release", "pose":
			# A hitched cart has no holder: whoever rides the bike moves it.
			if holder != from and not (op == "pose" and hitched and loot.bike_rider() == from):
				return
			if not NetLoot.near_pose(data, global_position, place_id):
				_refuse(from, loot)
				return
			var pos: Array = data["pos"]
			_follow(data, Vector3(pos[0], pos[1], pos[2]), float(data["yaw"]))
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
		"hitch", "unhitch":
			var on := op == "hitch"
			if loot.may_hitch(from, on, global_position, rotation.y, data, holder, hitched):
				var pos: Array = data["pos"]
				if not on:
					hitched = false
					_match_hitch()
				_follow(data, Vector3(pos[0], pos[1], pos[2]), float(data["yaw"]))
				if on:
					holder = 0
					hitched = true
					_match_hitch()
				_mark(from)
			loot.cart_to(from, "answer", entry())
		"hello":
			pass
		_:
			return
	_changed()

# Host: a pose he cannot have moved it to. His hands and his hook are emptied and he is given my cart, or he would go on
# pushing one that is somewhere else, every pose after this one refused too.
func _refuse(from: int, loot: Node) -> void:
	if holder == from:
		holder = 0
	if hitched and loot.bike_rider() == from:
		_unhook()
	_mark(from)
	var no := entry()
	no["refused"] = true
	loot.cart_to(from, "sync", no)
	_changed()

# My bike.gd has hooked the cart on or taken it off (#1186). The host's own is already the truth; a guest asks him.
func tell_hitch(on: bool) -> void:
	var loot := _link()
	if loot == null:
		return
	if loot.is_host():
		_changed()
		return
	_asks += 1
	loot.cart_send("hitch" if on else "unhitch", _pose())

# Somebody else's hitch: the link and the tow appear on my bike, or go, as the room says.
func _match_hitch() -> void:
	if hitched == (hitch != null):
		return
	if hitch != null:
		hitch.get("tow").call("drop")
		return
	for bike: Node in get_tree().get_nodes_in_group("ride_bike"):
		if (bike as Node3D).get_world_3d() == get_world_3d() and bike.get("tow") == null:
			load("res://scripts/bike_tow.gd").call("adopt", bike, self)
			return

# Off any hook, whatever the room said before.
func _unhook() -> void:
	hitched = false
	_match_hitch()

func _i_tow() -> bool:
	return hitch != null and hitch.get("rider") != null

# The host's line to a rider is gone (net_loot.gd): the cart comes off the hook and, as when it is taken off by hand,
# stands a little behind the bike, or nobody could get to its handle. Called after the bike has been stood (deferred).
func rider_lost() -> void:
	if not hitched:
		return
	var bike := hitch as Node3D
	var back := float(load("res://scripts/bike_tow.gd").call("data")["unhitchBackM"])
	var to := global_position - global_basis.z * back
	var yaw := rotation.y
	if bike != null:   # behind the bike as it stands here, which may be a step from where the cart was last heard of
		var ahead: Vector3 = bike.call("ahead")
		var hook: Vector3 = bike.call("middle") - ahead * float(load("res://scripts/bike_tow.gd").call("data")["hitchBackM"])
		var behind := hook - ahead * (back + HANDLE_Z)
		if Vector2(behind.x - global_position.x, behind.z - global_position.z).length() < 2.0:
			to = Vector3(behind.x, global_position.y, behind.z)
			yaw = atan2(ahead.x, ahead.z)
	_unhook()
	if _clear(self, to, yaw):
		position = to
		rotation.y = yaw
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
		_let_in()
		_busy()
		return
	if op == "answer":
		_asks = maxi(0, _asks - 1)
	elif op != "sync":
		return
	if not _valid(data):
		return
	if bool(data.get("refused", false)):   # the host will not have my pose: hands off, off the hook, his cart is the one
		_unhook()
		release()
		_asks = 0
	var who := int(data.get("holder", 0))
	var hooked := bool(data.get("hitched", false))
	# I drive (by hand or behind the bike), or a wish of mine is still on its way: only the load is news.
	if (pusher != null and who == _my_id()) or (_i_tow() and hooked) or _asks > 0:
		load_ids = (data["load"] as Array).duplicate()
		_show_load()
		return
	if not hooked:
		_unhook()
	var p: Array = data["pos"]
	load_ids = (data["load"] as Array).duplicate()
	_show_load()
	_follow(data, Vector3(p[0], p[1], p[2]), float(data.get("yaw", 0.0)))
	holder = who
	hitched = hooked
	_match_hitch()
	if who == _my_id() and _wanted:
		_wanted = false
		if not grab(get_tree().get_first_node_in_group("player") as Node3D):
			_link().cart_send("release", _pose())
		_let_in()

func _physics_process(delta: float) -> void:
	if _linked != null:
		_match_hitch()   # the bike may have been built after the room's word arrived
	(get_node("Handle") as InteractableScript).enabled = not _friend_tows()   # E there would only say "somebody pushes"
	last_ago += delta
	if holder != 0:
		_mark(holder)
	var loot := _link()
	if loot != null and loot.is_host() and holder > 1 and not loot.has_player(holder):
		holder = 0  # he left the room with it
		_changed()
	if _unsent:
		_quiet_pose += delta
		if _quiet_pose > 1.0 / float(cfg["netPosesPerSecond"]):
			flush_pose()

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
