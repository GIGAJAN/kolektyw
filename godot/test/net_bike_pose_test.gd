# How a friend SITS on the folding bike (#1186), measured on the watcher's screen: a host rides, a guest watches, in one
# process (as net_bike_seat_test.gd). Feet on the pedals, fists on the grips, the name over his head, the bar turned
# with the turn, nothing of him inside the bike, his back leaning as the bike does, and the walking man untouched when he gets off. Where the pedals and
# the grips are is read from the bike's own model (folding_bike.gd patches) and its drawn parts, not from the pose's numbers.
#   godot --headless --path godot -s res://test/net_bike_pose_test.gd --fixed-fps 60
# Prints "NET BIKE POSE OK" (exit 0) or "NET BIKE POSE FAIL: <reason>" (exit 1).
extends SceneTree

const NetScript := preload("res://scripts/net.gd")
const GameStateScript := preload("res://scripts/save_state.gd")
const PlayerScene := preload("res://scenes/player.tscn")
const RideBike := preload("res://scripts/ride_bike.gd")
const Bike := preload("res://scripts/folding_bike.gd")
const RidePose := preload("res://scripts/npc/bum_ride_pose.gd")
const START := Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3.ZERO)

var _fails: Array[String] = []
var _world: Node3D
var _sides := []     # {net, bike, player}
var _pedals := {}    # side (+1 = the rider's right) -> the middle of the built pedal, the cranks not turned
var _grips := {}     # side -> the middle of the built grip, the bar straight
var _boxes := {}     # "body", "front", "cranks" -> [AABB of every short piece of every tube and sheet], as built

func _initialize() -> void:
	Input.use_accumulated_input = false
	_run.call_deferred()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _make(label: String) -> Node:
	var side := Node.new()
	side.name = label
	root.add_child(side)
	set_multiplayer(SceneMultiplayer.new(), NodePath("/root/" + label))
	var n: Node = NetScript.new()
	n.name = "Net"
	n.skip_upnp = true
	side.add_child(n)
	n.get_node("NetView").send_local = false
	var gs: Node = GameStateScript.new()
	gs.save_path = "user://save_bikepose_%s.json" % label
	n.state_sync.bind(gs)
	n.state_sync.autosave = false
	return n

func _until(cond: Callable, ms := 4000) -> bool:
	var end := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < end:
		if cond.call():
			return true
		await process_frame
	return cond.call()

func _ticks(n: int) -> void:
	for i in n:
		await process_frame

func _keys(held: Array) -> void:
	for a in ["move_forward", "move_back", "move_left", "move_right"]:
		if held.has(a):
			Input.action_press(a)
		else:
			Input.action_release(a)

# A bike of my own in the world, hooked to this room.
func _stand(net: Node) -> Node3D:
	var bike := RideBike.stand(_world, START)
	bike.set("net_bike", net.bike)
	return bike

func _side(net: Node, at: Vector3) -> Dictionary:
	var player := PlayerScene.instantiate() as CharacterBody3D
	player.position = at
	_world.add_child(player)
	player.remove_from_group("player")
	player.process_mode = Node.PROCESS_MODE_DISABLED
	for s: Dictionary in _sides:   # two computers' players never bump into each other's bodies
		if is_instance_valid(s["player"]):
			player.add_collision_exception_with(s["player"])
			(s["player"] as CharacterBody3D).add_collision_exception_with(player)
	return {"net": net, "bike": _stand(net), "player": player}

# Only this side's player is "the player": his poses go out, the keys move him and nobody else.
func _drive(side: Variant) -> void:
	for s: Dictionary in _sides:
		var me: bool = side != null and s == side
		(s["net"] as Node).get_node("NetView").send_local = me
		var p := s["player"] as CharacterBody3D
		p.process_mode = Node.PROCESS_MODE_INHERIT if me else Node.PROCESS_MODE_DISABLED
		if me:
			p.add_to_group("player")
		else:
			p.remove_from_group("player")

func _avatar(net: Node, id: int) -> NetAvatar:
	return net.get_node("NetView").avatars.get(id) as NetAvatar

func _soft(figure: NetAvatar) -> void:
	if figure != null:
		(figure.get("_body") as CollisionObject3D).collision_layer = 0   # in one process it stands in the rider's own world: not solid here

func _flat(v: Vector3) -> Vector2:
	return Vector2(v.x, v.z)

func _look(side: Dictionary) -> Node3D:
	return side["bike"].get("look") as Node3D

# ---- the bike's model ----

func _middle(q: Dictionary) -> Vector3:   # halfway between the first and the last ring
	var a := Vector3.ZERO
	var p: Array = q["p"]
	for row: Array in [p[0], p[-1]]:
		for v: Vector3 in row.slice(0, -1):
			a += v / float((row.size() - 1) * 2)
	return a

func _read_model() -> void:
	var bike := Bike.new(0.0, true)
	var pedal := {1.0: [], -1.0: []}
	_boxes = {"body": [], "front": [], "cranks": []}
	for q: Dictionary in bike.patches:
		var part := String(q.get("part", "body"))
		if part == "front_wheel":
			part = "front"
		if part == "rear_wheel":
			part = "body"
		if not q.has("p"):
			continue   # spokes, chainring, sprocket: flat sheets; the wheels are whole discs, see _inside()
		var is_grip: bool = q["m"] == Bike.GRIP
		if part.begins_with("pedal"):
			var side := signf((q["p"][0][0] as Vector3).z)
			for row: Array in q["p"]:
				for v: Vector3 in row:
					pedal[side].append(v)
			continue
		if part == "front" and is_grip and absf(_middle(q).z) > 0.2 and not _grips.has(signf(_middle(q).z)):
			_grips[signf(_middle(q).z)] = _middle(q)
		if q["m"] in [Bike.LEATHER, Bike.SPRING] or _middle(q).y > 0.82 and part == "body":
			continue   # the saddle and the iron under it: he sits on that
		for i in q["p"].size() - 1:
			var box := AABB(q["p"][i][0], Vector3.ZERO)
			for row: Array in [q["p"][i], q["p"][i + 1]]:
				for v: Vector3 in row:
					box = box.expand(v)
			_boxes[part].append(box)
	for side: float in pedal:
		var box := AABB(pedal[side][0], Vector3.ZERO)
		for v: Vector3 in pedal[side]:
			box = box.expand(v)
		_pedals[side] = box.get_center()

# Is this point (the bike's space, front = the front's transform, cranks = the cranks') inside the bike?
func _inside(p: Vector3, front: Transform3D, cranks: Transform3D) -> String:
	for q: Array in [["body", p, Bike.REAR], ["front", front.affine_inverse() * p, Bike.FRONT], ["cranks", cranks.affine_inverse() * p, null]]:
		var at: Vector3 = q[1]
		for box: AABB in _boxes[q[0]]:
			if box.has_point(at):
				return q[0]
		if q[2] != null and absf(at.z) < 0.022 and Vector2(at.x - q[2].x, at.y - q[2].y).length() < Bike.WHEEL:
			return "%s wheel" % q[0]
	return ""

# Points all over a part's faces, in the part's own space: corners, middles of the edges, middles of the faces.
func _points(part: Node3D) -> PackedVector3Array:
	var out := PackedVector3Array()
	for n: Node in part.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		for s in mi.mesh.get_surface_count():
			var v: PackedVector3Array = mi.mesh.surface_get_arrays(s)[Mesh.ARRAY_VERTEX]
			for i in range(0, v.size(), 3):
				for w: Vector3 in [v[i], v[i + 1], v[i + 2], (v[i] + v[i + 1]) / 2.0, (v[i + 1] + v[i + 2]) / 2.0, (v[i] + v[i + 2]) / 2.0, (v[i] + v[i + 1] + v[i + 2]) / 3.0]:
					out.append(mi.transform * w)
	return out

# ---- one frame of the ride ----

# Each pedal as it is drawn: [degrees its top leans from the bike's up, how far the lowest corner of the sole over it is under its top face]
func _treads(look: Node3D, rig: Node3D) -> Array:
	var at := look.get_node("Look") as Node3D
	var here := at.global_transform.affine_inverse()
	var worst := [0.0, 0.0]
	for side: float in [1.0, -1.0]:
		var node := at.get_node("Cranks/PedalRight" if side > 0.0 else "Cranks/PedalLeft") as Node3D
		var pedal := here * node.global_transform
		worst[0] = maxf(worst[0], rad_to_deg(pedal.basis.y.angle_to(Vector3.UP)))
		var middle := pedal * Bike.pedal(side)
		var boot := rig.get("_legs")[side][2] as Node3D
		for p: Vector3 in _points(boot):
			var q := here * (boot.global_transform * p) - middle
			if absf(q.x) < Bike.PEDAL.x / 2.0 and absf(q.z) < Bike.PEDAL.z / 2.0:
				worst[1] = maxf(worst[1], Bike.PEDAL.y / 2.0 - q.y)
	return worst

# [ankle off its pedal, fist off its grip, least the knee is ahead of the hip-ankle line]
func _limbs(look: Node3D, rig: Node3D) -> Array:
	var at := look.get_node("Look") as Node3D
	var front := at.get_node("Front") as Node3D
	var cranks := at.get_node("Cranks") as Node3D
	var worst := [0.0, 0.0, 9.0]
	for side: float in [1.0, -1.0]:
		var leg: Array = rig.get("_legs")[side]
		var here := at.global_transform.affine_inverse()
		var due: Vector3 = here * (cranks.global_transform * (_pedals[side] as Vector3)) + RidePose.ANKLE * Vector3(1.0, 1.0, side)
		var knee: Vector3 = here * (leg[1] as Node3D).global_position
		var hip: Vector3 = here * (leg[0] as Node3D).global_position
		for ankle: Vector3 in [here * (leg[2] as Node3D).global_position, here * ((leg[1] as Node3D).global_transform * Vector3(0.0, -RidePose.SHIN, 0.0)),]:
			worst[0] = maxf(worst[0], ankle.distance_to(due))
			worst[2] = minf(worst[2], knee.x - lerpf(hip.x, ankle.x, (knee.y - hip.y) / (ankle.y - hip.y)))
		var arm: Array = rig.get("_arms")[side]
		for fist: Vector3 in [(arm[2] as Node3D).global_position, (arm[1] as Node3D).global_transform * Vector3(0.0, -RidePose.FOREARM, 0.0)]:
			worst[1] = maxf(worst[1], fist.distance_to(front.global_transform * (_grips[side] as Vector3)))
	return worst

# How far to the left the bike, his trunk (hips to neck) and his head lean in the world, degrees.
func _rolls(look: Node3D, man: BumFigure) -> Array:
	var at := (look.get_node("Look") as Node3D).global_basis   # the bike points along +X
	var flat := Vector3(at.x.x, 0.0, at.x.z).normalized()
	var left := Vector3.UP.cross(flat)
	var upper := man.parts["upper"] as Node3D
	return [at.y, upper.global_basis.y, (man.parts["head"] as Node3D).global_basis.y].map(func(up: Vector3) -> float: return rad_to_deg(atan2(up.dot(left), up.y)))

func _run() -> void:
	root.get_node("Places").autostart = false
	root.get_node("GameState").reset_state()
	_read_model()
	var host := _make("HostSide")
	var guest := _make("GuestSide")
	var port := int(JSON.parse_string(FileAccess.get_file_as_string("res://data/net.json"))["NET"]["port"])
	_check(host.host("Rowerzysta") == OK, "host() failed (is port %d taken?)" % port)
	guest.join("127.0.0.1:%d" % port, "Kolega")
	var ok := await _until(func(): return guest.online and host.players.size() == 2)
	_check(ok, "the guest did not join")
	if not ok:
		return _end([host, guest])
	_world = Node3D.new()
	root.add_child(_world)
	current_scene = _world
	var ground := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(600, 1, 600)
	shape.shape = box
	ground.add_child(shape)
	ground.position = Vector3(0, -0.5, 0)
	_world.add_child(ground)
	var h := _side(host, Vector3(-1.6, 0.02, 0.6))
	_sides = [h]
	var g := _side(guest, Vector3(-1.6, 0.02, -0.8))
	_sides = [h, g]
	await _ticks(20)
	_drive(h)
	await _ticks(20)
	_check(h["bike"].call("mount", h["player"]), "could not get on (%s)" % h["bike"].get("last_note"))
	ok = await _until(func(): return _avatar(guest, 1) != null and _avatar(guest, 1).riding)
	_check(ok, "the watcher never saw him ride")
	if ok:
		var figure := _avatar(guest, 1)
		_soft(figure)
		await _ticks(90)
		await _ride(h, g, figure)
		_grid(g, figure)
		await _off(h, figure)
	_end([host, guest])

func _ride(h: Dictionary, g: Dictionary, figure: NetAvatar) -> void:
	var remote: Node3D = g["bike"].get("remote")
	var rig: Node3D = figure.figure.get("_ride")
	var label: Label3D = figure.get("_label")
	var head := figure.figure.parts["head"] as Node3D
	var cranks: RefCounted = _look(g).get_node("Look/Front").get("spins")["cranks"]
	var crank0: float = cranks.angle
	var worst := [0.0, 0.0, 9.0]
	var name_off := 0.0
	var name_up := [9.0, 0.0]
	var peak := [0.0, 0.0]
	var agree := [0, 0]
	var yaws: Array = []
	var rolls := []
	# 5 s of W, the bar left and right by turns; brake; then at walking pace the bar hard over to both sides; brake, rest.
	var stopped := -1
	var after := 99.0
	for t in 1200:
		if t < 300:
			_keys(["move_forward", "move_left" if (t / 75) % 2 == 0 else "move_right"])
		elif t < 420:
			_keys(["move_back"])
		elif t < 560:
			_keys(["move_left"] + (["move_forward"] if t < 480 else []))
		elif t < 700:
			_keys(["move_right"] + (["move_forward"] if t < 600 else []))
		elif t < 1000:
			_keys(["move_left", "move_back"] if absf(float(h["bike"].get("speed"))) > 0.05 and stopped < 0 else [])
			if stopped < 0 and absf(float(h["bike"].get("speed"))) <= 0.05:
				stopped = t
		else:
			_keys([])
		await process_frame
		if stopped > 0 and t == stopped + 60:
			after = rad_to_deg(float(remote.get("steer")))
		var now := _limbs(_look(g), rig)
		worst = [maxf(worst[0], now[0]), maxf(worst[1], now[1]), minf(worst[2], now[2])]
		var up := label.global_position - head.global_position
		name_off = maxf(name_off, _flat(up).length())
		name_up = [minf(name_up[0], up.y), maxf(name_up[1], up.y)]
		var steer := float(remote.get("steer"))
		peak = [maxf(peak[0], steer), minf(peak[1], steer)]
		yaws.append(figure.rotation.y)
		rolls.append(_rolls(_look(g), figure.figure) + [absf(float(remote.get("speed"))), rad_to_deg(steer)])
		if absf(steer) > deg_to_rad(6.0) and yaws.size() > 8:
			agree[1] += 1
			if signf(angle_difference(yaws[-9], yaws[-1])) == signf(steer):
				agree[0] += 1
	var most := [0.0, 0.0]
	var tip := [0.0, 0.0]
	for q: Array in rolls:
		most = [maxf(most[0], absf(q[1] - q[0])), maxf(most[1], absf(q[2] - q[0]))]
		if absf(q[0]) > absf(tip[0]):
			tip = q
	print("g: leaning most: bike %.1f deg, trunk %.1f, head %.1f at %.1f m/s, bar %.1f deg" % tip)
	_check(absf(tip[0]) > 8.0 and maxf(most[0], most[1]) < 3.0, "g: the trunk leans %.1f deg and the head %.1f deg more or less than the bike" % most)
	print("OK g: over the whole slalom the trunk's roll is within %.2f deg of the bike's, the head's within %.2f" % most)
	var turns := (float(cranks.angle) - crank0) / TAU
	_check(turns >= 2.0 and worst[0] <= 0.02 and worst[2] > 0.0, "a: ankles up to %.4f m off the pedals in %.1f crank turns, knee %.3f m ahead of the leg's line" % [worst[0], turns, worst[2]])
	print("OK a: 1200 frames, %.1f crank turns: each ankle at most %.4f m from its place over the pedal, the knee at least %.3f m ahead of the hip-ankle line" % [turns, worst[0], worst[2]])
	_check(worst[1] <= 0.02, "b: fists up to %.4f m off the grips" % worst[1])
	print("OK b: each fist at most %.4f m from the middle of its grip, the bar turned from %.1f to +%.1f deg" % [worst[1], rad_to_deg(peak[1]), rad_to_deg(peak[0])])
	_check(name_off <= 0.10 and name_up[0] > 0.3, "c: the name is up to %.3f m beside his head, %.2f m over it" % [name_off, name_up[0]])
	print("OK c: the name at most %.4f m (flat) from over the head, %.2f..%.2f m above its middle" % [name_off, name_up[0], name_up[1]])
	var share := float(agree[0]) / maxf(1.0, agree[1])
	_check(peak[0] > deg_to_rad(20.0) and peak[1] < deg_to_rad(-20.0) and maxf(peak[0], -peak[1]) <= deg_to_rad(35.01) and share >= 0.9,
			"d: bar from %.1f to %.1f deg, with the turn in %d of %d frames" % [rad_to_deg(peak[1]), rad_to_deg(peak[0]), agree[0], agree[1]])
	_check(absf(after) <= 1.0, "d: 1 s after stopping the bar is still turned %.2f deg" % after)
	print("OK d: the bar's sign is the turn's in %d of %d frames turned over 6 deg; 1 s after stopping it is at %.3f deg" % [agree[0], agree[1], after])

# e: 16 crank angles x 3 bar angles, the pose set by hand; and b again at full lock.
func _grid(g: Dictionary, figure: NetAvatar) -> void:
	var rig: Node3D = figure.figure.get("_ride")
	var front := _look(g).get_node("Look/Front")
	var parts := []   # [node, its points]
	var total := 0
	for n: Node3D in rig.get_children():
		if n is MeshInstance3D or rig.get("_arms")[1.0].has(n) or rig.get("_arms")[-1.0].has(n):
			continue
		parts.append([n, _points(n)])
		total += parts[-1][1].size()
	_check(total > 2000, "e: only %d points to look at" % total)
	var lock := deg_to_rad(float(g["bike"].get("cfg")["maxSteerDeg"]))
	var inside := {}
	var count := 0
	var level := [0.0, 0.0]
	var off := 0.0
	for i in 16:
		for steer: float in [lock, 0.0, -lock]:
			var crank := i * TAU / 16.0
			front.get("spins")["cranks"].angle = crank
			front.call("turn", steer)
			front.call("_place", 1.0)
			figure.figure.ride_pose(crank, steer)
			var now := _limbs(_look(g), rig)
			off = maxf(off, maxf(now[0], now[1]))
			var tread := _treads(_look(g), rig)
			level = [maxf(level[0], tread[0]), maxf(level[1], tread[1])]
			var turned := (_look(g).get_node("Look/Cranks") as Node3D).transform
			for part: Array in parts:
				var at := (part[0] as Node3D).transform
				for p: Vector3 in part[1]:
					var where := _inside(at * p, (front as Node3D).transform, turned)
					if where != "":
						count += 1
						var key := "%s in %s, bar %.0f" % [part[0].get_index(), where, rad_to_deg(steer)]
						inside[key] = int(inside.get(key, 0)) + 1
	_check(level[0] < 1.0 and level[1] < 0.003, "e: a pedal leans %.2f deg, a sole is %.4f m inside it" % level)
	print("OK e: at 16 crank angles each pedal is level to %.3f deg, the soles at most %.4f m under its top" % level)
	var bags := 0
	var carriers := 0
	for look_seed in 8:   # every second man carries the bag: in the saddle it must not be seen at all
		var man := BumFigure.create(Palette.BRICK, look_seed)
		_world.add_child(man)
		for n: Node in man.find_children("*", "MeshInstance3D", true, false):   # on foot he does carry it
			if (n as MeshInstance3D).material_override.albedo_color == Palette.CONCRETE:
				carriers += 1
				break
		man.set_riding(true)
		for n: Node in man.find_children("*", "MeshInstance3D", true, false):
			var src := (n as MeshInstance3D).material_override as StandardMaterial3D
			if src != null and src.albedo_color == Palette.CONCRETE and (n as MeshInstance3D).is_visible_in_tree():
				bags += 1
		man.queue_free()
	_check(count == 0 and bags == 0 and carriers > 0 and off <= 0.02, "e: %d points of him inside the bike %s, %d bag pieces seen, limbs %.4f m off" % [count, inside, bags, off])
	print("OK e: 16 crank angles x 3 bar angles (+-%.0f deg), %d points of legs, boots, hips and coat tails each: %d inside the bike's %d boxes and two wheel discs; bag pieces seen in the saddle: %d (%d of 8 men carry one on foot); limbs at most %.4f m off pedal and grip" % [
			rad_to_deg(lock), total, count, _boxes["body"].size() + _boxes["front"].size() + _boxes["cranks"].size(), bags, carriers, off])

# f: off the bike he is the very man he was: every node where it is on one who never rode, at the same moment of his walk.
func _off(h: Dictionary, figure: NetAvatar) -> void:
	_check(h["bike"].call("dismount"), "f: could not get off (%s)" % h["bike"].get("last_note"))
	var ok := await _until(func(): return not figure.riding)
	_check(ok, "f: the watcher never heard of the getting off")
	await _ticks(90)
	var label: Label3D = figure.get("_label")
	var m := figure.figure
	var fresh := BumFigure.create(m.get("_look")["jacket"], m.get("_look")["seed"])
	_world.add_child(fresh)
	var worst := 0.0
	var seen := 0
	var swing := [9.0, -9.0]
	for i in 16:
		for f: BumFigure in [m, fresh]:
			f.set("_t", 3.0)
			f.set("_phase", i * TAU / 16.0)
			f.set_speed(1.8)
			f.call("_apply")
		var leg := (m.parts["legL"] as Node3D).rotation.x
		swing = [minf(swing[0], leg), maxf(swing[1], leg)]
		var a := _shown(m)
		var b := _shown(fresh)
		seen = a.size()
		_check(a.size() == b.size(), "f: %d pieces of him are seen, %d of one who never rode" % [a.size(), b.size()])
		for j in mini(a.size(), b.size()):
			worst = maxf(worst, ((a[j] as Transform3D).origin - (b[j] as Transform3D).origin).length())
			for axis in 3:
				worst = maxf(worst, ((a[j] as Transform3D).basis[axis] - (b[j] as Transform3D).basis[axis]).length())
	_check(worst < 0.0001 and float(swing[1]) - float(swing[0]) > 0.5, "f: walking he is %.5f off, legs swing %.2f rad" % [worst, float(swing[1]) - float(swing[0])])
	_check(label.position.is_equal_approx(Vector3(0.0, 2.1225, 0.0)), "f: the name is at %s on foot" % label.position)
	print("OK f: off the bike all %d pieces seen are where they are on a man who never rode (%.6f off at 16 moments of the step), legs swing %.2f rad, name at %.3f m" % [
			seen, worst, float(swing[1]) - float(swing[0]), label.position.y])

# Every mesh of the figure that is seen, in the figure's own space.
func _shown(f: BumFigure) -> Array:
	var out := []
	for n: Node in f.find_children("*", "MeshInstance3D", true, false):
		if (n as MeshInstance3D).is_visible_in_tree():
			out.append(f.global_transform.affine_inverse() * (n as MeshInstance3D).global_transform)
	return out

func _end(nets: Array) -> void:
	_keys([])
	for n: Node in nets:
		if n.online:
			n.leave()
	if _fails.is_empty():
		print("NET BIKE POSE OK")
		quit(0)
	else:
		for f in _fails:
			print("NET BIKE POSE FAIL: " + f)
		quit(1)
