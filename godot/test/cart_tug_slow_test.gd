# Headless test of Space on a wedged cart on a slow computer (#1311): one press gives one jerk, or the line that there is
# no place, whatever the speed of the computer. The cart stands astride a thin rod, or askew on a pallet, or in a pen with
# nowhere to go; empty and full; W let go before Space, still held with it, or held with A. The speeds are 1, 3 and 40 looks of the
# search in one tick (LOOKS in cart_tug_test.gd). Last: a tap of Space shorter than one picture, and the place left in
# the middle of a search (no errors).
#   godot --headless --path godot -s res://test/cart_tug_slow_test.gd --fixed-fps 60
# Prints "CART TUG SLOW OK" (exit 0) or "CART TUG SLOW FAIL: <reason>" (exit 1).
extends "res://test/cart_tug_test.gd"

const SPEEDS := [1, 3, 40]
const SEARCH_TICKS := 1800   # the longest a search may take here
const LETTING_GO := [0, 8, 14]   # ticks between letting go of W and Space

# [name, boxes, axle, heading deg, there is a place for it]
func _poses() -> Array:
	var pen := [[-0.6, 0.0, Vector3(0.1, 2.0, 4.0)], [0.6, 0.0, Vector3(0.1, 2.0, 4.0)], [0.0, -1.0, Vector3(1.3, 2.0, 0.1)], [0.0, 1.75, Vector3(1.3, 2.0, 0.1)]]
	return [
		["10 cm rod", [[0.0, -0.11, Vector3(1.6, 0.10, 0.02)]], Vector3.ZERO, 0.0, true],
		["12 cm rod", [[0.0, -0.11, Vector3(1.6, 0.12, 0.02)]], Vector3.ZERO, 0.0, true],
		["askew on a pallet", _pallets(Vector2(1.2, 0.8), 0.13), Vector3(-0.19, 0.13, -0.16), -30.0, true],
		["pen", pen, Vector3.ZERO, 0.0, false],
	]

func _fill() -> void:
	for i in 4:
		_cart.load_ids.append("lead_sheathed_cable")   # 4 x 15 kg = all it takes

# One press of Space on the wedged cart. `held`: the keys still down with it; else W is let go `gap` ticks before.
# "" or what went wrong; the place it went to is added to `places`.
func _one_press(pose: Array, full: bool, held: Array, gap: int, tap: bool, places: Array) -> String:
	_fresh(pose[1])
	await _ticks(1)
	if not await _take(pose[2], deg_to_rad(pose[3])):
		return "could not take the handle"
	if full:
		_fill()
	_key(KEY_W, true)
	for i in int(OFFER_S * 60.0):
		await physics_frame
		if _cart.tug.offered:
			break
	if not _cart.tug.offered:
		return "not offered"
	if held.is_empty():
		_key(KEY_W, false)
		await _ticks(gap)
	for k: int in held:
		_key(k as Key, true)
	if not _cart.tug.offered:
		return "the offer went before Space"
	var was := _cart.transform
	if tap:   # as the system sends it: both between two pictures
		await process_frame
		_key(KEY_SPACE, true)
		_key(KEY_SPACE, false)
		await _ticks(2)
	else:
		_key(KEY_SPACE, true)
		await _ticks(3)
		_key(KEY_SPACE, false)
	var waited := 0
	while _cart.tug.busy and waited < SEARCH_TICKS:
		if _cart.transform != was:
			return "moved %.1f cm while the place was looked for" % (_cart.global_position.distance_to(was.origin) * 100.0)
		await physics_frame
		waited += 1
	_slowest_ticks = maxi(_slowest_ticks, waited)
	var said: bool = _cart.last_note == String(_cart.tug.cfg["text"]["noPlace"])
	if _cart.tug.tugs != (1 if pose[4] else 0) or said == bool(pose[4]):
		return "%d jerks, the line says '%s'" % [_cart.tug.tugs, _cart.last_note]
	_keys_up()
	if pose[4] and held.is_empty():   # the keys still held drive it on at once, so only then is the place compared
		places.append(_cart.global_position)
	return ""

func _run() -> void:
	root.get_node("Places").autostart = false
	root.get_node("GameState").reset_state()
	var bad: Array = []
	var presses := 0
	for pose: Array in _poses():
		for full: bool in [false, true]:
			var places: Array = []
			for speed: int in SPEEDS:
				CountedTug.looks = speed
				var ways: Array = [[[KEY_W], 0], [[KEY_W, KEY_A], 0]]
				for gap: int in LETTING_GO:
					ways.append([[], gap])
				for way: Array in ways:
					presses += 1
					var why := await _one_press(pose, full, way[0], way[1], false, places)
					if why != "":
						bad.append("%s, %s, %d looks a tick, %s: %s" % [pose[0], "full" if full else "empty", speed,
								"W let go %d ticks before" % way[1] if way[0].is_empty() else ("W held" if way[0].size() == 1 else "W and A held"), why])
			for at: Vector3 in places:
				if at.distance_to(places[0]) > 0.05:
					bad.append("%s, %s: jerked to %s, another time to %s" % [pose[0], "full" if full else "empty", at, places[0]])
	CountedTug.looks = 3
	presses += 1
	var tapped := await _one_press(_poses()[0], false, [], 2, true, [])
	if tapped != "":
		bad.append("a tap shorter than one picture: %s" % tapped)
	# The raid ends in the middle of a search: it is dropped, and no errors (the CI looks for them).
	_fresh(_poses()[3][1])
	await _ticks(1)
	CountedTug.looks = 1
	if await _take(Vector3.ZERO, 0.0) and await _hold_for_offer(KEY_W, 3.0) >= 0.0:
		_key(KEY_SPACE, true)
		await _ticks(5)
		if not _cart.tug.busy:
			bad.append("left in the middle of a search: it was over already, nothing is shown by it")
	else:
		bad.append("left in the middle of a search: not offered")
	_fresh([])
	await _ticks(5)
	for b: String in bad:
		print("    ", b)
	if not bad.is_empty():
		print("CART TUG SLOW FAIL: %d of %d presses of Space" % [bad.size(), presses])
		quit(1)
		return
	print("OK: %d presses of Space, each one jerk or the line; the longest search took %d ticks" % [presses, _slowest_ticks])
	print("CART TUG SLOW OK")
	quit(0)
