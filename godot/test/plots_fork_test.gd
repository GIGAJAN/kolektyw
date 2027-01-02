# The wide places of the old road in the wood (#1189): in the lay-by and at the fork you can turn round, alone and with the cart, to both sides, also when
# you ride carelessly and begin beside the middle or too early; each way on from the fork is shut in the dark, and you get out of it again. The
# pilot and its keys are those of plots_road_test.gd (the whole ride from the yard is there); here every try begins on the road a little before the place.
#   godot --headless --path godot -s res://test/plots_fork_test.gd --fixed-fps 60        prints "PLOTS FORK OK"
extends "res://test/plots_road_test.gd"

const BEFORE := 11.0  # metres from the middle of the place where a try begins

var _patient := false  # the rider keeps pedalling against whatever stops them
var _backing := 0      # ticks left of pushing back
var _backs := 0        # how often that was needed

func _run() -> void:
	root.get_node("Places").set("autostart", false)
	_cfg = GameData.load_data("plots/site")
	_loop = WoodWall.loop(_cfg["edge"], float(_cfg["woodWall"]["inside"]))
	for room in 2:
		for side: float in [-1.0, 1.0]:
			await _round(room, side, false, Vector2.ZERO)
			for off: Vector2 in [Vector2.ZERO, Vector2(-1.5, 0), Vector2(1.5, 0), Vector2(0, -2.0), Vector2(0, 1.5)]:
				await _round(room, side, true, off)
	for cart: bool in [false, true]:
		for k in WoodWall.stops(_cfg).size():
			await _arm(k, cart)
	_keys_up()
	DirAccess.remove_absolute("user://save.json")
	if _bad == 0:
		print("PLOTS FORK OK")
	quit(0 if _bad == 0 else 1)

# As a player: stopped for half a second, you push yourself back with your feet, the bar the other way, and try again.
func _drive(turn: float, pace: float) -> void:
	if not _patient and _backing == 0 and pace > 0.0 and _still > HZ / 2:
		_backing = HZ * 3 / 2
		_backs += 1
	if _backing > 0:
		_backing -= 1
		await super._drive(-turn, -1.0)
	else:
		await super._drive(turn, pace)

# On the bike, on the road BEFORE metres ahead of `mid` and facing along it, with the repaired cart on the hook or alone. Gives the number of the next road point.
func _ready_before(mid: Vector2, cart: bool) -> int:
	var way := _way()
	var n := 1
	while way[n].distance_to(mid) > BEFORE:
		n += 1
	var on: Vector2 = way[n - 1]
	var d: Vector2 = (way[n] - on).normalized()
	var yaw := atan2(-d.x, -d.y)
	if cart:
		await _visit(null, 0.0, true)
		_stand(Vector3(on.x, 0, on.y), yaw)
		var behind := _flat(_bike.call("middle")) - d * 2.4
		_cart.global_position = Vector3(behind.x, 0.05, behind.y)
		_cart.rotation.y = yaw
		_cart.set("_want_yaw", yaw)
		await _ticks(10)
		_player.global_position = _cart.call("handle_spot")
		_check(_cart.call("grab", _player), "could not take the cart: %s" % _cart.get("last_note"))
		await _ticks(5)
		var seat := _bike.get("seat") as Node3D
		await _use(seat)
		_check(_bike.get("tow") != null, "E did not hook the cart on: %s" % _bike.get("last_note"))
		await _use(seat)
		_check(_bike.get("rider") == _player, "E did not sit you on the bike: %s" % _bike.get("last_note"))
	else:
		await _visit(Vector3(on.x, 0, on.y), yaw)
	_reset_ride()
	_backs = 0
	_backing = 0
	return n

# Round in room number `room` (0 = the lay-by, 1 = the fork) and a few metres back along the road. off = where the turn begins, from the middle of the
# room: metres to the left, metres further on.
func _round(room: int, side: float, cart: bool, off: Vector2) -> void:
	var r: Array = _cfg["edge"]["more"]["rooms"][room]
	var mid := Vector2(r[0], r[1])
	var who := "%s, %s, turning %s from (%.1f, %.1f)" % [["the lay-by", "the fork"][room], "with the cart" if cart else "bike alone", "right" if side < 0.0 else "left", off.x, off.y]
	var n := await _ready_before(mid, cart)
	var way := _way()
	var d: Vector2 = (mid - way[n]).normalized()
	var ok := await _follow([way[n], mid - d * 1.0 + d * off.y + d.orthogonal() * off.x])
	_check(ok, who + ": never got there, at %s" % _player.global_position)
	ok = await _turn_round(side, way[n])
	_check(ok and (off != Vector2.ZERO or _turn_near > (0.6 if cart else 1.0)), who + ": could not turn round well, %.2f m from the wall, at %s" % [_turn_near, _player.global_position])
	ok = await _follow([way[n], way[n - 1], way[n - 2], way[n - 3]])
	_check(ok and _worst < HZ and _near > 0.0, who + ": did not get back, at %s, stood %.1f s" % [_player.global_position, float(_worst) / HZ])
	_check(_backs <= (0 if off == Vector2.ZERO else 1), who + ": had to push back %d times" % _backs)
	print("PLOTS FORK: %s: %.2f m from the wall while turning, pushed back %d times" % [who, _turn_near, _backs])

# Into one way on from the fork, full pedal until it is shut, then round and back on to the road.
func _arm(k: int, cart: bool) -> void:
	var stop: Array = WoodWall.stops(_cfg)[k]
	var who := "way %d from the fork, %s" % [k + 1, "with the cart" if cart else "bike alone"]
	var arm := (_cfg["edge"]["more"]["arms"][k] as Array).map(func(p: Array) -> Vector2: return Vector2(p[0], p[1]))
	await _ready_before(arm[0], cart)
	var way := _way()
	var ok := await _follow([way[-1], arm[2], arm[3]])
	_check(ok, who + ": never got into it, at %s" % _player.global_position)
	_patient = true
	for i in 4 * HZ:
		await _drive(_off(arm[-1]) * 2.0, PACE)
	_patient = false
	_keys_up()
	var past := (_flat(_player.global_position) - (stop[0] as Vector2)).dot(stop[1])
	_check(past < 0.0 and past > -3.0, who + ": stopped %.2f m past the place where it is shut" % past)
	_reset_ride()
	ok = false
	for side: float in [1.0, -1.0]:
		if not ok:
			_still = 0
			ok = await _turn_round(side, way[-4])
	_check(ok, who + ": could not turn round where it is shut, at %s" % _player.global_position)
	_still = 0
	ok = await _follow([way[-3], way[-5]])
	_check(ok and _near > 0.0 and _backs <= 3, who + ": did not get back to the road, at %s" % _player.global_position)
	print("PLOTS FORK: %s: stopped %.2f m before the place where it is shut, turned, pushed back %d times" % [who, -past, _backs])
