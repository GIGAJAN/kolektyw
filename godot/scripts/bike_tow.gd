# The scrap cart hitched behind the bike (#1179): a trailer on a drawbar. The cart's handle hangs on the hitch point just
# behind the bike's rear tyre, so the cart rolls handle-first. Each tick, after the bike has moved (ride_bike.gd ride_tick),
# the cart's axle is pulled along the old drawbar line to where it is one drawbar length from the hitch again:
#   axle = hitch - length * normalize(hitch - old axle)
# That alone makes it follow and cut corners like a real trailer. Nothing is pushed by physics: the new pose must pass the
# cart's own checks (floor without a step, its box free) and the drawbar may not fold further than maxHitchAngleDeg.
# A pose that is not free is first tried swung a little about the hook (#1185): the cart scrapes past a corner and the
# bike loses some speed. Only if no swing helps does follow() say no, and the bike takes its whole tick back, so nothing
# goes through a wall and nothing shakes. On the hook the cart rides over what the bike rides over (rollOverM).
# How it is drawn between ticks: bike_tow_view.gd. Numbers: data/bike.json TOW. Tests: test/bike_cart_test.gd,
# test/bike_cart_blend_test.gd. Debug rides: tools/bike_debug_cart.gd.
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const Cart := preload("res://scripts/scrap_cart.gd")
const HitchArt := preload("res://scripts/bike_hitch_art.gd")
const View := preload("res://scripts/bike_tow_view.gd")
const STILL := 0.00001      # metres or radians: less than this the cart has not moved
const NO_BAR := 0.0001      # metres: with the axle this near under the hook the drawbar has no direction of its own
const FLOOR_CLEAR := 0.06   # metres the standing-room test is held above the floor, so that the floor is not "in it"
const HANDS_TICKS := 150    # physics ticks one try by hand gets in _hands_can_move (1 m takes about 0.8 s, loaded)
const HANDS_TURN_STEP := 15.0   # degrees: a turn on the spot is tried this far, twice this, and so on
const HITCH_META := "cart_hitch"   # on the bike's Interactable: the one thing hands on the cart may still use

var cfg: Dictionary
var bike: Node3D            # ride_bike.gd
var cart: CharacterBody3D   # scrap_cart.gd
var link: Node3D            # the bar from the cart's handle to the bike's bracket, seen only while hitched (#1184)
var angle := 0.0            # radians between where the bike points and the drawbar (0 = straight behind)
var refused := 0            # ticks taken back so far (tests)
var scraped := 0            # ticks in which the cart had to swing past something (tests)
var view := View.new()      # the cart as drawn between ticks
var _own_cfg: Dictionary    # the cart's numbers off the hook (on it, its step limit is the bike's rollOverM)
var _scraping := false      # the last tick was a scrape: one contact knocks once
var _stuck := 0             # ticks taken back in a row
var _wide := false          # held: wider swings are tried, and the fold limit drags instead of refusing (_seat)
var _free_m := 0.0          # metres rolled without a swing since it was held: `_wide` ends after wideOffM of them
var _since_cost := 99.0     # metres since a low thing last cost the pair speed
var _bumps_seen := 0

static func data() -> Dictionary:
	return GameData.load_data("bike")["TOW"]

# The cart in the player's hands goes behind the standing bike. Null (and a note on the bike) when it has no room there.
static func hitch(to_bike: Node3D, the_cart: CharacterBody3D, player: CharacterBody3D) -> RefCounted:
	var tow: RefCounted = (load("res://scripts/bike_tow.gd") as GDScript).new()
	tow.cfg = data()
	tow.bike = to_bike
	tow.cart = the_cart
	# Its place behind the bike is judged by the step it takes on the hook, so that a cart left standing on a low
	# thing, which the hands cannot move, can always be fetched with the bike.
	tow._own_cfg = the_cart.get("cfg")
	var towed: Dictionary = tow._own_cfg.duplicate()   # never into the GameData cache
	towed["maxStepM"] = float(to_bike.get("cfg")["rollOverM"])
	the_cart.set("cfg", towed)
	var ahead: Vector3 = to_bike.call("ahead")
	var pose: Array = tow._pose(tow.hitch_point(), ahead)
	var at: Variant = tow._valid(player, pose[0], pose[1])
	if at == null:
		the_cart.set("cfg", tow._own_cfg)
		to_bike.call("_note", String(tow.cfg["text"]["noRoom"]))
		return null
	the_cart.call("release")
	the_cart.global_position = at
	the_cart.rotation.y = pose[1]
	the_cart.set("hitch", to_bike)
	tow.view.start(the_cart, float(to_bike.get("cfg")["ground"]["viewDropMaxM"]))
	tow.link = HitchArt.link(to_bike.get("look") as Node3D, the_cart)
	(the_cart.get_node("Handle") as Node).set("prompt_text", String(tow.cfg["text"]["unhitch"]))
	the_cart.call("_changed")   # saved, and told to friends, like any other move of the cart
	# You stood at the cart's handle, wherever that was; the cart is now behind the bike. You are put beside the hook,
	# clear of both and within reach of the saddle ("Wsiądź na rower" reaches mountReach from the bike).
	var side: Vector3 = ahead.cross(Vector3.UP)
	var aside: Array = tow.cfg["stepAsideM"]
	for spot: Vector3 in [-side * aside[0], side * aside[0], -side * aside[0] - ahead * aside[1], side * aside[0] - ahead * aside[1]]:
		if _fits(player, tow.hitch_point() + spot):
			player.global_position = tow.hitch_point() + spot + Vector3.UP * (player.global_position.y - tow.hitch_point().y)
			break
	return tow

# Off the hook, into the player's hands: the cart rolls back a little so that he can stand between it and the bike.
func release(player: CharacterBody3D) -> bool:
	var back := -cart.global_basis.z * float(cfg["unhitchBackM"])
	var at: Variant = _valid(player, cart.global_position + back, cart.rotation.y)
	var stand: Vector3 = cart.call("handle_spot") + back
	if at == null or not _fits(player, stand, [cart.get_rid()]):
		bike.call("_note", String(cfg["text"]["noRoomOff"]))
		return false
	if not _hands_can_move(player, at, cart.rotation.y):
		bike.call("_note", String(cfg["text"]["stuckOff"]))
		return false
	cart.global_position = at
	player.global_position = Vector3(stand.x, player.global_position.y, stand.z)
	drop()
	cart.call("_changed")   # it rolled back: saved (and told to friends) where it stands now, not where it hung
	return true

# Left at `at`, could the hands (their lower step) take the cart handsMoveM from there: pushed, pulled, or turned on
# the spot by up to handsTurnDeg and then either? Tried out with the cart's own tick (scrap_cart.gd _advance) and put
# back as it was. What the hands cannot move only the bike could fetch again (#1234).
func _hands_can_move(player: CharacterBody3D, at: Vector3, yaw: float) -> bool:
	var kept := {"cfg": cart.get("cfg"), "_speed": cart.get("_speed"), "_want_yaw": cart.get("_want_yaw")}
	var was := cart.transform
	cart.set("cfg", _own_cfg)
	var health: Variant = player.get("health")
	var factor: float = 1.0 if health == null else health.speed_factor()
	var delta := 1.0 / Engine.physics_ticks_per_second
	var most := deg_to_rad(float(cfg["handsTurnDeg"]))
	var found := false
	for side: float in [0.0, 1.0, -1.0]:
		_set_down(at, yaw)
		var turned := 0.0
		var want := 0.0
		var held := false
		while not found and not held:
			want = minf(most, want + deg_to_rad(HANDS_TURN_STEP))
			while side != 0.0 and not held and turned < want - STILL:
				var last := cart.rotation.y
				cart.call("_advance", player, delta, 0.0, side, factor, true)
				var by := absf(angle_difference(last, cart.rotation.y))
				held = by <= STILL   # it turns no further: driven from as far as it got
				turned += by
			var from := cart.global_position
			var heading := cart.rotation.y
			for drive: float in [1.0, -1.0]:
				_set_down(from, heading)
				found = found or _drives(player, drive, delta, factor)
			_set_down(from, heading)
			if side == 0.0 or want >= most:
				break
		if found:
			break
	for key: String in kept:
		cart.set(key, kept[key])
	cart.transform = was
	return found

func _set_down(at: Vector3, yaw: float) -> void:
	cart.global_position = at
	cart.rotation.y = yaw
	cart.set("_speed", 0.0)
	cart.set("_want_yaw", yaw)

# W (+1) or S (-1) held from a standstill: does the cart get handsMoveM from where it is?
func _drives(player: CharacterBody3D, drive: float, delta: float, factor: float) -> bool:
	var from := cart.global_position
	for i in HANDS_TICKS:
		var before := cart.global_position
		var speed_before: float = cart.get("_speed")
		cart.call("_advance", player, delta, drive, 0.0, factor, true)
		if Vector2(cart.global_position.x - from.x, cart.global_position.z - from.z).length() >= float(cfg["handsMoveM"]):
			return true
		if cart.global_position == before and float(cart.get("_speed")) == speed_before:
			return false   # held: the next tick would be this one again
	return false

# The link is gone; the cart stays where it is.
func drop() -> void:
	ride(bike.get("rider") as CharacterBody3D, false)
	view.clear()
	cart.set("cfg", _own_cfg)
	cart.set("hitch", null)
	if is_instance_valid(link):
		link.free()
	(cart.get_node("Handle") as Node).set("prompt_text", "Złap wózek")
	bike.set("tow", null)

# The rider's body and the cart never push each other: the drawbar keeps them apart.
func ride(body: CharacterBody3D, on: bool) -> void:
	if body == null:
		return
	if on:
		body.add_collision_exception_with(cart)
	else:
		body.remove_collision_exception_with(cart)

# Where the handle hooks on: on the ground, hitchBackM behind the bike's middle.
func hitch_point() -> Vector3:
	return (bike.call("middle") as Vector3) - (bike.call("ahead") as Vector3) * float(cfg["hitchBackM"])

# What is left of the bike's speed and pull: towEmptyShare with an empty cart, towFullShare with a full one.
func speed_share() -> float:
	return lerpf(float(cfg["towEmptyShare"]), float(cfg["towFullShare"]), float(cart.call("load_share")))

# The cart one drawbar behind `hitch_at`, its handle towards `to_hitch`: [axle, yaw].
func _pose(hitch_at: Vector3, to_hitch: Vector3) -> Array:
	var axle := hitch_at - to_hitch * Cart.HANDLE_Z
	return [Vector3(axle.x, cart.global_position.y, axle.z), atan2(to_hitch.x, to_hitch.z)]

# The cart's own rules for a pose: floor it can roll on and its box free. The place to stand it, or null.
# On the hook one more thing must be free: the handle and its two bars between the box and the hook, which the cart's
# own box leaves out (by hand you stand there). Else a thin post could end up between the rider and the cart, and
# then neither way is free: the box meets it going forward, the rider's back going backward.
func _valid(body: CharacterBody3D, at: Vector3, yaw: float) -> Variant:
	var floor_y: Variant = cart.call("_ground", body, at, yaw)
	if floor_y == null:
		return null
	var to := Vector3(at.x, float(floor_y), at.z)
	if not cart.call("_clear", body, to, yaw):
		return null
	var zone: Dictionary = cfg["handleBox"]
	var box := BoxShape3D.new()
	box.size = Vector3(zone["size"][0], zone["size"][1], zone["size"][2])
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = box
	q.transform = Transform3D(Basis(Vector3.UP, yaw), to) * Transform3D(Basis.IDENTITY, Vector3(zone["at"][0], zone["at"][1], zone["at"][2]))
	q.collision_mask = Cart.MASK
	q.exclude = [cart.get_rid(), body.get_rid()]
	return to if cart.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty() else null

# One tick behind the moving bike. False = the cart cannot follow: the caller takes the bike's tick back.
func follow(body: CharacterBody3D, delta: float) -> bool:
	var ahead: Vector3 = bike.call("ahead")
	var hitch_at := hitch_point()
	var bar := hitch_at - cart.global_position
	bar.y = 0.0
	bar = bar.normalized() if bar.length() > NO_BAR else ahead
	var way := signf(float(bike.get("speed")))
	# The lines the drawbar may take this tick, the wanted one first. Riding forward there is one: the pull.
	var bars: Array[Vector3] = [bar]
	if way < 0.0:
		# Backing up, a pushed trailer folds by itself, so a hand on the drawbar steadies it: with the bar let go it is
		# eased straight; and where neither that nor the plain push is free (the cart between two things), it is held
		# as it is and the cart goes back without turning at all.
		var held := Vector3(sin(cart.rotation.y), 0.0, cos(cart.rotation.y))
		if absf(float(bike.get("steer"))) <= float(cfg["steadyBarShare"]) * float(bike.call("max_steer", bike.get("speed"))):
			var fold := ahead.signed_angle_to(bar, Vector3.UP)
			bars = [bar.rotated(Vector3.UP, -signf(fold) * minf(absf(fold), deg_to_rad(float(cfg["reverseStraighten"])) * delta)), bar, held]
		else:
			bars = [bar, held]
	var pose: Array = _pose(hitch_at, bars[0])
	var went := Vector2(pose[0].x - cart.global_position.x, pose[0].z - cart.global_position.z).length()
	if went <= STILL and absf(angle_difference(cart.rotation.y, pose[1])) <= STILL:
		_heard(body, delta, 0.0, false)
		view.rolled(0.0, float(bike.get("cfg")["eyeEase"]), delta)
		return true
	var seat := _seat(body, hitch_at, bars, ahead, way < 0.0)
	if seat.is_empty():
		return false
	var stepped: float = seat[0].y - cart.global_position.y
	went = Vector2(seat[0].x - cart.global_position.x, seat[0].z - cart.global_position.z).length()
	cart.global_position = seat[0]
	cart.rotation.y = seat[1]
	angle = ahead.angle_to(Vector3(sin(float(seat[1])), 0.0, cos(float(seat[1]))))
	# Dragged round at the fold limit (seat[2] is STILL): the tyres scrub sideways, so the pair only creeps, but it is
	# no scrape past a thing: losing scrapeKeep every tick would stop it for good (#1185 audit).
	var dragged: bool = seat[2] == STILL
	var swung: bool = seat[2] != 0.0 and not dragged
	_stuck = 0
	if dragged:
		var creep := float(cfg["dragSpeed"])
		bike.set("speed", clampf(float(bike.get("speed")), -creep, creep))
	elif swung:
		scraped += 1
		_free_m = 0.0
		bike.set("speed", float(bike.get("speed")) * float(cfg["scrapeKeep"]))
	elif _wide:
		# Free again only after some way rolled freely: one free tick between two held ones used to end the wide
		# search, and the cart was then refused wideAfterTicks more ticks, over and over (#1185 audit).
		_free_m += went
		if _free_m >= float(cfg["wideOffM"]):
			_wide = false
	_low_thing(stepped, went)
	_heard(body, delta, went, swung and not _scraping)
	_scraping = swung
	view.rolled(stepped if absf(stepped) > float(cfg["stepM"]) else 0.0, float(bike.get("cfg")["eyeEase"]), delta)
	if went > float(cfg["rolledM"]):
		cart.emit_signal("rolled", went, float(cart.call("load_kg")))
	cart.call("_send_pose", delta)
	return true

# Where the cart can stand with its handle on the hook: along one of `bars` (the wanted line first), else swung a little
# about the hook past what is in its way. [place, yaw, degrees swung], or empty when no line and no swing is free.
# A bar folded past the limit is no place; backing up, the cart is dragged round at the limit instead. While the pair is held (`_wide`: refused for wideAfterTicks, either way)
# more is tried: wider swings, and at the fold limit the cart is dragged round at the limit rather than refused, so
# that the way out is never refused as well.
# `backing`: the last of `bars` is the cart held as it stands; before any real swing it is tried nudged by fineDeg,
# the hand on the drawbar keeping a corner off a post: no scrape, no speed lost.
func _seat(body: CharacterBody3D, hitch_at: Vector3, bars: Array[Vector3], ahead: Vector3, backing := false) -> Array:
	var most := deg_to_rad(float(cfg["maxHitchAngleDeg"]))
	var from := bars[0]
	var dragged := false
	if ahead.angle_to(from) > most:
		if not _wide and not backing:
			return []   # folded to the limit: swinging the cart back by force is no way out, riding the other way is
		dragged = true   # backing up it is pushed round at the limit at once: full lock backwards creeps on
		from = ahead.rotated(Vector3.UP, signf(ahead.signed_angle_to(from, Vector3.UP)) * (most - deg_to_rad(float(cfg["limitBackDeg"]))))
		bars = [from]
	for b: Vector3 in bars:
		if ahead.angle_to(b) <= most:
			var pose: Array = _pose(hitch_at, b)
			var at: Variant = _valid(body, pose[0], pose[1])
			if at != null:
				return [at, pose[1], STILL if dragged else 0.0]   # dragged round at the limit counts as a scrape
	if backing and not dragged:
		for nudge: float in cfg["fineDeg"]:
			var b := bars[bars.size() - 1].rotated(Vector3.UP, deg_to_rad(nudge))
			if ahead.angle_to(b) <= most:
				var pose: Array = _pose(hitch_at, b)
				var at: Variant = _valid(body, pose[0], pose[1])
				if at != null:
					return [at, pose[1], 0.0]
	for swing: float in (cfg["swingsDeg"] as Array) + ((cfg["widerDeg"] as Array) if _wide else []):
		var b := from.rotated(Vector3.UP, deg_to_rad(swing))
		if swing == 0.0 or ahead.angle_to(b) > most:
			continue
		var pose: Array = _pose(hitch_at, b)
		var at: Variant = _valid(body, pose[0], pose[1])
		if at != null:
			return [at, pose[1], swing]
	return []

# The cart went up or down a step (on the hook it rides over what the bike does): the pair pays for a thing once.
func _low_thing(stepped: float, went: float) -> void:
	var bumps: int = bike.get("ground").get("bumps") if bike.get("ground") != null else 0
	if bumps != _bumps_seen:
		_bumps_seen = bumps
		_since_cost = 0.0   # the bike has just paid for it
	if absf(stepped) > float(cfg["stepM"]):
		if _since_cost > float(cfg["pairM"]):
			bike.set("speed", float(bike.get("speed")) * float(bike.get("cfg")["rollOverKeep"]))
		_since_cost = 0.0
	_since_cost += went

# The tick was taken back: a knock if it was going fast enough (the cart's own rule, cart.json NOISE.hitSpeed).
# Held for wideAfterTicks in a row, whichever way was tried, the search for a place goes wide (see _seat) until the
# cart rolls freely again: the pair must never be refused both ways while there is a way out.
func blocked(body: CharacterBody3D, delta: float, speed_was: float) -> void:
	refused += 1
	_stuck += 1
	if _stuck >= int(cfg["wideAfterTicks"]):
		_wide = true
		_free_m = 0.0
	_scraping = false
	view.still()
	_heard(body, delta, 0.0, absf(speed_was) >= float((cart.get("_noise") as Dictionary)["hitSpeed"]))

# The cart's own rattle and knock, and the guards hear it through the rider as they do through the one who pushes.
func _heard(body: CharacterBody3D, delta: float, went: float, hit: bool) -> void:
	cart.call("_rattle", delta, went, hit)
	var ears: Variant = body.get("stealth")
	if float(cart.get("rattle")) > 0.0 and ears is Node:
		(ears as Node).call("report_cart", float(cart.get("rattle")), float((cart.get("_noise") as Dictionary)["hold"]))

# Would the player's capsule be free standing at `at`?
static func _fits(body: CharacterBody3D, at: Vector3, but: Array = []) -> bool:
	var shape := body.get_node_or_null("CollisionShape3D") as CollisionShape3D
	if shape == null:
		return true
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = shape.shape
	q.transform = Transform3D(Basis.IDENTITY, Vector3(at.x, body.global_position.y + FLOOR_CLEAR, at.z) + shape.position)
	q.collision_mask = body.collision_mask
	var skip: Array[RID] = [body.get_rid()]
	for rid: RID in but:
		skip.append(rid)
	q.exclude = skip
	return body.get_world_3d().direct_space_state.intersect_shape(q, 1).is_empty()
