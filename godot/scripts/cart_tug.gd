# The tug (#1234): the way out of a wedged hand-held cart. Low things leave rare poses in which no key moves the cart
# (astride two pallets, askew on a narrow one). Instead of one more rule in cart_descent.gd for each of them, the one who
# holds it may jerk it to the nearest place from which it drives again. Offered only when he holds a movement key, the
# cart does not stir and a dry try says the hands cannot get it freeM away; it is loud, never lifts the cart, never takes
# it down a drop and never through anything. The dry try and the search take up to a few tenths of a second in depot 6,
# so in the game they are done sliceMs at a time over several ticks, the cart put back between slices.
# Numbers and the lines on screen: data/cart.json TUG. Test: test/cart_tug_test.gd.
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const MenuKeys := preload("res://scripts/menu_keys.gd")
const Descent := preload("res://scripts/cart_descent.gd")

const TRY_TICKS := 150     # physics ticks one dry try by hand gets (1 m takes about 0.8 s, loaded)
const STILL := 0.00001     # metres or radians: less than this the cart has not moved
const TOL := 0.005         # metres of slack on the heights
const FLOOR_CLEAR := 0.06  # metres the holder's standing room is asked above the floor, so the floor is not "in it"
const CHEST := 0.9         # metres above the floor: where "nothing between" is asked for the one who holds it
const ROOM_SHORT := 0.05    # metres short of freeM the room is asked: a tick rolls less than this
const RUN_STEP := 0.22      # metres between two looks along a straight run: the spacing of the floor points
const HINT_EVERY := 2.0    # s: the line is said again before it has faded
const KEY := "jump"        # Space: the one thing it does otherwise is off while both hands are on the cart

var cart: CharacterBody3D
var cfg: Dictionary
var offered := false       # the cart is wedged and the line says so
var busy := false          # a dry try or a search is going on, over several ticks
var probes := 0            # dry tries asked while watching, tries for a place not counted (tests, tools)
var offers := 0            # times the tug was offered (tests)
var tugs := 0              # times it was done (tests)
var search_ms := 0.0       # the last search for a place, from the key to the jerk (tests)
var _run := 0              # goes up whenever what was being asked is stale
var _slice_from := 0       # when this tick's share of the work began (us)
var _anchor := Vector3.ZERO  # where the cart was when it last got anywhere
var _anchor_yaw := 0.0
var _stood := 0.0          # seconds a movement key has been held since, with the cart not getting anywhere
var _quiet := 0.0          # seconds before the hands are asked about again
var _cooldown := 0.0
var _say_in := 0.0
var _said := ""            # the line on screen that is ours
var _was_key := true

func _init(the_cart: CharacterBody3D) -> void:
	cart = the_cart
	cfg = GameData.load_data("cart")["TUG"]

# The handle has just been taken.
func start() -> void:
	_cooldown = 0.0
	_was_key = true
	rest()

# The cart has got somewhere, or is let go: nothing is wedged, the line goes.
func rest() -> void:
	_run += 1
	_anchor = cart.global_position
	_anchor_yaw = cart.rotation.y
	_stood = 0.0
	_quiet = 0.0
	offered = false
	var places := cart.get_node_or_null("/root/Places")
	if _said != "" and places != null and places.last_note == _said:
		places.show_note(_said, 0.0)
	_said = ""

# One tick, before the push: the key on a wedged cart starts the search for a place, and the jerk follows it.
func pull(body: CharacterBody3D, delta: float) -> void:
	_cooldown = maxf(0.0, _cooldown - delta)
	var key := Input.is_action_pressed(KEY)
	var pressed := key and not _was_key
	_was_key = key
	if pressed and offered and not busy and _cooldown <= 0.0:
		_jerk(body)

func _jerk(body: CharacterBody3D) -> void:
	var me: RefCounted = self   # held while the search waits for its next tick
	busy = true
	_cooldown = float(cfg["cooldownS"])
	var run := _run
	var t0 := Time.get_ticks_usec()
	_slice_from = t0
	var found: Array = await find(body, true)
	busy = false
	if run != _run:   # it moved by itself after all, or was let go
		return
	search_ms = (Time.get_ticks_usec() - t0) / 1000.0
	if found.is_empty():
		_say(String(cfg["text"]["noPlace"]), HINT_EVERY * 2.0)
	else:
		_put(body, found[0], found[1], found[2])
	me = null

# One tick, after the push: has the cart got anywhere? `drive`, `turn`: the movement keys, -1..1.
func watch(body: CharacterBody3D, delta: float, drive: float, turn: float) -> void:
	var went := Vector2(cart.global_position.x - _anchor.x, cart.global_position.z - _anchor.z).length()
	if went >= float(cfg["stillM"]) or absf(angle_difference(_anchor_yaw, cart.rotation.y)) >= deg_to_rad(float(cfg["stillDeg"])):
		rest()
		return
	_quiet = maxf(0.0, _quiet - delta)
	if offered:
		_say_in -= delta
		if _say_in <= 0.0 and not busy:
			_say(_stuck_text(), HINT_EVERY)
		return
	if drive == 0.0 and turn == 0.0:
		return
	_stood += delta
	if _stood < float(cfg["afterS"]) or _quiet > 0.0 or busy:
		return
	_ask(body, -1.0 if drive > 0.0 else 1.0)

# The dry try for the one who is not getting anywhere; `first`: the way tried first, the other than he is pushing.
func _ask(body: CharacterBody3D, first: float) -> void:
	var me: RefCounted = self
	busy = true
	probes += 1
	var run := _run
	_slice_from = Time.get_ticks_usec()
	var can: bool = await can_leave(body, cart.global_position, cart.rotation.y, first, true)
	busy = false
	if run != _run:
		return
	if can:
		_quiet = float(cfg["retryS"])   # only a wall ahead, say: another key still moves it
		return
	offered = true
	offers += 1
	_say(_stuck_text(), HINT_EVERY)
	me = null

func _stuck_text() -> String:
	return String(cfg["text"]["stuck"]) % MenuKeys.key_name(KEY)

func _say(text: String, again_in: float) -> void:
	_said = text
	_say_in = again_in
	cart.call("_note", text)

# Left at `at`, `yaw`, could the hands take the cart freeM from there: pushed, pulled, or turned on the spot by up to
# freeTurnDeg and then either? Tried out with the cart's own tick (scrap_cart.gd _advance) and put back as it was.
# `sliced`: over several ticks (false also when the question has gone stale meanwhile).
func can_leave(body: CharacterBody3D, at: Vector3, yaw: float, first := 1.0, sliced := false) -> bool:
	var run := _run
	var most := deg_to_rad(float(cfg["freeTurnDeg"]))
	var stride := deg_to_rad(float(cfg["yawStepDeg"]))
	for side: float in [0.0, 1.0, -1.0]:
		var want := 0.0
		while true:
			want = minf(most, want + stride)
			var turned := _turned(body, at, yaw, side, want)
			for drive: float in [first, -first]:
				if _drives(body, turned[0], turned[1], drive):
					return true
				if sliced and not await _breathe(run):
					return false
			# Driven straight, or turned as far as it goes: no further headings on this side.
			if side == 0.0 or turned[2] or want >= most - STILL:
				break
	return false

# When this tick's share is used up, waits for the next. False when the answer is no longer wanted.
func _breathe(run: int) -> bool:
	if Time.get_ticks_usec() - _slice_from < float(cfg["sliceMs"]) * 1000.0:
		return true
	var me: RefCounted = self
	await (Engine.get_main_loop() as SceneTree).physics_frame
	_slice_from = Time.get_ticks_usec()
	me = null
	return run == _run and is_instance_valid(cart) and cart.is_inside_tree()

# The cart turned on the spot from `yaw` by `want` towards `side` (0 = not at all): [axle, heading, it would go no further].
func _turned(body: CharacterBody3D, at: Vector3, yaw: float, side: float, want: float) -> Array:
	if side == 0.0:
		return [at, yaw, false]
	var kept := _keep()
	_set_down(at, yaw)
	var delta := 1.0 / Engine.physics_ticks_per_second
	var turned := 0.0
	var held := false
	while not held and turned < want - STILL:
		var last := cart.rotation.y
		cart.call("_advance", body, delta, 0.0, side, 1.0, true)
		var by := absf(angle_difference(last, cart.rotation.y))
		held = by <= STILL
		turned += by
	var out := [cart.global_position, cart.rotation.y, held]
	_restore(kept)
	return out

# W (+1) or S (-1) held from a standstill at `at`, `yaw`: does the cart get freeM from there?
func _drives(body: CharacterBody3D, at: Vector3, yaw: float, drive: float) -> bool:
	var kept := _keep()
	_set_down(at, yaw)
	var delta := 1.0 / Engine.physics_ticks_per_second
	var got := false
	for i in TRY_TICKS:
		var before := cart.global_position
		cart.call("_advance", body, delta, drive, 0.0, 1.0, true)
		if Vector2(cart.global_position.x - at.x, cart.global_position.z - at.z).length() >= float(cfg["freeM"]):
			got = true
			break
		if cart.global_position == before:
			break   # held: a faster tick would not fit where this one did not
	_restore(kept)
	return got

# What a dry try changes, and the way down the real cart is on (cart_descent.gd), which it must not replace.
func _keep() -> Array:
	var kept := [cart.transform, cart.get("slow"), cart.get("_speed"), cart.get("_want_yaw"), Descent._known]
	cart.set("slow", false)   # at full pace: gently it only takes longer, the places are the same
	return kept

func _restore(kept: Array) -> void:
	cart.transform = kept[0]
	cart.set("slow", kept[1])
	cart.set("_speed", kept[2])
	cart.set("_want_yaw", kept[3])
	Descent._known = kept[4]

func _set_down(at: Vector3, yaw: float) -> void:
	cart.global_position = at
	cart.rotation.y = yaw
	cart.set("_speed", 0.0)
	cart.set("_want_yaw", yaw)

# The nearest place to jerk the cart to: [axle, yaw, where the holder stands], or empty. Searched in rings outwards,
# the holder's side first, at each point the heading as it is, then turned more and more; places with plain floor straight
# on win over nearer ones that would need a turn or go along an edge. A place must be:
# an ordinary floor with the box free; no higher than a step above the axle now and no lower than a step under the
# lowest floor now under the cart (never onto anything, never down a drop); with nothing solid between; with room for
# the holder at the handle, whom nothing parts from it; and one the hands can drive on from.
func find(body: CharacterBody3D, sliced := false) -> Array:
	var run := _run
	var at := cart.global_position
	var yaw := cart.rotation.y
	var step := float((cart.get("cfg") as Dictionary)["maxStepM"])
	var low := at.y
	var under: Variant = cart.call("_heights", body, at, yaw)
	if under != null:
		for row: Array in under:
			for v: float in row:
				low = minf(low, v)
	low = maxf(low, at.y - float((cart.get("cfg") as Dictionary)["maxDropM"])) - step - TOL
	var high := at.y + step + TOL
	var box_at: Vector3 = cart.get("BOX_AT")
	var reach_z: float = cart.get("HANDLE_Z")
	var centre := at + Basis(Vector3.UP, yaw) * box_at
	var turns: Array[float] = [0.0]
	for i in range(1, int(float(cfg["yawMaxDeg"]) / float(cfg["yawStepDeg"]) + 0.001) + 1):
		turns.append(deg_to_rad(i * float(cfg["yawStepDeg"])))
		turns.append(-deg_to_rad(i * float(cfg["yawStepDeg"])))
	var ring_m := float(cfg["ringM"])
	var around := int(cfg["directions"])
	var others: Array = []   # places that would need a turn, or lead along or over an edge: tried last
	for ring in int(float(cfg["reachM"]) / ring_m + 0.001) + 1:
		for k in (1 if ring == 0 else around):
			if sliced and not await _breathe(run):
				return []
			var a := yaw + TAU / around * ((k + 1) >> 1) * (1.0 if k % 2 == 1 else -1.0)
			var p := at + Vector3(sin(a), 0.0, cos(a)) * (ring * ring_m)
			var y: Variant = _floor(body, Vector3(p.x, at.y, p.z))
			if y == null or y > high or y < low:
				continue
			var to := Vector3(p.x, y, p.z)
			for dyaw: float in turns:
				if ring == 0 and dyaw == 0.0:
					continue   # where it is now
				var heading := yaw + dyaw
				var back := Basis(Vector3.UP, heading).z
				if not _open(body, centre, to + Basis(Vector3.UP, heading) * box_at, int(cart.get("MASK"))):
					continue
				if not cart.call("_clear", body, to, heading) or not _floor_ok(body, to, heading, low, high):
					continue
				var spot := to + back * reach_z
				var stand: float = cart.call("_stand_y", body, spot)
				if stand > high or stand < low:
					continue
				spot.y = stand
				var chest := Vector3.UP * CHEST
				if not cart.call("_stand_free", body, spot + Vector3.UP * FLOOR_CLEAR) \
						or not _open(body, body.global_position + chest, spot + chest, body.collision_mask) \
						or not _open(body, to + Basis(Vector3.UP, heading) * box_at, spot + chest, body.collision_mask):
					continue
				if not _room_beyond(body, to, heading):
					continue
				# Plain floor straight ahead or behind: the try there takes a few milliseconds, and W or S just works.
				if not _plain_run(body, to, heading):
					others.append([to, heading, spot])
				elif await can_leave(body, to, heading, 1.0, sliced):
					return [to, heading, spot]
				elif run != _run:
					return []
	for i in mini(others.size(), int(cfg["maxTries"])):   # shut in they all fail the same way: no need to try every one
		if await can_leave(body, others[i][0], others[i][1], 1.0, sliced):
			return others[i]
		if run != _run:
			return []
	return []

# freeM straight on, nose or handle first, looked at every RUN_STEP: the cart's ordinary floor, its box free, nothing
# thin in the leading row's way.
func _plain_run(body: CharacterBody3D, at: Vector3, yaw: float) -> bool:
	var ahead := -Basis(Vector3.UP, yaw).z
	var far := float(cfg["freeM"])
	for way: float in [1.0, -1.0]:
		var y := at.y
		var free := true
		var last := at
		for i in range(1, ceili(far / RUN_STEP) + 1):
			var p := at + ahead * way * minf(far, i * RUN_STEP)
			p.y = y
			var h: Variant = cart.call("_heights", body, p, yaw)
			var flat: Variant = null if h == null else cart.call("_flat", h, y)
			if flat == null or not cart.call("_clear", body, Vector3(p.x, flat, p.z), yaw) \
					or not cart.call("_lead_free", body, last, p, yaw, way * RUN_STEP):
				free = false
				break
			y = flat
			last = Vector3(p.x, flat, p.z)
		if free:
			return true
	return false

# Asked before the dry try, which costs some milliseconds: freeM on, nose first or handle first, on a heading the try
# would drive, is there room for the box and for the one at the handle at all? Where there is none (shut in) no try can
# succeed. The holder is asked a ledge higher than the floor, as the try itself asks him.
func _room_beyond(body: CharacterBody3D, at: Vector3, yaw: float) -> bool:
	var far := float(cfg["freeM"]) - ROOM_SHORT
	var stride := deg_to_rad(float(cfg["yawStepDeg"]))
	var most := int(float(cfg["freeTurnDeg"]) / float(cfg["yawStepDeg"]) + 0.001)
	var lift := float((cart.get("cfg") as Dictionary)["maxDropM"]) + float((cart.get("cfg") as Dictionary)["maxStepM"]) + FLOOR_CLEAR
	for i in 2 * most + 1:
		var heading := yaw + stride * ((i + 1) >> 1) * (1.0 if i % 2 == 1 else -1.0)
		var ahead := -Basis(Vector3.UP, heading).z * far
		for p: Vector3 in [at + ahead, at - ahead]:
			var y: Variant = _floor(body, p)
			if y == null or not cart.call("_clear", body, Vector3(p.x, y, p.z), heading, Descent.BOX_LIFT):
				continue
			var spot: Vector3 = Vector3(p.x, y, p.z) + Basis(Vector3.UP, heading).z * float(cart.get("HANDLE_Z"))
			if cart.call("_stand_free", body, spot + Vector3.UP * lift):
				return true
	return false

# The cart's floor there by its own ordinary rule, every point of it within `low`..`high`.
func _floor_ok(body: CharacterBody3D, at: Vector3, yaw: float, low: float, high: float) -> bool:
	var h: Variant = cart.call("_heights", body, at, yaw)
	if h == null or cart.call("_flat", h, at.y) == null:
		return false
	for row: Array in h:
		for v: float in row:
			if v > high or v < low:
				return false
	return true

# The floor right under the axle at `at`, or null.
func _floor(body: CharacterBody3D, at: Vector3) -> Variant:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.8, at + Vector3.DOWN * 0.6, 1, [cart.get_rid(), body.get_rid()])
	var hit := cart.get_world_3d().direct_space_state.intersect_ray(q)
	return null if hit.is_empty() else (hit["position"] as Vector3).y

# Nothing solid on the straight line from `a` to `b`: no wall, fence or door is jumped.
func _open(body: CharacterBody3D, a: Vector3, b: Vector3, mask: int) -> bool:
	var q := PhysicsRayQueryParameters3D.create(a, b, mask, [cart.get_rid(), body.get_rid()])
	return cart.get_world_3d().direct_space_state.intersect_ray(q).is_empty()

# Cart and holder are set down there, with one hard knock (the guards hear it like any other). Saved and told to
# friends the way a push is.
func _put(body: CharacterBody3D, to: Vector3, yaw: float, spot: Vector3) -> void:
	_set_down(to, yaw)
	cart.set("ground", "")     # moved by hand: standing on a rail is not crossing it
	cart.set("_clear_m", 0.0)
	body.global_position = spot
	body.rotation.y = yaw
	body.velocity = Vector3.ZERO
	cart.reset_physics_interpolation()
	body.reset_physics_interpolation()
	cart.call("_clank")
	cart.set("_pose_left", 0.0)
	cart.call("_send_pose", 0.0)
	tugs += 1
	rest()
