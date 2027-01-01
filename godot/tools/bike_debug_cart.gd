# Debug rides of the bike WITH the scrap cart on the hook, on the allotments (#1179): does the pair stop, pass through, shake.
#   godot --headless --path godot --fixed-fps 60 -s res://tools/bike_debug_cart.gd -- targets [full]   every solid thing, four sides
#   godot --headless --path godot --fixed-fps 144 -s res://tools/bike_debug_cart.gd -- free <csv> [full] a free ride, logged every drawn frame
#   godot --headless --path godot --fixed-fps 60 -s res://tools/bike_debug_cart.gd -- free_after_block [full] [only=<part of a name>]
#       the `targets` rides again; after each one that ended blocked: S for 1.5 s, W + left 2 s, W + right 2 s. How many
#       pairs never got 0.3 m away from where they blocked (#1185: there must be none).
#   (window) ... --write-movie x.avi --fixed-fps 30 -s res://tools/bike_debug_cart.gd -- movie
# The person's save is not written.
extends SceneTree

const Cart := preload("res://scripts/scrap_cart.gd")
const PARK := Vector3(1.8, 0.02, 19.2)

var scene: Node
var player: CharacterBody3D
var bike: Node
var cart: CharacterBody3D
var tow: RefCounted

func _initialize() -> void:
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	_run()

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame

func _keys_up() -> void:
	for a in ["move_forward", "move_back", "move_left", "move_right", "sprint"]:
		Input.action_release(a)

# The bike at `at` looking along yaw, the cart straight behind it. False when the cart has no room there.
func _put(at: Vector3, yaw: float) -> bool:
	_keys_up()
	for k in ["speed", "steer", "yaw_rate", "lean"]:
		bike.set(k, 0.0)
	player.velocity = Vector3.ZERO
	player.global_position = at
	player.rotation.y = yaw
	var ahead := Vector3(-sin(yaw), 0.0, -cos(yaw))
	var hook: Vector3 = tow.call("hitch_point")
	var pose: Array = tow.call("_pose", hook, ahead)
	var ok: Variant = tow.call("_valid", player, pose[0], pose[1])
	if ok == null:
		return false
	cart.global_position = ok
	cart.rotation.y = pose[1]
	return true

func _box_of(co: CollisionObject3D) -> Variant:
	var box := AABB()
	var first := true
	for s in co.find_children("*", "CollisionShape3D", true, false):
		var cs := s as CollisionShape3D
		if cs.shape == null or cs.disabled:
			continue
		var a: AABB = cs.global_transform * cs.shape.get_debug_mesh().get_aabb()
		box = a if first else box.merge(a)
		first = false
	return null if first else box

func _run() -> void:
	var args := OS.get_cmdline_user_args()
	var gs := root.get_node("GameState")
	gs.save_path = "user://dbg_save.json"
	gs.state["minutes"] = 1320.0
	gs.state["cart_repaired"] = true
	await process_frame
	scene = (load("res://scenes/places/plots.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	player = scene.get_node("Player") as CharacterBody3D
	player.set_process_input(false)
	await _ticks(30)
	bike = scene.get_node("BikeRide")
	cart = scene.get_tree().get_first_node_in_group("scrap_cart") as CharacterBody3D
	# The real path: ride to the main path, get off, take the cart, hook it on, get on.
	var ok: bool = bike.call("mount", player)
	player.global_position = PARK
	player.rotation.y = 0.0
	await _ticks(5)
	ok = ok and bike.call("dismount")
	player.global_position = cart.call("handle_spot")
	ok = ok and cart.call("grab", player) and bike.call("hitch", cart, player) and bike.call("mount", player)
	if not ok:
		print("DBG FAIL: could not hitch and get on: %s / %s" % [bike.get("last_note"), cart.get("last_note")])
		quit(1)
		return
	tow = bike.get("tow")
	if "full" in args:
		var items: Dictionary = (preload("res://scripts/game_data.gd").load_data("items") as Dictionary)["ITEMS"]
		for round in 40:
			for id: String in items:
				if float(items[id].get("weightKg", 0.0)) >= 1.0 and bool(cart.call("has_room", id)):
					(cart.get("load_ids") as Array).append(id)
		cart.call("_changed")
	print("DBG hitched: load %.1f kg of %.0f, share of speed %.2f" % [cart.call("load_kg"), cart.call("capacity"), tow.call("speed_share")])
	bike.set("head_yaw", 0.0)
	await _ticks(10)
	if args[0] == "targets" or args[0] == "free_after_block":
		_escape = args[0] == "free_after_block"
		for a in args:
			if a.begins_with("only="):
				_only = a.substr(5)
		await _targets()
		if _escape:
			print("DBG FREE AFTER BLOCK: %d rides ended blocked | ended within 2 m of there after S 1.5 s, W + left 2 s, W + right 2 s: %d | stayed within 0.3 m: %d | S alone moved less than 0.3 m: %d | ticks with the cart's box not free: %d | worst fold %.1f deg" % [
					_escapes["blocked"], _escapes["near"], _escapes["stuck"], _escapes["s_short"], _escapes["cart_in"], _escapes["fold"]])
	elif args[0] == "reverse":
		await _reverse()
	elif args[0] == "free":
		await _free(args[1])
	else:
		await _movie()
	quit(0)

var _worst := {"gap": 0.0, "fold": 0.0, "dy": 0.0, "cart_in": 0, "shake": 0.0, "knocks": 0, "runs": 0, "stuck_runs": 0, "creep": 0.0}

var _escape := false
var _only := ""
var _escapes := {"blocked": 0, "stuck": 0, "s_short": 0, "cart_in": 0, "fold": 0.0, "near": 0}

# After a ride that ended blocked: what a rider would try. Returns [metres S alone moved it, the furthest it got].
func _get_free(label: String) -> void:
	var from := player.global_position
	var far := 0.0
	var by_s := 0.0
	for step: Array in [[["move_back"], 90], [["move_forward", "move_left"], 120], [["move_forward", "move_right"], 120]]:
		_keys_up()
		for k: String in step[0]:
			Input.action_press(k)
		for t in int(step[1]):
			await physics_frame
			far = maxf(far, Vector2(player.global_position.x - from.x, player.global_position.z - from.z).length())
			if not cart.call("_clear", player, cart.global_position, cart.rotation.y):
				_escapes["cart_in"] += 1
			_escapes["fold"] = maxf(_escapes["fold"], rad_to_deg(float(tow.get("angle"))))
		if step[0] == ["move_back"]:
			by_s = far
	_keys_up()
	_escapes["blocked"] += 1
	_escapes["stuck"] += int(far < 0.3)
	_escapes["s_short"] += int(by_s < 0.3)
	var off := Vector2(player.global_position.x - from.x, player.global_position.z - from.z).length()
	_escapes["near"] += int(off < 2.0)
	var met: Variant = (bike.get("ground") as RefCounted).get("met")
	print("FREE|%s|S 1.5 s moved it %.2f m|furthest after W + left, W + right %.2f m|ends %.2f m from where it blocked|%s|%s|bike last met %s" % [label, by_s, far, off,
			"STUCK" if far < 0.3 else ("S short" if by_s < 0.3 else "free"), "NEAR" if off < 2.0 else "2 m away", (met as Node).name if met is Node else "-"])

func _targets() -> void:
	for b in scene.find_children("*", "CollisionObject3D", true, false):
		var co := b as CollisionObject3D
		if _only != "" and not String(scene.get_path_to(co)).contains(_only):
			continue
		if co == player or co == cart or (co.collision_layer & player.collision_mask) == 0 or co is Area3D or cart.is_ancestor_of(co):
			continue
		var got: Variant = _box_of(co)
		if got == null:
			continue
		var box: AABB = got
		if box.position.y > 1.5 or box.size.x > 30.0 or box.size.z > 30.0:
			continue
		var mid := box.get_center()
		for d: Vector3 in [Vector3.RIGHT, Vector3.LEFT, Vector3.BACK, Vector3.FORWARD]:
			var half := absf(d.x) * box.size.x * 0.5 + absf(d.z) * box.size.z * 0.5
			# Head-on, and offset to the side so that the bike passes and only the cart's corner meets the thing.
			for off: float in [0.0, 0.55]:
				var side := d.cross(Vector3.UP) * (off + (absf(d.z) * box.size.x * 0.5 + absf(d.x) * box.size.z * 0.5 if off > 0.0 else 0.0))
				await _one(String(scene.get_path_to(co)), box, Vector3(mid.x, 0.05, mid.z) + d * (half + 5.0) + side, -d, off)
	print("DBG CART TARGETS: %d runs | worst handle-hook gap %.4f m | worst fold %.1f deg | worst bike dy/tick %.3f m | ticks with the cart's box not free %d | most moved in a blocked second %.3f m | most knocks in one run %d | runs that ended blocked %d | most crept while blocked %.3f m" % [
		_worst["runs"], _worst["gap"], _worst["fold"], _worst["dy"], _worst["cart_in"], _worst["shake"], _worst["knocks"], _worst["stuck_runs"], _worst["creep"]])
	print("DBG CART TARGETS: of the runs that ended blocked, with only the cart blocked (the bike met no wall): %d" % _only_cart)

func _one(label: String, _box: AABB, start: Vector3, dir: Vector3, off: float) -> void:
	if not _put(start, atan2(-dir.x, -dir.z)):
		return
	await _ticks(3)
	if player.test_move(player.global_transform, Vector3(0.0, 0.0, 0.0001)) or absf(player.global_position.y) > 0.3:
		return
	await _ticks(15)
	if player.global_position.distance_to(start) > 0.2:
		return
	Input.action_press("move_forward")
	var refused_at: int = tow.get("refused")
	_walls_seen = int((bike.get("ground") as RefCounted).get("wall_ticks"))
	var top := 0.0
	var gap := 0.0
	var fold := 0.0
	var dy := 0.0
	var cart_in := 0
	var knocks := 0
	var was_refused := refused_at
	var prev := player.global_position
	var prev_cart := cart.global_position
	var tail := 0.0
	var tail_cart := 0.0
	var first_block := -1
	var wall := ""
	for t in 360:
		await physics_frame
		var p := player.global_position
		top = maxf(top, float(bike.get("speed")))
		gap = maxf(gap, Vector2((cart.call("handle_spot") as Vector3).x - (tow.call("hitch_point") as Vector3).x, (cart.call("handle_spot") as Vector3).z - (tow.call("hitch_point") as Vector3).z).length())
		fold = maxf(fold, rad_to_deg(float(tow.get("angle"))))
		dy = maxf(dy, absf(p.y - prev.y))
		if not cart.call("_clear", player, cart.global_position, cart.rotation.y):
			cart_in += 1
		var now_refused: int = tow.get("refused")
		if now_refused > was_refused:
			if first_block < 0:
				first_block = t
			if now_refused - was_refused >= 1 and float(bike.get("speed")) == 0.0 and Vector2(p.x - prev.x, p.z - prev.z).length() < 0.0001:
				pass
		# a knock = a tick refused right after a tick that moved (stop, roll on, stop again = ramming in a loop)
		if now_refused > was_refused and Vector2(prev.x - _before.x, prev.z - _before.z).length() > 0.0005:
			knocks += 1
		was_refused = now_refused
		# (since #1183 a wall the bike meets is dealt with before move_and_slide: bike_ground.gd counts it and names it)
		var ground := bike.get("ground") as RefCounted
		if int(ground.get("wall_ticks")) > _walls_seen:
			_walls_seen = int(ground.get("wall_ticks"))
			wall = String((ground.get("met") as Node).name) if ground.get("met") is Node else "?"
		if t >= 300:
			tail += Vector2(p.x - prev.x, p.z - prev.z).length()
			tail_cart += Vector2(cart.global_position.x - prev_cart.x, cart.global_position.z - prev_cart.z).length()
		_before = prev
		prev = p
		prev_cart = cart.global_position
	Input.action_release("move_forward")
	var refused: int = int(tow.get("refused")) - refused_at
	var blocked := refused > 30 and tail < 0.5
	_worst["runs"] += 1
	_worst["gap"] = maxf(_worst["gap"], gap)
	_worst["fold"] = maxf(_worst["fold"], fold)
	_worst["dy"] = maxf(_worst["dy"], dy)
	_worst["cart_in"] += cart_in
	_worst["knocks"] = maxi(_worst["knocks"], knocks)
	if blocked:
		_worst["stuck_runs"] += 1
		_only_cart += int(wall == "")
		_worst["shake"] = maxf(_worst["shake"], maxf(tail, tail_cart))
		_worst["creep"] = maxf(_worst["creep"], tail)
	var went := Vector2(player.global_position.x - start.x, player.global_position.z - start.z).length()
	print("RUN|%s|dir %d %d off %.2f|went %.2f|top %.2f|refused %d first@%d|knocks %d|gap %.4f|fold %.1f|dy %.3f|cart_in %d|tail bike %.3f cart %.3f|wall %s" % [
		label, int(dir.x), int(dir.z), off, went, top, refused, first_block, knocks, gap, fold, dy, cart_in, tail, tail_cart, wall])
	if _escape and blocked:
		await _get_free("%s dir %d %d off %.2f" % [label, int(dir.x), int(dir.z), off])
var _before := Vector3.ZERO
var _walls_seen := 0
var _only_cart := 0   # runs that ended blocked in which the bike itself met no wall: only the cart held the pair

# A free ride with the cart: straight, slalom, both circles, reversing. Every drawn frame: the eyes, the bike's model, the cart.
var _log: FileAccess
var _phase := ""
func _free(csv: String) -> void:
	_log = FileAccess.open(csv, FileAccess.WRITE)
	_log.store_line("frame,tick,phase,cx,cy,cz,cyaw,croll,bx,bz,byaw,kx,ky,kz,kyaw,lx,ly,lz,speed,fold,refused,gap")
	var probe := Probe.new()
	probe.process_priority = 10000
	probe.tick = _frame
	root.add_child(probe)
	var gate := Vector3(1.9, 0.02, 19.0)
	var plan := [["straight", 480, ["move_forward"]], ["slalom", 70, ["move_forward", "move_left"]], ["slalom", 140, ["move_forward", "move_right"]],
		["slalom", 140, ["move_forward", "move_left"]], ["slalom", 70, ["move_forward", "move_right"]], ["brake", 150, ["move_back"]],
		["circle_left", 600, ["move_forward", "move_left"]], ["circle_right", 600, ["move_forward", "move_right"]],
		["reverse", 30, []], ["reverse", 240, ["move_back"]], ["reverse_turn", 240, ["move_back", "move_left"]], ["out_again", 240, ["move_forward"]]]
	_put(gate, 0.0)
	for step: Array in plan:
		_keys_up()
		if _phase != step[0] and step[0] in ["circle_left", "circle_right", "reverse"]:
			_put(Vector3(-4.0, 0.02, 6.0) if step[0] != "reverse" else gate, 0.0)
		_phase = step[0]
		for k: String in step[2]:
			Input.action_press(k)
		await _ticks(int(step[1]))
	_keys_up()
	_log.close()

var _n := 0
func _frame() -> void:
	var cam := root.get_viewport().get_camera_3d()
	var c := cam.global_transform
	var e := c.basis.get_euler(EULER_ORDER_YXZ)
	var p := player.global_position
	var k := (cart.get("_look") as Node3D).global_transform   # the cart as DRAWN (bike_tow_view.gd), not its body, which only moves on ticks
	var link := tow.get("link") as Node3D
	var l := link.global_position if is_instance_valid(link) else Vector3.ZERO
	var h: Vector3 = cart.call("handle_spot")
	var hook: Vector3 = tow.call("hitch_point")
	_log.store_line("%d,%d,%s,%.5f,%.5f,%.5f,%.5f,%.5f,%.4f,%.4f,%.5f,%.5f,%.5f,%.5f,%.5f,%.5f,%.5f,%.5f,%.4f,%.3f,%d,%.4f" % [_n, Engine.get_physics_frames(), _phase,
		c.origin.x, c.origin.y, c.origin.z, e.y, e.z, p.x, p.z, player.rotation.y, k.origin.x, k.origin.y, k.origin.z, k.basis.get_euler().y, l.x, l.y, l.z,
		float(bike.get("speed")), rad_to_deg(float(tow.get("angle"))), int(tow.get("refused")), Vector2(h.x - hook.x, h.z - hook.z).length()])
	_n += 1

class Probe extends Node:
	var tick: Callable
	func _process(_d: float) -> void:
		tick.call()

func _at(path: String, d: Vector3, side := 0.0) -> bool:
	var box: AABB = _box_of(scene.get_node(path) as CollisionObject3D)
	var mid := box.get_center()
	var half := absf(d.x) * box.size.x * 0.5 + absf(d.z) * box.size.z * 0.5
	var across := d.cross(Vector3.UP) * (side + (absf(d.z) * box.size.x * 0.5 + absf(d.x) * box.size.z * 0.5 if side > 0.0 else 0.0))
	return _put(Vector3(mid.x, 0.05, mid.z) - d * (half + 5.0) + across, atan2(-d.x, -d.z))

func _movie() -> void:
	var layer := CanvasLayer.new()
	layer.layer = 60
	root.add_child(layer)
	var label := Label.new()
	label.position = Vector2(24, 60)
	label.add_theme_font_size_override("font_size", 26)
	label.add_theme_color_override("font_outline_color", Color.BLACK)
	label.add_theme_constant_override("outline_size", 8)
	layer.add_child(label)
	bike.set("pitch", deg_to_rad(-8.0))
	await _ticks(270)
	var gate := Vector3(1.9, 0.02, 19.0)
	var chase := Camera3D.new()
	chase.fov = 55.0
	scene.add_child(chase)
	var own := root.get_viewport().get_camera_3d()
	var lamp := OmniLight3D.new()   # for the film only: the outside camera carries a weak lamp so the pair can be seen
	lamp.omni_range = 9.0
	lamp.light_energy = 1.6
	lamp.light_color = Color("#ffd98a")
	chase.add_child(lamp)
	# [title, head yaw deg, outside camera?, target or "", dir, side offset, steps]
	var shots := [
		["1. Z wozkiem: prosto i slalom (z siodelka)", 0.0, false, "", Vector3.ZERO, 0.0, [[300, ["move_forward"]], [70, ["move_forward", "move_left"]], [140, ["move_forward", "move_right"]], [140, ["move_forward", "move_left"]], [90, ["move_back"]]]],
		["2. Glowa odwrocona w lewo do oporu (110 st.)", 110.0, false, "", Vector3.ZERO, 0.0, [[200, ["move_forward"]], [150, ["move_forward", "move_left"]], [60, ["move_back"]]]],
		["2b. Glowa odwrocona w prawo do oporu", -110.0, false, "", Vector3.ZERO, 0.0, [[200, ["move_forward"]], [150, ["move_forward", "move_right"]], [60, ["move_back"]]]],
		["3. Z boku: prosto, potem ciasny zakret", 0.0, true, "", Vector3.ZERO, 0.0, [[240, ["move_forward"]], [300, ["move_forward", "move_left"]]]],
		["4. Z boku: wozek zahacza rogiem o przeszkode", 0.0, true, "Thing9_well", Vector3(0, 0, -1), 0.55, [[330, ["move_forward"]]]],
		["5. Z boku: cofanie z wozkiem", 0.0, true, "", Vector3.ZERO, 0.0, [[200, ["move_back"]], [200, ["move_back", "move_left"]], [150, ["move_forward"]]]],
		["6. Czolowo w plot z wozkiem (z siodelka)", 0.0, false, "Thing2_fence", Vector3(0, 0, -1), 0.0, [[280, ["move_forward"]]]],
	]
	for shot: Array in shots:
		label.text = shot[0]
		if shot[3] == "":
			_put(gate, 0.0)
		elif not _at(shot[3], shot[4], shot[5]):
			label.text += "  (brak miejsca na start)"
		bike.set("head_yaw", deg_to_rad(float(shot[1])))
		bike.set("pitch", deg_to_rad(-8.0 if is_zero_approx(float(shot[1])) else -28.0))
		(chase if shot[2] else own).make_current()
		player.call("show_arms", not shot[2])   # the first-person hands are drawn over every camera
		lamp.visible = shot[2]
		await _ticks(40)
		for step: Array in shot[6]:
			_keys_up()
			for k: String in step[1]:
				Input.action_press(k)
			for i in int(step[0]):
				await physics_frame
				if shot[2]:
					var hook: Vector3 = tow.call("hitch_point")
					var fwd: Vector3 = bike.call("ahead")
					var want := hook + fwd.cross(Vector3.UP) * 1.7 + Vector3.UP * 3.0 - fwd * 0.6   # high and close: over the fences
					chase.global_position = want if i == 0 else chase.global_position.lerp(want, 0.06)
					chase.look_at(hook + Vector3.UP * 0.3)
		_keys_up()
		await _ticks(30)
	print("DBG CART MOVIE OK")

# Backing up with the cart in the open, and getting out after the cart has caught on something.
func _reverse() -> void:
	for plan: Array in [["back straight", ["move_back"], 300], ["back with full left", ["move_back", "move_left"], 300], ["back, bar wiggled", ["move_back"], 300]]:
		_put(Vector3(-4.0, 0.02, 8.0), 0.0)
		await _ticks(20)
		var start := player.global_position
		var r0: int = tow.get("refused")
		for k: String in plan[1]:
			Input.action_press(k)
		var folds := []
		for t in int(plan[2]):
			await physics_frame
			if plan[0] == "back, bar wiggled":
				Input.action_release("move_left"); Input.action_release("move_right")
				Input.action_press("move_left" if (t / 40) % 2 == 0 else "move_right")
			if t % 50 == 49:
				folds.append("%.0f" % rad_to_deg(float(tow.get("angle"))))
		_keys_up()
		print("REV|%s|went back %.2f m in 5 s|fold every 50 ticks %s|refused %d|speed at end %.2f" % [plan[0], player.global_position.distance_to(start), ",".join(folds), int(tow.get("refused")) - r0, float(bike.get("speed"))])
	# caught: ride past the well so that the cart's corner catches, then try to get free with S and steering away
	if _at("Thing9_well", Vector3(0, 0, -1), 0.55):
		await _ticks(20)
		var r_before: int = tow.get("refused")
		var s_before: int = tow.get("scraped")
		var well := (_box_of(scene.get_node("Thing9_well") as CollisionObject3D) as AABB).get_center()
		Input.action_press("move_forward")
		for t in 360:   # until it is caught (a second of refused ticks) or well past
			await physics_frame
			if int(tow.get("refused")) - r_before > 60 or player.global_position.z < well.z - 4.0:
				break
		var r1: int = tow.get("refused")
		var stuck_at := player.global_position
		if r1 - r_before <= 60:
			_keys_up()
			var met: Variant = (bike.get("ground") as RefCounted).get("met")
			print("REV|the well does not catch the cart: swung past it in %d ticks, %d taken back; the pair is %.1f m beyond the well's middle at %.2f m/s%s" % [
					int(tow.get("scraped")) - s_before, r1 - r_before, well.z - player.global_position.z, float(bike.get("speed")),
					"" if float(bike.get("speed")) > 0.5 or not (met is Node) else ", the BIKE stopped at %s" % (met as Node).name])
			return
		print("REV|caught at the well: speed %.2f, refused in the approach %d, fold %.1f" % [float(bike.get("speed")), r1 - r_before, rad_to_deg(float(tow.get("angle")))])
		for way: Array in [["only W + steer away", [["move_forward", "move_left"], 240]], ["S 1.5 s, then W + steer away", [["move_back"], 90, ["move_forward", "move_left"], 300]]]:
			_keys_up()
			var seq: Array = way[1]
			for i in range(0, seq.size(), 2):
				_keys_up()
				for k: String in seq[i]:
					Input.action_press(k)
				await _ticks(int(seq[i + 1]))
			_keys_up()
			print("REV|%s: now %.2f m from where it caught, speed %.2f, refused +%d" % [way[0], player.global_position.distance_to(stuck_at), float(bike.get("speed")), int(tow.get("refused")) - r1])
