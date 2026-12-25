# The controls comfort pack (#1084): a number for each of its ten rules, measured by playing with the game's own keys.
#   godot --headless --fixed-fps 60 --path godot -s res://test/controls_comfort_test.gd        -> CONTROLS COMFORT OK
# One part only: -- ladder | buffer | reach | lean | edge | load | map | heap | prompt | shop
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const InteractableScript := preload("res://scripts/interactable.gd")
const HudPixel := preload("res://scripts/hud_pixel.gd")

var _bad: Array[String] = []
var _gs: Node
var _world: Node3D
var p: CharacterBody3D
var _used := {}

func _initialize() -> void:
	load("res://scripts/depot6/depot6_guards.gd").set("roll_places", false)  # walks laid out with the guards on their own beats (#1117)
	_run()

func _check(ok: bool, what: String) -> void:
	if not ok:
		_bad.append(what)
		print("  FAIL ", what)

func _run() -> void:
	await process_frame
	Input.use_accumulated_input = false
	Engine.set_meta("move_profile", "thief")
	root.get_node("Places").set("autostart", false)
	_gs = root.get_node("GameState")
	_gs.reset_state()
	var only := OS.get_cmdline_user_args()
	for part: String in ["ladder", "buffer", "reach", "lean", "edge", "load", "map", "heap", "prompt", "shop"]:
		if only.is_empty() or only.has(part):
			await call("_" + part)
			_release()
			if _world != null:
				_world.free()
				_world = null
			_gs.reset_state()
	if _bad.is_empty():
		print("CONTROLS COMFORT OK")
		quit(0)
	else:
		print("CONTROLS COMFORT FAIL: " + "; ".join(_bad))
		quit(1)

# ---- helpers ----

func _key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)
	Input.flush_buffered_events()

func _release() -> void:
	for k: Key in [KEY_W, KEY_A, KEY_S, KEY_D, KEY_E, KEY_C, KEY_CTRL, KEY_SHIFT, KEY_ALT, KEY_SPACE]:
		_key(k, false)

func _tick(n := 1) -> void:
	for i in n:
		await physics_frame
		await process_frame

func _box(at: Vector3, size: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	var s := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	s.shape = shape
	b.add_child(s)
	b.position = at
	_world.add_child(b)
	return b

func _flat_world() -> void:
	_world = Node3D.new()
	root.add_child(_world)
	_box(Vector3(0, -0.5, 0), Vector3(200, 1, 200))
	p = (load("res://scenes/player.tscn") as PackedScene).instantiate()
	_world.add_child(p)
	await _tick(2)

func _scene(path: String) -> void:
	_world = (load(path) as PackedScene).instantiate()
	root.add_child(_world)
	current_scene = _world
	await _tick(20)
	p = get_first_node_in_group("player")

func _stand(at: Vector3, yaw := 0.0) -> void:
	_release()
	if p.get("_crouch_toggle"):
		p.set("_crouch_toggle", false)
	p.global_position = at
	p.velocity = Vector3.ZERO
	p.rotation.y = yaw
	p.get_node("Head").rotation.x = 0.0
	await _tick(30)

func _cam() -> Camera3D:
	return p.get_node("Head/Camera3D")

# Turns the body and head so that the middle of the screen is on `at`.
func _aim(at: Vector3) -> void:
	for i in 3:
		var d := at - _cam().global_position
		p.rotation.y = atan2(-d.x, -d.z)
		p.get_node("Head").rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
		await _tick(2)

func _thing(at: Vector3, size: Vector3, offset := Vector3.ZERO) -> InteractableScript:
	var it := InteractableScript.new()
	it.prompt_text = "Test"
	it.add_box(size, offset)
	_world.add_child(it)
	it.position = at
	var n := str(it.get_instance_id())
	_used[n] = 0
	it.used.connect(func() -> void: _used[n] += 1)
	return it

func _uses(it: Object) -> int:
	return _used[str(it.get_instance_id())]

func _speed() -> float:
	return Vector2(p.velocity.x, p.velocity.z).length()

# ---- 1. ladder ----

# The biggest jump of the drawn view in one frame while `frames` frames go by.
func _watch(frames: int, worst: Array, at := Vector3.INF, look := Vector3.ZERO) -> void:
	if at == Vector3.INF:
		at = _cam().global_position
		look = -_cam().global_basis.z
	for i in frames:
		await _tick()
		var now := _cam().global_position
		var dir := -_cam().global_basis.z
		worst[0] = maxf(worst[0], at.distance_to(now))
		worst[1] = maxf(worst[1], rad_to_deg(look.angle_to(dir)))
		at = now
		look = dir

func _ladder() -> void:
	await _scene("res://scenes/places/depot6.tscn")
	for n: Node in get_nodes_in_group("guard"):
		n.process_mode = Node.PROCESS_MODE_DISABLED
	var ladders := _world.find_children("*", "Node3D", true, false).filter(func(n: Node) -> bool: return n is Ladder)
	_check(not ladders.is_empty(), "no ladder in the depot")
	var i := 0
	for l: Node3D in ladders:
		i += 1
		var rows := []
		for top: bool in [false, true]:
			var from: Vector3 = l.exit if top else l.base - l.face * 1.2
			# only from where the game would offer it: step closer until "[E]" shows (behind some ladders there is a hole)
			var at: Vector3 = Vector3(l.base.x, l.top_y + 0.5 if top else l.base.y + 1.2, l.base.z) + l.face * 0.35
			for back: float in [1.2, 0.9, 0.6, 0.3, 0.0]:
				await _stand(from if top else l.base - l.face * back)
				await _aim(at)
				if p.get("aimed") != null and String(p.get("aimed").prompt_text).ends_with("po drabinie"):
					break
			var on := [0.0, 0.0]
			var seen := _cam().global_position
			var facing := -_cam().global_basis.z
			p.call("start_climb", l)
			await _watch(60, on, seen, facing)
			var off := [0.0, 0.0]
			_key(KEY_S if top else KEY_W, true)
			for t in 1200:
				await _watch(1, off)
				if not p.get("ladder_active"):
					_release()   # or your own steps would be counted as a jump
					break
			_release()
			await _watch(40, off)
			_check(not p.get("ladder_active"), "ladder %d: never got off" % i)
			rows.append("%s on %.1f cm %.1f deg, off %.1f cm %.1f deg" % ["from the top:" if top else "from below:", on[0] * 100.0, on[1], off[0] * 100.0, off[1]])
			for w: Array in [on, off]:
				_check(w[0] < 0.06 and w[1] < 3.0, "ladder %d jumps %.1f cm, %.1f deg" % [i, w[0] * 100.0, w[1]])
		print("LADDER %d at %s: %s" % [i, (l.base as Vector3).snapped(Vector3.ONE * 0.1), "; ".join(rows)])
	_world.free()
	await _long_mount()

# A ladder nobody has built yet: got on from 2 m off the climbing line, so that a future one cannot break the rule.
func _long_mount() -> void:
	await _flat_world()
	var l: Node3D = Ladder.make(_world, Vector3(0, 0, -5), 4.0, Vector3(0, 0, -1), Vector3(0, 4, -6.5))
	await _stand(Vector3(0, 0, -3))
	var on := [0.0, 0.0]
	var seen := _cam().global_position
	var facing := -_cam().global_basis.z
	p.call("start_climb", l)
	await _watch(70, on, seen, facing)
	print("LADDER from 2 m: %.1f cm, %.1f deg at most in a frame" % [on[0] * 100.0, on[1]])
	_check(on[0] < 0.06 and on[1] < 3.0, "a 2 m mount jumps %.1f cm" % (on[0] * 100.0))
	_check(_cam().global_position.distance_to(Vector3(0, 1.7, -5)) < 0.05, "a 2 m mount never arrived")

# ---- 2. the E buffer ----

# Walks up to a thing; E goes down `early` ticks before the tick the prompt first shows (-1: never). Returns that tick.
func _walk_up(it: InteractableScript, press_at: int, hold := false) -> int:
	await _stand(Vector3(0, 0, 0))
	_key(KEY_W, true)
	var shows := -1
	for t in 200:
		if t == press_at:
			_key(KEY_E, true)
		if t == press_at + 2 and not hold:
			_key(KEY_E, false)
		await _tick()
		if shows < 0 and p.get("aimed") == it:
			shows = t
		if shows >= 0 and t > shows + 20:
			break
	_release()
	return shows

func _buffer() -> void:
	await _flat_world()
	var it := _thing(Vector3(0, 1.7, -4.0), Vector3(0.4, 0.4, 0.4))
	var shows := await _walk_up(it, -1)
	var rows := []
	for early: int in [2, 5, 9, 12]:
		var before := _uses(it)
		await _walk_up(it, shows - early)
		rows.append("%d ticks early: %d" % [early, _uses(it) - before])
		_check(_uses(it) - before == (1 if early <= 9 else 0), "E %d ticks early used %d times" % [early, _uses(it) - before])
	var was := _uses(it)
	await _walk_up(it, shows - 5, true)
	_check(_uses(it) - was == 1, "a held E used %d times" % (_uses(it) - was))
	print("BUFFER uses: ", ", ".join(rows), ", held: %d" % (_uses(it) - was))

# ---- 3. reach ----

# The farthest a standing player can be (metres on the ground) and still have the prompt.
func _farthest(it: InteractableScript, look: Vector3) -> float:
	var d := 3.5
	while d > 0.3:
		p.global_position = Vector3(0, 0, d)
		p.velocity = Vector3.ZERO
		await _aim(look)
		if p.get("aimed") == it:
			return d
		d -= 0.05
	return 0.0

func _reach() -> void:
	await _flat_world()
	var got := {}
	for row: Array in [["floor", Vector3.ZERO, Vector3(0.6, 0.4, 0.6), Vector3(0, 0.15, 0)], ["table", Vector3(0, 0.8, 0), Vector3(0.6, 0.4, 0.6), Vector3(0, 0.15, 0)],
			["door", Vector3.ZERO, Vector3(1.0, 2.1, 0.1), Vector3(0, 1.05, 0)]]:
		var it := _thing(row[1], row[2], row[3])
		got[row[0]] = await _farthest(it, (row[1] as Vector3) + (row[3] as Vector3) * (Vector3.ONE if row[0] != "door" else Vector3(1, 0.3, 1)))
		if row[0] == "floor":
			var wall := _box(Vector3(0, 0.6, 0.8), Vector3(2, 1.2, 0.1))   # a low wall between: still hidden
			p.global_position = Vector3(0, 0, 1.7)
			await _aim(Vector3(0, 0.15, 0))
			_check(p.get("aimed") == null, "picked up through cover")
			wall.free()
		it.free()
		await _tick(2)
	print("REACH ground metres: floor %.2f, table %.2f, door (low on it) %.2f" % [got["floor"], got["table"], got["door"]])
	_check(got["floor"] >= 1.8, "floor reach %.2f: a standing player should pick up from 1.8 m" % got["floor"])
	_check(got["door"] < 2.0, "door reach grew: %.2f" % got["door"])

# ---- 5. lean ----

func _lean() -> void:
	await _flat_world()
	for profile: String in ["classic", "thief"]:
		Engine.set_meta("move_profile", profile)
		p.free()
		p = (load("res://scenes/player.tscn") as PackedScene).instantiate()
		_world.add_child(p)
		await _stand(Vector3.ZERO)
		var x0 := _cam().global_position.x
		var prev := x0
		var steps := []
		var t90 := -1
		_key(KEY_ALT, true)
		_key(KEY_D, true)
		for t in 40:
			await _tick()
			var x := _cam().global_position.x
			if (not steps.is_empty() or x - prev > 0.001) and steps.size() < 5:
				steps.append(snappedf((x - prev) * 100.0, 0.1))
			if t90 < 0 and x - x0 >= 0.63:
				t90 = t + 1
			prev = x
		_release()
		print("LEAN %s: first 5 ticks %s cm, 90 %% after %d ticks" % [profile, steps, t90])
		_check(steps[0] < 6.0, "lean %s starts with %.1f cm" % [profile, steps[0]])
	Engine.set_meta("move_profile", "thief")

# ---- 8. crouched at an edge ----

# Crouch-walks from the middle of a 4 x 4 platform, 1 m up, at `deg` from straight at its -z edge for `ticks`.
func _at_edge(deg: float, ticks: int, then := KEY_NONE) -> Array:
	await _stand(Vector3(30, 1.0, 0), deg_to_rad(deg))
	_key(KEY_CTRL, true)
	await _tick(20)
	_key(KEY_W, true)
	var fell := -1
	var still := 0
	for t in ticks:
		await _tick()
		if _speed() < 0.05 and still == 0:
			still = t
		if p.global_position.y < 0.9:
			fell = t
			break
	if then != KEY_NONE:
		_key(then, true)
		await _tick(3)
		_key(then, false)
		await _tick(60)
	var out := [fell, still, p.global_position]
	_release()
	return out

func _edge() -> void:
	await _flat_world()
	_box(Vector3(30, 0.5, 0), Vector3(4, 1, 4))
	for deg: float in [0.0, 20.0, -35.0, 50.0, -65.0]:
		# under edgeHold at the edge for the straight ones; the slanted ones slide
		var r: Array = await _at_edge(deg, 60 if absf(deg) < 45.0 else 45)
		print("EDGE %4.0f deg: %s at %s" % [deg, "stays" if r[0] < 0 else "FELL", (r[2] as Vector3).snapped(Vector3.ONE * 0.01)])
		_check(r[0] < 0, "fell at %.0f deg" % deg)
	var hold: Array = await _at_edge(0.0, 200)
	print("EDGE hold: down after %d ticks, stopped from tick %d" % [hold[0], hold[1]])
	_check(hold[0] > 0 and hold[0] - hold[1] >= 36, "holding: fell %d, stopped %d" % [hold[0], hold[1]])
	var jump: Array = await _at_edge(0.0, 45, KEY_SPACE)
	_key(KEY_W, false)
	await _stand(Vector3(30, 1.0, -1.9))
	_key(KEY_CTRL, true)
	await _tick(10)
	_key(KEY_W, true)
	_key(KEY_SPACE, true)
	await _tick(3)
	_key(KEY_SPACE, false)
	await _tick(60)
	print("EDGE jump: feet at %.2f (were %.2f)" % [p.global_position.y, (jump[2] as Vector3).y])
	_check(p.global_position.y < 0.1, "a jump does not get off the edge")
	await _stand(Vector3(30, 1.0, -1.7))
	_key(KEY_W, true)
	await _tick(40)
	_check(p.global_position.y < 0.1, "standing up does not let you off")
	# stairs down (0.25 m treads) and a 0.3 m kerb
	for i in 6:
		_box(Vector3(50, 1.375 - i * 0.25, -i * 0.4), Vector3(3, 0.25, 0.4))
	_box(Vector3(70, 0.15, 0), Vector3(3, 0.3, 3))
	for row: Array in [["stairs", Vector3(50, 1.5, 0.0), -2.6], ["kerb", Vector3(70, 0.3, 0.0), -2.0]]:
		await _stand(row[1])
		_key(KEY_CTRL, true)
		await _tick(10)
		_key(KEY_W, true)
		var stopped := 0
		for t in 90:
			await _tick()
			if t > 5 and _speed() < 0.5:
				stopped += 1
		print("EDGE %s: z %.2f, feet %.2f, ticks stopped %d" % [row[0], p.global_position.z, p.global_position.y, stopped])
		_check(p.global_position.z < float(row[2]) + 0.4 and p.global_position.y < 0.2 and stopped == 0, "%s stops a crouched player" % row[0])
		_release()
	_world.free()
	await _scene("res://scenes/places/depot6.tscn")
	for n: Node in get_nodes_in_group("guard"):
		n.process_mode = Node.PROCESS_MODE_DISABLED
	# the walkway at the top of the depot's ladders, where the audit came down from
	var tried := 0
	for l: Node in _world.find_children("*", "Node3D", true, false):
		if not l is Ladder:
			continue
		if tried >= 6 or not is_instance_valid(p):
			break
		var top: Vector3 = l.get("exit")
		for i in 8:
			await _stand(top, TAU * i / 8)
			if p.global_position.y < top.y - 0.3:
				continue
			_key(KEY_W, true)
			await _tick(70)
			var open: bool = p.global_position.y < top.y - 0.8
			_release()
			if not open:
				continue
			tried += 1
			await _stand(top, TAU * i / 8)
			_key(KEY_CTRL, true)
			await _tick(20)
			_key(KEY_W, true)
			await _tick(30)
			var y := p.global_position.y
			_release()
			print("EDGE depot walkway %s, heading %d: standing falls, crouched feet %.2f (top %.2f)" % [top.snapped(Vector3.ONE * 0.1), i * 45, y, top.y])
			_check(y > top.y - 0.6, "fell off the depot walkway crouched")
	_check(tried > 0, "found no open edge in the depot to try")

# ---- 9. the load ----

func _load() -> void:
	await _flat_world()
	var rows := {}
	for bag: Array in [["empty", []], ["half", ["scrap_radiator"]], ["full", ["scrap_radiator", "scrap_radiator"]]]:
		for gait: Array in [["walk", [KEY_W]], ["run", [KEY_W, KEY_SHIFT]], ["crouch", [KEY_W, KEY_CTRL]]]:
			await _stand(Vector3.ZERO)
			await _tick(400)   # breath back
			_gs.state["bag"] = bag[1]
			for k: Key in gait[1]:
				_key(k, true)
			await _tick(45)
			var st: Node = p.get("stealth")
			rows[bag[0] + gait[0]] = [_speed(), st.get("move"), snappedf(st.get("noise"), 0.01), _gs.bag_weight()]
			_release()
	for gait: String in ["walk", "run", "crouch"]:
		var e: Array = rows["empty" + gait]
		var h: Array = rows["half" + gait]
		var f: Array = rows["full" + gait]
		print("LOAD %s: empty %.2f, %.0f kg %.2f, %.0f kg %.2f m/s; noise %s %s -> %s %s" % [gait, e[0], h[3], h[0], f[3], f[0], e[1], e[2], f[1], f[2]])
		var k := 1.0 if gait == "crouch" else 1.0 - 0.15 * minf(1.0, f[3] / 20.0)
		_check(absf(f[0] - e[0] * k) < 0.03, "%s with a full bag is %.2f" % [gait, f[0]])
		_check(e[1] == f[1] and absf(e[2] - f[2]) < 0.011, "%s noise changed with the bag" % gait)
	var fast: float = rows["fullrun"][0]
	print("LOAD chase margins (your sprint empty -> full): Suchar 5.4: %+.2f -> %+.2f; Kaban 4.6: %+.2f -> %+.2f; dog 6.6: %+.2f -> %+.2f" % [
		rows["emptyrun"][0] - 5.4, fast - 5.4, rows["emptyrun"][0] - 4.6, fast - 4.6, rows["emptyrun"][0] - 6.6, fast - 6.6])
	_check(fast > 5.4, "a full bag makes the sprint slower than the fast guard")

# ---- 6. the hut ----

func _map() -> void:
	await _scene("res://scenes/places/plots.tscn")
	var board := _world.get_node("MapBoard") as Node3D
	var phone := _world.get_node("Phone")
	var hut := _world.get_node("Guardhouse") as Node3D
	var cfg: Dictionary = GameData.load_data("plots/guardhouse")
	var mid := (float(cfg["door"]["x"][0]) + float(cfg["door"]["x"][1])) * 0.5
	var far := {"map": -9.0, "phone": -9.0}
	var z := 3.2
	while z > -0.2:
		await _stand(hut.to_global(Vector3(mid, 0.05, z)))
		await _aim(board.global_position)
		if far["map"] < -8.0 and board.call("can_use"):
			far["map"] = z
		await _aim(phone.global_transform * (phone.get("phone_centre") as Vector3))
		var a: Variant = p.get("aimed")
		if far["phone"] < -8.0 and a != null and a.prompt_text == "Zadzwoń":
			far["phone"] = z
		z -= 0.1
	var front := float(cfg["size"][1]) * 0.5
	print("MAP usable from z %.1f (map), %.1f (phone); the front wall is at %.2f, hut frame; %.2f m and %.2f m from the things on the ground" % [
		far["map"], far["phone"], front, Vector2(mid - cfg["map"]["at"][0], far["map"] - cfg["map"]["at"][2]).length(), Vector2(mid - cfg["phone"]["at"][0], far["phone"] - cfg["phone"]["at"][2]).length()])
	_check(far["map"] >= front - 0.1, "the map is not usable from the doorway")
	_check(far["phone"] >= front - 0.4, "the telephone is not usable from the doorway")
	for at: Vector3 in [Vector3(0.1, 0, -2.1), Vector3(1.9, 0, -1.2), Vector3(-1.8, 0, -1.0), Vector3(1.6, 0, 1.9)]:
		await _stand(hut.to_global(at))
		await _aim(board.global_position)
		_check(not board.call("can_use"), "the map opens through the wall from %s" % at)

# ---- 10. the heap ----

func _heap() -> void:
	var cfg: Dictionary = GameData.load_data("plots/elevator")
	var at := Vector2(cfg["at"][0], cfg["at"][1])
	var heap: Dictionary = (cfg["bodies"] as Array).filter(func(b: Dictionary) -> bool: return b["name"] == "Heap")[0]
	var board := at + Vector2(cfg["station"]["at"][0], cfg["station"]["at"][2])
	var mid := at + Vector2(heap["at"][0], heap["at"][2])
	var half := Vector2(heap["box"][0], heap["box"][2]) * 0.5
	for from: Array in [["the wake spot", Vector2(9.83, 14.82)], ["the gate path", Vector2(2.0, 21.8)], ["the side path's end", Vector2(5.4, 0.2)]]:
		var gap := 99.0
		for i in 2001:
			var q: Vector2 = (from[1] as Vector2).lerp(board, i / 2000.0)
			var local := (q - mid).rotated(deg_to_rad(float(heap["ry"])))
			gap = minf(gap, (local.abs() - half).max(Vector2.ZERO).length())
		print("HEAP clear of the straight line from %s to the board by %.2f m" % [from[0], gap])
		_check(gap >= 1.0, "the heap is %.2f m from the way from %s" % [gap, from[0]])

# ---- 4. the prompt ----

func _prompt() -> void:
	await _flat_world()
	var hud: CanvasLayer = p.get_node("InteractHud")
	var label: Label = hud.get("_label")
	for win: Vector2i in [Vector2i(1280, 720), Vector2i(1920, 1080)]:
		root.size = win
		await _tick(3)
		var unit := float(root.size.x) / (hud.get("pic") as Vector2i).x
		var line := 0.0
		for t: String in ["Zdejmij izolację (wolno, ale miedź błyszcząca)", "Rozbierz elektronikę (lutownica i śrubokręt)"]:
			hud.call("_write", "[E] " + t)
			line = maxf(line, label.size.x * label.scale.x * unit)
			_check(label.position.x >= 0.0 and label.position.x + label.size.x * label.scale.x <= (hud.get("pic") as Vector2i).x, "a prompt leaves the screen at %s" % win)
		var high := label.get_theme_font("font").get_height(label.get_theme_font_size("font_size")) * unit
		print("PROMPT %dx%d: line %.0f px high (were %.0f), longest %.0f of %d px" % [root.size.x, root.size.y, high * label.scale.y, high, line, root.size.x])
		_check(label.scale.x > 1.2 and line < root.size.x, "prompt not bigger or too wide at %s" % win)

# ---- 7. bought things ----

func _shop() -> void:
	var panel: Node = (load("res://scripts/shop_panel.gd") as GDScript).new()
	root.add_child(panel)
	await _tick(2)
	_gs.state["money"] = 100000
	var id: String = load("res://scripts/shop_logic.gd").call("ids")[0]
	panel.call("buy", id)
	print("SHOP: ", panel.get("note"))
	_check(String(panel.get("note")).ends_with("Leży w szafie."), "no word of the wardrobe: %s" % panel.get("note"))
	panel.free()
