# Headless test of everything that turns on the bike and the cart (#1178, scripts/wheel_spin.gd, bike_front.gd,
# cart_wheels.gd), on its own flat floor: the bike's wheels turn by the ground that passed under them, forwards and
# backwards, and stand when it stands; the cranks go round only while you pedal, once per metresPerCrankTurn; the
# cart's wheels each turn by their own way (the outer one faster in a circle behind the bike, both alike pushed
# straight by hand); between two ticks the drawn angle only ever goes on.
#   godot --headless --path godot -s res://test/wheel_spin_test.gd --fixed-fps 60
# Prints the measured numbers and "WHEEL SPIN OK" (exit 0) or "WHEEL SPIN FAIL: <reason>" (exit 1).
extends SceneTree

const PlayerScene := preload("res://scenes/player.tscn")
const RideBike := preload("res://scripts/ride_bike.gd")
const Cart := preload("res://scripts/scrap_cart.gd")
const CartArt := preload("res://scripts/scrap_cart_art.gd")
const Bike := preload("res://scripts/folding_bike.gd")
const GameData := preload("res://scripts/game_data.gd")
const KEYS := ["move_forward", "move_back", "move_left", "move_right"]

var _world: Node3D
var _player: CharacterBody3D
var _bike: Node3D
var _cart: CharacterBody3D

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run.call_deferred()

func _run() -> void:
	var why: String = await _check()
	for k: String in KEYS:
		Input.action_release(k)
	print("WHEEL SPIN OK" if why == "" else "WHEEL SPIN FAIL: " + why)
	quit(0 if why == "" else 1)

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame

func _hold(keys: Array) -> void:
	for k: String in KEYS:
		if keys.has(k):
			Input.action_press(k)
		else:
			Input.action_release(k)

func _make() -> void:
	if is_instance_valid(_world):
		root.remove_child(_world)
		_world.free()
	root.get_node("GameState").state["cart"] = {}
	_world = Node3D.new()
	root.add_child(_world)
	current_scene = _world
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(600, 1, 600)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position = Vector3(0, -0.5, 0)
	_world.add_child(floor_body)
	_player = PlayerScene.instantiate() as CharacterBody3D
	_player.position = Vector3(0, 0.02, 4.4)
	_world.add_child(_player)
	_bike = RideBike.stand(_world, Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3.ZERO))
	_cart = Cart.placed("plots")
	_cart.position = Vector3(0, 0, 2.6)
	_world.add_child(_cart)
	await _ticks(20)

func _spins() -> Dictionary:
	return ((_bike.get("look") as Node3D).get_node("Look/Front") as Node).get("spins")

func _angle(of: Dictionary, which: String) -> float:
	return float((of[which] as RefCounted).get("angle"))

func _flat(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

# Ride with `keys` held until the bike has gone `metres` (or `most` ticks): [metres gone, front, rear, cranks: radians turned].
func _go(keys: Array, metres: float, most := 1200) -> Array:
	var spins := _spins()
	var from := _player.global_position
	var start := [_angle(spins, "front"), _angle(spins, "rear"), _angle(spins, "cranks")]
	_hold(keys)
	for i in most:
		await physics_frame
		if _flat(_player.global_position, from) >= metres:
			break
	return [_flat(_player.global_position, from), _angle(spins, "front") - start[0], _angle(spins, "rear") - start[1], _angle(spins, "cranks") - start[2]]

func _off(got: float, want: float) -> float:
	return absf(got - want) / absf(want) * 100.0

# Points over a bent patch of the bike (folding_bike.gd), `nu` along and `nv` round it.
func _samples(q: Dictionary, nu: int, nv: int) -> Array:
	var out := []
	for i in nu + 1:
		for j in nv + 1:
			out.append(Bike.point(q, float(i) / nu, float(j) / nv)[0])
	return out

# The kickstand of the ridden bike is folded up: clear of the cranks and pedals all the way round, of the rear wheel
# and of the cart's hitch bracket. Parked, it is down, its foot on the ground.
func _stand_clear() -> String:
	var ridden := Bike.new(0.0, true)
	var stand := []
	var cranks := []
	var pedals := {1.0: [], -1.0: []}
	for q: Dictionary in ridden.patches:
		if q.has("stand"):
			stand.append_array(_samples(q, 24, 4))
		elif String(q.get("part", "")) == "cranks" and q.has("p"):
			cranks.append_array(_samples(q, 5, 4))
		elif String(q.get("part", "")).begins_with("pedal"):
			pedals[-1.0 if q["part"] == "pedal_left" else 1.0].append_array(_samples(q, 5, 4))
	var low := INF
	var high := -INF
	for p: Vector3 in stand:
		low = minf(low, p.y)
		high = maxf(high, p.y)
	var nearest := INF
	var at_deg := 0.0
	for step in 72:
		var turn := Basis(Vector3.BACK, deg_to_rad(step * 5.0))
		var swept := cranks.map(func(c: Vector3) -> Vector3: return Bike.BB + turn * (c - Bike.BB))
		for side: float in pedals:   # a pedal goes round with its crank and stays level
			var away := Bike.BB + turn * (Bike.pedal(side) - Bike.BB) - Bike.pedal(side)
			swept.append_array(pedals[side].map(func(c: Vector3) -> Vector3: return c + away))
		for now: Vector3 in swept:
			for p: Vector3 in stand:
				if now.distance_squared_to(p) < nearest * nearest:
					nearest = now.distance_to(p)
					at_deg = step * 5.0
	var wheel := INF
	for p: Vector3 in stand:   # the tyre and rim: a ring 0.256 m out, 0.022 m to each side; the hub's barrel at the axle
		var out_r := Vector2(p.x - Bike.REAR.x, p.y - Bike.REAR.y).length()
		wheel = minf(wheel, Vector2(maxf(0.0, out_r - 0.256), maxf(0.0, absf(p.z) - 0.024)).length())
		wheel = minf(wheel, Vector2(maxf(0.0, out_r - 0.022), maxf(0.0, absf(p.z) - 0.066)).length())
	var bracket := INF
	var hitch: PackedVector3Array = (load("res://scripts/bike_hitch_art.gd") as GDScript).call("_mesh", "bracket").surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for v: Vector3 in hitch:
		for p: Vector3 in stand:
			bracket = minf(bracket, v.distance_to(p))
	var parked_low := INF
	for q: Dictionary in Bike.new(0.0).patches:
		if q.has("stand"):
			for p: Vector3 in _samples(q, 24, 4):
				parked_low = minf(parked_low, p.y)
	print("kickstand, ridden (folded %.0f deg about its hinge, %.2f to %.2f m above the ground): nearest the cranks and pedals over a whole turn %.3f m (at %.0f deg), the rear wheel %.3f m, the hitch bracket %.3f m; parked and not yet leaning: its foot %.3f m above the ground" % [
			rad_to_deg((Bike.STAND_FOOT - Bike.STAND_HINGE).angle_to(Bike.STAND_FOLDED - Bike.STAND_HINGE)), low, high, nearest, at_deg, wheel, bracket, parked_low])
	if nearest < 0.01 or wheel < 0.01 or bracket < 0.01:
		return "the folded kickstand is %.3f m from the cranks, %.3f m from the rear wheel, %.3f m from the bracket" % [nearest, wheel, bracket]
	# (parked, the bike leans onto it: that its foot then stands on the ground is folding_bike_test.gd's check, unchanged)
	if low < 0.12 or parked_low > 0.03:
		return "the folded stand hangs %.2f m above the ground, the parked one's foot is %.3f m above it before the bike leans" % [low, parked_low]
	return ""

# Over `ticks` physics ticks, what would be drawn at 90, 144 and 240 frames a second: for each spin the worst a drawn
# step is off the mean of the steps round it, in degrees. Even = every frame the wheel is as much further round.
func _evenness(spins: Dictionary, ticks := 24) -> Dictionary:
	var rates := [90.0, 144.0, 240.0]
	var drawn := {}
	var clock := {}
	for name: String in spins:
		for rate: float in rates:
			drawn[[name, rate]] = []
			clock[[name, rate]] = 0.0
	for tick in ticks:
		await physics_frame
		for key: Array in drawn:
			while float(clock[key]) < 1.0:
				(drawn[key] as Array).append(float((spins[key[0]] as RefCounted).call("at", clock[key])))
				clock[key] = float(clock[key]) + 60.0 / float(key[1])
			clock[key] = float(clock[key]) - 1.0
	var worst := {}
	for key: Array in drawn:
		var steps := []
		var d: Array = drawn[key]
		for i in range(1, d.size()):
			steps.append(float(d[i]) - float(d[i - 1]))
		var off := 0.0
		for i in range(2, steps.size() - 2):
			var mean := (float(steps[i - 2]) + float(steps[i - 1]) + float(steps[i]) + float(steps[i + 1]) + float(steps[i + 2])) / 5.0
			off = maxf(off, absf(float(steps[i]) - mean))
		worst[key] = [rad_to_deg(off), rad_to_deg(absf(float(steps[steps.size() / 2])))]
	return worst

# One line for the report and the worst of all, degrees.
func _even_line(what: String, worst: Dictionary) -> float:
	var parts := []
	var most := 0.0
	for key: Array in worst:
		parts.append("%s at %d: %.4f (step %.2f)" % [key[0], int(key[1]), worst[key][0], worst[key][1]])
		most = maxf(most, float(worst[key][0]))
	print("%s, drawn step off its local mean, deg: %s" % [what, "; ".join(parts)])
	return most

func _check() -> String:
	var stand_why := _stand_clear()
	if stand_why != "":
		return stand_why
	await _make()
	var per_turn := float(GameData.load_data("bike")["WHEELS"]["metresPerCrankTurn"])
	if not _bike.call("mount", _player):
		return "could not get on"
	await _ticks(5)
	var model := _bike.get("look") as Node3D
	var picture := (model.get_node("Look") as MeshInstance3D).material_override
	var bike_meshes := model.find_children("*", "MeshInstance3D", true, false).filter(func(m: MeshInstance3D) -> bool: return m.material_override == picture).size()
	var cart_meshes := (_cart.get_node("Look") as Node3D).find_children("*", "MeshInstance3D", true, false).size()
	print("meshes: the ridden bike %d (body, front, two wheels, cranks, two pedals), the cart %d (body, two wheels)" % [bike_meshes, cart_meshes])
	if bike_meshes != 7 or cart_meshes != 3:
		return "the ridden bike must be 7 meshes and the cart 3"

	# --- the bike's wheels ---
	var went: Array = await _go(["move_forward"], 10.0)
	var want: float = went[0] / Bike.WHEEL
	print("ridden %.2f m straight: front wheel %.2f rad, rear %.2f rad, wanted %.2f (off %.2f %% and %.2f %%)" % [went[0], went[1], went[2], want, _off(went[1], want), _off(went[2], want)])
	if _off(went[1], want) > 2.0 or _off(went[2], want) > 2.0:
		return "10 m forwards: the wheels turned %.2f / %.2f rad, wanted %.2f" % [went[1], went[2], want]
	# pedalling at a steady speed: wait for the cruise, then 9 m
	await _ticks(360)
	went = await _go(["move_forward"], 9.0)
	var turns: float = went[3] / TAU
	print("pedalling %.2f m at %.2f m/s: cranks %.3f turns, wanted %.3f (one per %.1f m)" % [went[0], _bike.get("speed"), turns, went[0] / per_turn, per_turn])
	if _off(turns, went[0] / per_turn) > 5.0:
		return "pedalling 9 m turned the cranks %.2f times" % turns
	went = await _go([], 5.0)
	print("coasting %.2f m: cranks %.4f rad, wheels %.2f rad" % [went[0], went[3], went[2]])
	if went[3] != 0.0 or went[2] <= 0.0:
		return "coasting: the cranks turned %.3f rad" % went[3]
	went = await _go(["move_back"], 100.0, 240)
	print("braking to a stop over %.2f m: cranks %.4f rad, wheels %.2f rad" % [went[0], went[3], went[2]])
	if went[3] != 0.0:
		return "braking: the cranks turned %.3f rad" % went[3]
	_hold([])
	_bike.set("speed", 0.0)
	await _ticks(30)
	went = await _go(["move_back"], 1.0)
	want = -went[0] / Bike.WHEEL
	print("pushed back %.2f m with the feet: front wheel %.2f rad, rear %.2f rad, wanted %.2f (off %.2f %%), cranks %.4f rad" % [went[0], went[1], went[2], want, _off(went[2], want), went[3]])
	if _off(went[1], want) > 5.0 or _off(went[2], want) > 5.0 or went[3] != 0.0:
		return "1 m backwards: the wheels turned %.2f / %.2f rad, wanted %.2f; cranks %.3f" % [went[1], went[2], want, went[3]]
	_hold([])
	_bike.set("speed", 0.0)
	await _ticks(30)
	went = await _go([], 1.0, 60)
	print("standing 60 ticks: wheels %.5f / %.5f rad, cranks %.5f rad" % [went[1], went[2], went[3]])
	if went[1] != 0.0 or went[2] != 0.0 or went[3] != 0.0:
		return "the wheels turn while the bike stands"
	# drawn 144 times a second at a steady speed: every frame the wheel is further round
	_hold(["move_forward"])
	await _ticks(420)
	var rear := _spins()["rear"] as RefCounted
	var drawn := []
	var clock := 0.0
	for tick in 12:
		await physics_frame
		while clock < 1.0:
			drawn.append(float(rear.call("at", clock)))
			clock += 60.0 / 144.0
		clock -= 1.0
	var least := INF
	var most_step := 0.0
	for i in range(1, drawn.size()):
		least = minf(least, drawn[i] - drawn[i - 1])
		most_step = maxf(most_step, drawn[i] - drawn[i - 1])
	print("at %.2f m/s, drawn 144 times a second: %d frames, each %.4f to %.4f rad further" % [_bike.get("speed"), drawn.size(), least, most_step])
	if least <= 0.0 or most_step > least * 1.5:
		return "the drawn wheel steps between ticks (%.4f to %.4f rad a frame)" % [least, most_step]
	# a full-lock circle at walking pace, two laps: each wheel turns by its OWN way (the front runs on the wider circle)
	_hold(["move_left"])
	var paths := [0.0, 0.0]
	var was: Variant = null
	var lap := 0.0
	var heading := _player.rotation.y
	var s0 := [_angle(_spins(), "front"), _angle(_spins(), "rear")]
	for i in 3000:
		_bike.set("speed", 1.5)
		await physics_frame
		var ahead: Vector3 = _bike.call("ahead")
		var mid: Vector3 = _bike.call("middle")
		var now := [mid + ahead * Bike.FRONT.x, mid + ahead * Bike.REAR.x]
		if was != null:
			paths[0] += (now[0] as Vector3).distance_to(was[0])
			paths[1] += (now[1] as Vector3).distance_to(was[1])
		was = now
		lap += absf(angle_difference(heading, _player.rotation.y))
		heading = _player.rotation.y
		if lap >= 2.0 * TAU:
			break
	await physics_frame
	var front_rad: float = _angle(_spins(), "front") - float(s0[0])
	var rear_rad: float = _angle(_spins(), "rear") - float(s0[1])
	print("full lock (bar %.1f deg) at 1.5 m/s, %.2f laps: front wheel %.2f rad for its own %.2f m (wanted %.2f, off %.2f %%), rear %.2f rad for its own %.2f m (wanted %.2f, off %.2f %%)" % [
			rad_to_deg(float(_bike.get("steer"))), lap / TAU, front_rad, paths[0], paths[0] / Bike.WHEEL, _off(front_rad, paths[0] / Bike.WHEEL),
			rear_rad, paths[1], paths[1] / Bike.WHEEL, _off(rear_rad, paths[1] / Bike.WHEEL)])
	if _off(front_rad, paths[0] / Bike.WHEEL) > 2.0 or _off(rear_rad, paths[1] / Bike.WHEEL) > 2.0 or paths[0] < paths[1] * 1.1:
		return "in a full-lock circle the wheels turned %.2f (front) and %.2f (rear) rad for %.2f and %.2f m" % [front_rad, rear_rad, paths[0], paths[1]]
	# getting off: the wheels stay as they stopped
	_hold([])
	_bike.set("speed", 0.0)
	await _ticks(10)
	var stopped := (model.get_node("Look/RearWheel") as Node3D).transform
	if not _bike.call("dismount"):
		return "could not get off"
	await _ticks(10)
	var kept := (model.get_node_or_null("Look/RearWheel") as Node3D)
	print("off the bike: the rear wheel %s" % ("stands as it stopped" if kept != null and kept.transform.is_equal_approx(stopped) else "SNAPPED"))
	if kept == null or not kept.transform.is_equal_approx(stopped):
		return "the parked bike's wheel did not stay as it stopped"

	# --- the cart behind the bike, in a steady circle ---
	await _make()
	if not _cart.grab(_player) or not _bike.call("hitch", _cart, _player) or not _bike.call("mount", _player):
		return "could not hitch the cart and get on: %s" % _bike.get("last_note")
	var wheels := (_cart.get_node("Look/Wheels") as Node).get("spins") as Dictionary
	_hold(["move_forward"])
	await _ticks(600)
	var even: float = _even_line("towed straight at %.2f m/s" % float(_bike.get("speed")), await _evenness(wheels))
	_hold(["move_forward", "move_left"])
	await _ticks(720)
	even = maxf(even, _even_line("towed in the steady circle", await _evenness(wheels)))
	if even > 0.05:
		return "the towed cart's wheels are drawn unevenly: a step is %.3f degrees off its local mean" % even
	var a0 := [_angle(wheels, "L"), _angle(wheels, "R")]
	var path := 0.0
	var turned := 0.0
	var at := _cart.global_position
	var yaw := _cart.rotation.y
	for i in 360:
		await physics_frame
		path += _flat(_cart.global_position, at)
		turned += angle_difference(yaw, _cart.rotation.y)
		at = _cart.global_position
		yaw = _cart.rotation.y
	var left: float = _angle(wheels, "L") - float(a0[0])
	var right: float = _angle(wheels, "R") - float(a0[1])
	var radius := path / absf(turned)
	var half := CartArt.WHEEL_X
	# Towed, the cart goes handle first: its wheels turn backwards as seen from its nose, and its own left (-x) wheel
	# runs on the right of the way it goes, which is the outside of a left circle.
	var outer := maxf(absf(left), absf(right))
	var inner := minf(absf(left), absf(right))
	var ratio_want := (radius + half) / (radius - half)
	print("towed in a left circle of %.2f m (the cart's axle), %.2f m gone: its left wheel %.2f rad, its right %.2f rad, outer / inner %.4f, wanted %.4f (off %.2f %%)" % [
			radius, path, left, right, outer / inner, ratio_want, _off(outer / inner, ratio_want)])
	if left >= 0.0 or right >= 0.0 or absf(left) < absf(right) or _off(outer / inner, ratio_want) > 3.0:
		return "in a left circle of %.2f m the cart's wheels turned %.2f (its left) and %.2f (its right) rad" % [radius, left, right]
	if _off((absf(left) + absf(right)) * 0.5 * CartArt.WHEEL_R, path) > 3.0:
		return "the cart went %.2f m, its wheels rolled %.2f m" % [path, (absf(left) + absf(right)) * 0.5 * CartArt.WHEEL_R]
	_hold([])

	# --- the cart pushed by hand ---
	await _make()
	_cart.global_position = Vector3(8, 0, 2.6)   # clear of the bike
	_player.global_position = Vector3(8, 0.02, 4.4)
	await _ticks(10)
	if not _cart.grab(_player):
		return "could not take the cart"
	wheels = (_cart.get_node("Look/Wheels") as Node).get("spins") as Dictionary
	a0 = [_angle(wheels, "L"), _angle(wheels, "R")]
	var from := _cart.global_position
	_hold(["move_forward"])
	await _ticks(150)   # up to pushing pace
	var pushed_even: float = _even_line("pushed by hand", await _evenness(wheels))
	if pushed_even > 0.05:
		return "the pushed cart's wheels are drawn unevenly: a step is %.3f degrees off its local mean" % pushed_even
	for i in 900:
		await physics_frame
		if _flat(_cart.global_position, from) >= 3.0:
			break
	_hold([])
	await _ticks(60)
	var gone := _flat(_cart.global_position, from)
	left = _angle(wheels, "L") - float(a0[0])
	right = _angle(wheels, "R") - float(a0[1])
	want = gone / CartArt.WHEEL_R
	print("pushed %.2f m by hand: left wheel %.2f rad, right %.2f rad, wanted %.2f (off %.2f %% and %.2f %%)" % [gone, left, right, want, _off(left, want), _off(right, want)])
	if gone < 2.9 or _off(left, want) > 3.0 or _off(right, want) > 3.0:
		return "pushed %.2f m: the wheels turned %.2f / %.2f rad, wanted %.2f" % [gone, left, right, want]
	var before := [_angle(wheels, "L"), _angle(wheels, "R")]
	await _ticks(60)
	if _angle(wheels, "L") != before[0] or _angle(wheels, "R") != before[1]:
		return "the standing cart's wheels turn"
	return ""
