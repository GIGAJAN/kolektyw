# The tug (#1234): the way out of a wedged hand-held cart. Low things leave rare poses in which no key moves the cart
# (astride two pallets, askew on a narrow one). Instead of one more rule in cart_descent.gd for each of them, the one who
# holds it may jerk it to the nearest place from which it drives again. Offered only when he holds a movement key, the
# cart does not stir and a dry try says the hands cannot get it freeM away; it is loud, never lifts the cart, never takes
# it down a drop, never over anything higher than what is already under it, nor into a friend. The dry try and the search take up to a few tenths of a second in depot 6,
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
const CHEST := 0.9         # metres above the floor: where nothing may part the one who holds it from the cart
const FLOOR_EVERY := 0.05  # metres between two floor rays along the way there
const BODY_EVERY := 0.10   # metres between two places the box and the holder are tried along it
const SWEEP_CLEAR := 0.02  # metres they are tried above the highest floor already under the cart
const CORNER := 0.82       # metres from the axle to the box's farthest corner: a turn sweeps that far
const ROOM_SHORT := 0.05    # metres short of freeM the room is asked: a tick rolls less than this
const RUN_STEP := 0.22      # metres between two looks along a straight run: the spacing of the floor points
const HINT_EVERY := 2.0    # s: the line is said again before it has faded
const KEY := "jump"        # Space: the one thing it does otherwise is off while both hands are on the cart

var cart: CharacterBody3D
var cfg: Dictionary
var offered := false       # the cart is wedged and the line says so
var busy := false          # a dry try or a search is going on, over several ticks
var jerking := false       # Space was pressed and the place is being looked for: the cart is held still (pull)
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

# One tick, before the push: the key on a wedged cart starts the search for a place, and the jerk follows it. Until then
# the cart is held still: pushed in vain it has built up speed, and on a slow computer, where the search takes many
# ticks, it would lurch a few centimetres with it and the search would be dropped without a word (#1311).
func pull(body: CharacterBody3D, delta: float) -> void:
	_cooldown = maxf(0.0, _cooldown - delta)
	var key := Input.is_action_pressed(KEY)
	# A short tap can begin and end between two ticks when the picture is slow: then only the second part sees it.
	var pressed := (key and not _was_key) or Input.is_action_just_pressed(KEY)
	_was_key = key
	if pressed and offered and not busy and _cooldown <= 0.0:
		_jerk(body)
	if jerking:
		cart.set("_want_yaw", cart.rotation.y)
	# The same lurch came a moment after W was let go and took the offer away just before the key (at any speed).
	if jerking or (offered and Input.get_axis("move_back", "move_forward") == 0.0):
		cart.set("_speed", 0.0)

func _jerk(body: CharacterBody3D) -> void:
	var me: RefCounted = self   # held while the search waits for its next tick
	busy = true
	jerking = true
	_cooldown = float(cfg["cooldownS"])
	var run := _run
	var t0 := Time.get_ticks_usec()
	_slice_from = t0
	var found: Array = await find(body, true)
	busy = false
	jerking = false
	if run != _run:   # it moved by itself after all, or was let go
		return
	search_ms = (Time.get_ticks_usec() - t0) / 1000.0
	# Asked again: a friend may have walked there while the search went on.
	if found.is_empty() or not _way_open(body, found[0], found[1], found[2], _top(body)):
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
	if not _slice_over():
		return true
	var me: RefCounted = self
	await (Engine.get_main_loop() as SceneTree).physics_frame
	_slice_from = Time.get_ticks_usec()
	me = null
	if not is_instance_valid(cart) or not cart.is_inside_tree():
		_run += 1   # the place was left meanwhile: nobody is to go on with a cart that is gone
	return run == _run

# By the clock, so a slow computer gets less done in a tick. Its own function so that the test can count instead.
func _slice_over() -> bool:
	return Time.get_ticks_usec() - _slice_from >= float(cfg["sliceMs"]) * 1000.0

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
# lowest floor now under the cart (never onto anything, never down a drop); with room for the holder at the handle,
# whom nothing parts from it; with the whole way there open for both (_way_open); and one the hands can drive on from.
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
	var top := _top(body)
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
				# Two thin rays first: cheap, and what they hit the sweep further down would hit too.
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
				# The dearest look but for the try itself, so asked last: only of places that pass everything else.
				if sliced and not await _breathe(run):
					return []
				if not _way_open(body, to, heading, spot, top):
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

# May the cart and the one who holds it be jerked from where they are to `to`, `heading`, him to `spot`? Swept along the
# straight line: thin rays at one height jumped kerbs, low walls and railings, and friends are not in the cart's MASK.
#  - the floor, on three lines across the cart and one under him: never higher than `top` (what is already under the
#    cart), and nothing that stands up again from lower ground unless it reaches under the cart (so a kerb as high as
#    the pallet it sits on is not crossed, and the pallet itself is);
#  - the box's footprint from just above `top` to its own top, and his capsule lifted to just above `top`: they touch
#    nothing (pipe rails, fences, friends).
func _way_open(body: CharacterBody3D, to: Vector3, heading: float, spot: Vector3, top: float) -> bool:
	var at := cart.global_position
	var yaw := cart.rotation.y
	var turn := angle_difference(yaw, heading)
	var me := body.global_position
	# He may stand higher than the cart does (it rolled down a ledge): what is under him is not in his way either.
	var his_top := maxf(top, me.y + float((cart.get("cfg") as Dictionary)["maxStepM"]))
	if not _no_rise(body, at, to, yaw, turn, cart.get("SAMPLE_X"), top) or not _no_rise(body, me, spot, yaw, turn, [0.0], his_top):
		return false
	var box_at: Vector3 = cart.get("BOX_AT")
	var size: Vector3 = cart.get("BOX_SIZE")
	var bottom := top + SWEEP_CLEAR
	var roof := at.y + box_at.y + size.y * 0.5
	var box := BoxShape3D.new()
	box.size = Vector3(size.x, maxf(0.01, roof - bottom), size.z)
	var mine := body.get_node("CollisionShape3D") as CollisionShape3D
	var q := PhysicsShapeQueryParameters3D.new()
	q.collision_mask = int(cart.get("MASK")) | (1 << (NetAvatar.FRIEND_LAYER - 1))
	q.exclude = [cart.get_rid(), body.get_rid()]
	var space := cart.get_world_3d().direct_space_state
	var far := maxf(Vector2(to.x - at.x, to.z - at.z).length(), absf(turn) * CORNER)
	var n := maxi(1, ceili(far / BODY_EVERY))
	q.shape = box
	for i in n + 1:
		var s := float(i) / n
		var p := at.lerp(to, s)
		q.transform = Transform3D(Basis(Vector3.UP, yaw + turn * s), Vector3(p.x, (bottom + roof) * 0.5, p.z)) \
				* Transform3D(Basis.IDENTITY, Vector3(box_at.x, 0.0, box_at.z))
		if not space.intersect_shape(q, 1).is_empty():
			return false
	n = maxi(1, ceili(Vector2(spot.x - me.x, spot.z - me.z).length() / BODY_EVERY))
	q.shape = mine.shape
	for i in n + 1:
		var p := me.lerp(spot, float(i) / n)
		q.transform = Transform3D(Basis.IDENTITY, Vector3(p.x, his_top + SWEEP_CLEAR, p.z) + mine.position)
		if not space.intersect_shape(q, 1).is_empty():
			return false
	return true

# The floor rays of _way_open along `a` to `b`, `across` the metres left and right of the line (turning from `yaw` by
# `turn`). A hole (no floor) closes the way too.
func _no_rise(body: CharacterBody3D, a: Vector3, b: Vector3, yaw: float, turn: float, across: Array, top: float) -> bool:
	var step := float((cart.get("cfg") as Dictionary)["maxStepM"])
	var here := cart.global_transform.affine_inverse()
	var box_at: Vector3 = cart.get("BOX_AT")
	var half: Vector3 = (cart.get("BOX_SIZE") as Vector3) * 0.5
	var n := maxi(1, ceili(Vector2(b.x - a.x, b.z - a.z).length() / FLOOR_EVERY))
	for x: float in across:
		var low := INF
		var raised := false   # on something that stands up from lower ground passed on the way
		var ours := false     # ... and it reaches under the cart where that is now
		for i in n + 1:
			var s := float(i) / n
			var p := a.lerp(b, s) + Basis(Vector3.UP, yaw + turn * s) * Vector3(x, 0.0, 0.0)
			var y: Variant = _floor(body, Vector3(p.x, cart.global_position.y, p.z))
			if y == null or y > top:
				return false
			low = minf(low, y)
			if y > low + step:
				var in_cart := here * p
				ours = (raised and ours) or (absf(in_cart.x - box_at.x) <= half.x and absf(in_cart.z - box_at.z) <= half.z)
				raised = true
			elif raised:
				if not ours:
					return false
				raised = false
		if raised and not ours:
			return false
	return true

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

# The highest floor under the cart where it is, and a step more: nothing above this is ever crossed. A thin rod can lie
# between all the floor points (and the cart hang on it), so the room under the box is felt too, up to the box's bottom.
func _top(body: CharacterBody3D) -> float:
	var top := cart.global_position.y
	var under: Variant = cart.call("_heights", body, cart.global_position, cart.rotation.y)
	if under != null:
		for row: Array in under:
			for v: float in row:
				top = maxf(top, v)
	top += float((cart.get("cfg") as Dictionary)["maxStepM"])
	var box_at: Vector3 = cart.get("BOX_AT")
	var size: Vector3 = cart.get("BOX_SIZE")
	var belly := cart.global_position.y + box_at.y - size.y * 0.5
	var slab := BoxShape3D.new()
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = slab
	q.collision_mask = int(cart.get("MASK"))
	q.exclude = [cart.get_rid(), body.get_rid()]
	var felt := top + SWEEP_CLEAR   # the bottom of what is felt for; it goes up until the room above it is empty
	while felt < belly:
		var tall := belly - felt
		slab.size = Vector3(size.x, tall, size.z)
		q.transform = Transform3D(Basis(Vector3.UP, cart.rotation.y), Vector3(cart.global_position.x, belly - tall * 0.5, cart.global_position.z)) \
				* Transform3D(Basis.IDENTITY, Vector3(box_at.x, 0.0, box_at.z))
		if cart.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty():
			break
		felt += 0.01
	return top if is_equal_approx(felt, top + SWEEP_CLEAR) else felt + TOL

# The floor right under the axle at `at`, or null.
func _floor(body: CharacterBody3D, at: Vector3) -> Variant:
	var q := PhysicsRayQueryParameters3D.create(at + Vector3.UP * 0.8, at + Vector3.DOWN * 0.6, 1, [cart.get_rid(), body.get_rid()])
	var hit := cart.get_world_3d().direct_space_state.intersect_ray(q)
	return null if hit.is_empty() else (hit["position"] as Vector3).y

# Nothing solid on the straight line from `a` to `b`.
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
	(cart.get("room") as RefCounted).set("_pose_left", 0.0)   # sent at once (cart_room.gd)
	cart.call("_send_pose", 0.0)
	tugs += 1
	rest()
