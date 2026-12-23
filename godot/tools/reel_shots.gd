# The shots of the "mechanics" video (#1074): each one loads a place, sets up what it needs (a fresh, throwaway save), and
# plays it with the game's own keys and calls. A shot returns false when it cannot find what it needs: it is then left out.
extends "res://tools/reel_kit.gd"

const StoveStation := preload("res://scripts/stove_station.gd")
const MoonPatches := preload("res://scripts/depot6/depot6_moon_patches.gd")

var gs: Node

func run(id: String) -> bool:
	gs = tree.root.get_node("GameState")
	tree.root.get_node("WorldClock").set_process(false)
	return await call("_shot_" + id)

func _clock(minutes: float) -> void:
	gs.state["minutes"] = minutes

func _interactable(node: Node) -> Interactable:
	if node == null:
		return null
	if node is Interactable:
		return node
	var found := node.find_children("*", "Area3D", true, false).filter(func(n: Node) -> bool: return n is Interactable)
	return null if found.is_empty() else found[0]

# Stand where the thing can be seen: try the sides until one has a clear line and a floor.
func _face(target: Vector3, dist: float) -> void:
	var space := player.get_world_3d().direct_space_state
	var fallback := Vector3(target.x, 0.02, target.z + dist)
	for deg: float in [0.0, 90.0, -90.0, 180.0, 45.0, -45.0, 135.0, -135.0]:
		var at := target + Vector3(sin(deg_to_rad(deg)), 0.0, cos(deg_to_rad(deg))) * dist
		# The floor under that spot: never on a roof (the ray starts at the thing's height).
		var down := PhysicsRayQueryParameters3D.create(Vector3(at.x, target.y + 0.4, at.z), Vector3(at.x, target.y - 2.5, at.z), 1, [player.get_rid()])
		var floor_hit := space.intersect_ray(down)
		if floor_hit.is_empty():
			continue
		at.y = floor_hit["position"].y + 0.03
		var eye := at + Vector3.UP * 1.6
		var q := PhysicsRayQueryParameters3D.create(eye, eye.lerp(target, 0.7), 1, [player.get_rid()])
		if not space.intersect_ray(q).is_empty() or player.test_move(Transform3D(Basis.IDENTITY, at), Vector3(0, 0.02, 0)):
			continue
		stand(at, deg)
		look_at(target)
		return
	stand(fallback)
	look_at(target)

func _esc() -> void:
	for down: bool in [true, false]:
		var e := InputEventKey.new()
		e.physical_keycode = KEY_ESCAPE
		e.keycode = KEY_ESCAPE
		e.pressed = down
		Input.parse_input_event(e)
		await wait(0.1)

func _look_about(yaw: float) -> void:
	await turn(yaw + 45.0, -4, 2.0)
	await turn(yaw - 40.0, 6, 2.6)
	await turn(yaw, -2, 1.4)

# ---- the shots ----

func _shot_title() -> bool:
	caption("Ekran tytułowy")
	await wait(1.5)
	cut_start()
	await wait(9.0)
	return true

func _shot_wake() -> bool:
	_clock(400.0)
	await load_place("plots")
	var yaw := player.rotation_degrees.y
	head.rotation.x = deg_to_rad(40)
	caption("Pobudka pod wiatą na działkach: rozglądanie się")
	cut_start()
	await turn(yaw, -3, 2.0)
	await _look_about(yaw)
	await hold([KEY_W], 1.5)
	await _look_about(yaw)
	return true

func _shot_torch() -> bool:
	_clock(1380.0)
	await load_place("plots")
	var yaw := player.rotation_degrees.y
	caption("Latarka w nocy (F) i ręce w ruchu")
	await wait(0.5)
	cut_start()
	await wait(1.0)
	await press(KEY_F)
	await wait(1.2)
	await press(KEY_F)
	await wait(1.0)
	await turn(yaw + 30, -8, 1.0)
	await turn(yaw, -2, 1.0)
	await hold([KEY_W], 1.8)
	await hold([KEY_A], 0.8)
	await hold([KEY_D], 0.8)
	await hold([KEY_S], 1.0)
	await press(KEY_F)
	await wait(0.8)
	await press(KEY_F)
	await wait(1.0)
	return true

func _shot_loot() -> bool:
	_clock(1320.0)
	await load_place("depot6")
	_no_guards()
	var spawner := place.get_node_or_null("Loot")
	if spawner == null:
		return false
	var things: Array = []
	for c in spawner.find_children("*", "Area3D", true, false):
		var it := c as Interactable
		if it != null and it.enabled and it.global_position.y < 1.0:
			things.append(it)
	if things.is_empty():
		return false
	var spawn := player.global_position
	things.sort_custom(func(a: Node3D, b: Node3D) -> bool: return a.global_position.distance_to(spawn) < b.global_position.distance_to(spawn))
	caption("Zbieranie złomu i plecak (Tab)")
	var started := false
	for it: Interactable in things.slice(0, 3):
		if not is_instance_valid(it):
			continue
		_face(it.global_position, 2.1)
		await wait(0.3)
		if not started:
			cut_start()
			started = true
		await wait(1.6)
		if is_instance_valid(it):
			it.used.emit()
		await wait(1.6)
	var bag := player.get_node_or_null("BagWindow")
	if bag == null:
		return false
	bag.call("open")
	await wait(4.0)
	return true

func _shot_cart() -> bool:
	_clock(720.0)
	gs.state["money"] = 5000
	gs.state["metals"] = {"steel": 200.0, "iron": 200.0}
	await load_place("plots")
	var wreck := tree.root.find_child("CartWreck", true, false) as Node3D
	var offer := _interactable(wreck)
	if offer == null:
		return false
	caption("Wózek: naprawa wraku na działce")
	_face(offer.global_position, 2.6)
	await wait(0.3)
	cut_start()
	await wait(3.0)
	offer.used.emit()
	await wait(4.0)
	# The pushable cart goes on raids: at night in the depot.
	cut_end()
	gs.state["cart_repaired"] = true
	_clock(1320.0)
	tree.root.remove_child(place)
	place.queue_free()
	await load_place("depot6")
	_no_guards()
	var handle := tree.root.find_child("Handle", true, false) as Interactable
	if handle == null:
		return false
	caption("Wózek: pchanie")
	_face(handle.global_position, 1.7)
	await wait(0.5)
	cut_start()
	await wait(0.8)
	handle.used.emit()
	await wait(0.8)
	head.rotation.x = deg_to_rad(-30)
	await hold([KEY_W], 2.5)
	key(KEY_W, true)
	await turn(player.rotation_degrees.y + 70, -30, 2.5)
	key(KEY_W, false)
	await wait(1.0)
	return true

func _home(node: String, dist := 1.5) -> Node:
	await load_place("plots")
	var station := place.find_child(node, true, false)
	if node == "Stove":   # the shed's station has no name of its own: find it by its script
		for n in place.find_children("*", "Node3D", true, false):
			if n.get_script() == StoveStation:
				station = n
	var it := _interactable(station)
	if it != null:
		_face(it.global_position, dist)
	return station

func _shot_stove() -> bool:
	_clock(720.0)
	gs.state["inventory"] = [{"item": "extension_cord", "count": 4}, {"item": "power_cable_copper", "count": 3}]
	var stove := await _home("Stove")
	var it := _interactable(stove)
	if it == null:
		return false
	caption("Działka, piec z beczki: wypalanie kabli")
	await wait(0.3)
	cut_start()
	await wait(2.0)
	it.used.emit()
	await wait(11.0)
	return true

func _shot_strip() -> bool:
	_clock(720.0)
	gs.state["inventory"] = [{"item": "power_cable_copper", "count": 1}]
	var bench := await _home("StripBench")
	var it := _interactable(bench)
	if it == null:
		return false
	caption("Działka, stół do kabli: zdejmowanie izolacji")
	await wait(0.3)
	cut_start()
	await wait(1.5)
	it.used.emit()
	await wait(2.0)
	var g: Node = bench.get("_game")
	if g == null:
		return false
	g.set_process_input(false)
	g.held = true
	for i in 900:
		if not is_instance_valid(g) or g.ended:
			break
		var along: float = (g.knife_x - g.X0) / (g.X1 - g.X0)
		var depth: float = clampf(g.centre(along) + 0.04 * sin(i * 0.11), 0.0, 1.0)
		g.set_pointer(g.X0 + (g.X1 - g.X0) * minf(1.0, along + 0.15), g.Y_MIN + depth * (g.Y_MAX - g.Y_MIN))
		await tree.physics_frame
	await wait(3.0)
	return true

func _shot_electronics() -> bool:
	_clock(720.0)
	gs.state["sheds"] = {"electronics": 1}
	gs.state["inventory"] = [{"item": "old_radio", "count": 1}]
	var bench := await _home("ElectronicsBench")
	var it := _interactable(bench)
	if it == null:
		return false
	caption("Komórka na działce, elektronika: śrubki, lutowanie z miernikiem, segregacja")
	await wait(0.3)
	cut_start()
	await wait(1.0)
	it.used.emit()
	await wait(2.0)
	var g: Node = bench.get("_game")
	if g == null:
		return false
	g.set_process_input(false)
	g.press(g.option_pos(0))
	await wait(1.5)
	var order: Array = (g.screws as Array).duplicate()
	order.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["order"]) < int(b["order"]))
	for s: Dictionary in order:
		g.set_pointer(s["pos"])
		await wait(0.3)
		g.press(s["pos"])
		await wait(0.25)
		g.release(s["pos"])
	for c: Dictionary in g.chips:
		var at: Vector2 = (c["rect"] as Rect2).get_center()
		g.set_pointer(at)
		await wait(0.3)
		g.press(at)
		var want: float = (float(g.zone[0]) + float(g.zone[1])) * 0.5
		for i in 900:
			await tree.physics_frame
			if g.heat >= want:
				break
		g.release(at)
		await wait(0.5)
	for n in 5:
		if not is_instance_valid(g) or g.phase != "sort":
			break
		for p: Dictionary in g.parts:
			if p["state"] != "tray":
				continue
			var bin: int = g.BINS.find(p["type"])
			g.press(p["pos"])
			await wait(0.15)
			var to: Vector2 = g.bin_rect(bin).get_center()
			g.set_pointer(to)
			await wait(0.15)
			g.release(to)
			await wait(0.15)
	await wait(3.0)
	return true

func _shot_anvil() -> bool:
	_clock(720.0)
	gs.state["inventory"] = [{"item": "scrap_radiator", "count": 1}, {"item": "catalytic_converter", "count": 1}]
	var station := await _home("ScrapStation")
	var it := _interactable(station)
	if it == null:
		return false
	caption("Działka, palnik i kowadło: grzejnik, potem katalizator")
	await wait(0.3)
	cut_start()
	await wait(1.0)
	it.used.emit()
	await wait(1.5)
	for want: String in ["scrap_radiator", "catalytic_converter"]:
		var g: Node = station.get("_game")
		if g == null:
			return false
		g.set_process_input(false)
		var index := -1
		for i in (g.options as Array).size():
			if String(g.options[i]["item"]) == want:
				index = i
		if index < 0:
			return false
		g.press(index)
		for i in 1200:
			await tree.physics_frame
			if not is_instance_valid(g) or g.phase != "pick":
				break
		if is_instance_valid(g):
			g.release()
		for i in 1200:
			await tree.physics_frame
			if not is_instance_valid(g) or g.phase == "pick":
				break
		await wait(1.0)
	await _esc()
	await wait(1.0)
	return true

func _shot_phone() -> bool:
	_clock(720.0)
	gs.state["money"] = 500
	var phone := await _home("Phone", 1.6)
	if phone == null:
		return false
	caption("Telefon w stróżówce")
	await wait(0.3)
	cut_start()
	await wait(2.0)
	phone.call("open", false)
	caption("Telefon w stróżówce: tarcza i lista numerów")
	await wait(2.5)
	var view: Node = phone.get("view")
	view.set_process_input(false)
	caption("Telefon w stróżówce: dzwonimy do Kuźmicza")
	view.call("dial", 5)
	await wait(8.0)
	return true

func _shot_map() -> bool:
	_clock(1320.0)
	var board := await _home("MapBoard", 1.6)
	if board == null:
		return false
	caption("Mapa na działce: dokąd jedziemy")
	await wait(0.3)
	cut_start()
	await wait(1.0)
	board.call("open", false)
	await wait(1.5)
	var view: Node = board.get("_view")
	if view != null:
		view.set_process_input(false)
	for id: String in ["carpark", "kolkhoz", "depot"]:
		board.call("_select", id)
		await wait(1.6)
	cut_end()
	await _esc()
	tree.root.remove_child(place)
	place.queue_free()
	await load_place("depot6")
	_no_guards()
	var yaw := player.rotation_degrees.y
	caption("Dojazd na miejsce: zajezdnia w nocy")
	await wait(0.5)
	cut_start()
	await turn(yaw + 35.0, 0, 1.5)
	await turn(yaw - 35.0, 0, 2.0)
	await turn(yaw, 0, 1.0)
	await hold([KEY_W], 2.0)
	return true

func _guards() -> Array:
	var node := place.get_node_or_null("Guards")
	if node == null:
		return []
	for i in 900:
		if node.get("done") != false:
			break
		await tree.physics_frame
	return node.get("guards")

func _no_guards() -> void:
	for g in tree.get_nodes_in_group("guard"):
		g.process_mode = Node.PROCESS_MODE_DISABLED
		(g as Node3D).visible = false

# The way a guard looks: watch where he walks for a moment.
func _heading(g: Node3D) -> Vector3:
	var a := g.global_position
	await wait(0.6)
	var d := g.global_position - a
	d.y = 0.0
	return d.normalized() if d.length() > 0.2 else -g.global_basis.z

func _shot_sneak() -> bool:
	_clock(1320.0)
	await load_place("depot6")
	var guards: Array = await _guards()
	if guards.is_empty():
		return false
	await wait(2.0)
	var g := guards[0] as Node3D
	var way := await _heading(g)
	stand(g.global_position - way * 9.0 + Vector3.UP * 0.05)
	look_at(g.global_position + Vector3.UP * 1.0)
	await press(KEY_C)
	caption("Noc w zajezdni: skradanie się za strażnikiem (paski hałasu i widoczności)")
	cut_start()
	await wait(1.5)
	for i in 420:
		var a := look_angles(g.global_position + Vector3.UP * 1.0)
		player.rotation.y = lerp_angle(player.rotation.y, deg_to_rad(a.x), 0.05)
		head.rotation.x = lerp_angle(head.rotation.x, deg_to_rad(a.y), 0.05)
		key(KEY_W, g.global_position.distance_to(player.global_position) > 7.0)
		await tree.physics_frame
	key(KEY_W, false)
	cut_end()
	# The patch of moonlight under the hall's roof windows: the most lit spot of the wagon repair hall (found with MoonPatches.at).
	g.process_mode = Node.PROCESS_MODE_DISABLED
	var best := Vector3.ZERO
	var lit := 0
	for hall: String in ["halaLok", "warsztaty"]:
		var h: Dictionary = MoonPatches.halls()[hall]
		var r: Array = h["rect"]
		for ix in int((float(r[2]) - float(r[0])) * 2.0):
			for iz in int((float(r[3]) - float(r[1])) * 2.0):
				var p := Vector3(float(r[0]) + ix * 0.5, float(h["floor"]), float(r[1]) + iz * 0.5)
				if player.test_move(Transform3D(Basis.IDENTITY, p + Vector3.UP * 0.1), Vector3(0, 0.02, 0)):
					continue
				var n := 0
				for dx: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
					for dz: float in [-1.0, -0.5, 0.0, 0.5, 1.0]:
						n += 1 if MoonPatches.at(p + Vector3(dx, 0.1, dz)) > 0.55 else 0
				if n > lit:
					lit = n
					best = p
		if lit > 8:
			break
	if lit == 0:
		return false
	_face(best + Vector3.UP * 0.1, 3.0)
	if player.stealth_state()["crouched"]:
		await press(KEY_C)
	caption("Hala: wchodzisz w plamę księżyca, pasek widoczności rośnie")
	await wait(0.7)
	cut_start()
	await wait(1.5)
	await walk_to(best, 0.2, 5.0)
	await turn(player.rotation_degrees.y, -40, 0.6)
	await wait(2.5)
	return true

func _shot_caught() -> bool:
	_clock(1320.0)
	await load_place("depot6")
	var guards: Array = await _guards()
	if guards.is_empty():
		return false
	await wait(2.0)
	var g := guards[0] as Node3D
	var way := await _heading(g)
	stand(g.global_position + way * 5.0 + Vector3.UP * 0.05)
	look_at(g.global_position + Vector3.UP * 1.4)
	var cuffs: Node = player.get_node("Cuffs")
	caption("Zauważony: strażnik podbiega i zakuwa")
	cut_start()
	for i in 900:
		await tree.physics_frame
		if is_instance_valid(g):
			look_at(g.global_position + Vector3.UP * 1.4)
		if cuffs.get("cuffed"):
			break
	if not cuffs.get("cuffed"):
		return false
	await wait(6.0)
	return true

func _shot_rub() -> bool:
	_clock(1320.0)
	await load_place("depot6")
	_no_guards()
	var edge: Node3D = null
	for props in tree.get_nodes_in_group("cuff_props"):
		if not (props.get("data") as Dictionary).get("edges", []).is_empty():
			edge = props.call("edge_node", 0)
			break
	if edge == null:
		return false
	var cuffs: Node = player.get_node("Cuffs")
	cuffs.call("put_on")
	_face(edge.global_position, 1.1)
	caption("Kajdanki: przecieranie o pniak (A / D)")
	await wait(0.5)
	cut_start()
	await wait(1.5)
	if not cuffs.call("start_rub", edge):
		return false
	for i in 40:
		if not cuffs.get("cuffed"):
			break
		await hold([KEY_A if i % 2 == 0 else KEY_D], 0.25)
		await wait(0.2)
	await wait(2.0)
	return true

func _shot_car() -> bool:
	_clock(1320.0)
	gs.state["tools"] = ["hacksaw"]
	await load_place("carpark")
	var guards := place.get_node_or_null("Guards")
	if guards != null:
		guards.free()
	var car: Node3D = null
	for n in place.find_children("Cat_*", "", true, false):
		car = n as Node3D
		break
	var it := _interactable(car)
	if it == null:
		return false
	_face(it.global_position, 1.0)
	head.rotation.x = deg_to_rad(-25)
	caption("Parking: wycinanie katalizatora pod autem (trzymaj E)")
	await wait(0.5)
	cut_start()
	await wait(1.5)
	it.used.emit()
	await wait(2.5)
	Input.action_press("interact")
	await wait(12.0)
	Input.action_release("interact")
	await wait(1.0)
	return true

func _shot_dog() -> bool:
	_clock(1320.0)
	await load_place("pgr")
	var watch := place.get_node_or_null("Guards")
	if watch == null:
		return false
	for i in 900:
		if not (watch.get("dogs") as Array).is_empty():
			break
		await tree.physics_frame
	var space := player.get_world_3d().direct_space_state
	# The first stray that can be seen from five or six metres with nothing between.
	for dog: Node in watch.get("dogs"):
		var body: Node3D = dog.get("model")
		if body == null:
			continue
		var at: Vector3 = body.global_position
		for dist: float in [4.5, 6.0]:
			for deg in range(0, 360, 30):
				var spot := at + Vector3(sin(deg_to_rad(deg)), 0.0, cos(deg_to_rad(deg))) * dist
				var q := PhysicsRayQueryParameters3D.create(spot + Vector3.UP * 1.6, at + Vector3.UP * 0.35, 1, [player.get_rid()])
				if not space.intersect_ray(q).is_empty() or player.test_move(Transform3D(Basis.IDENTITY, spot + Vector3.UP * 0.1), Vector3(0, 0.02, 0)):
					continue
				stand(spot + Vector3.UP * 0.05)
				look_at(at + Vector3.UP * 0.35)
				caption("PGR: bezpański pies w świetle latarki")
				await wait(0.3)
				cut_start()
				for i in 540:
					var a := look_angles(body.global_position + Vector3.UP * 0.35)
					player.rotation.y = lerp_angle(player.rotation.y, deg_to_rad(a.x), 0.15)
					head.rotation.x = lerp_angle(head.rotation.x, deg_to_rad(a.y), 0.15)
					await tree.physics_frame
				return true
	return false

func _throw_one(what: String) -> bool:
	var throwing := player.get_node_or_null("Throwing")
	if throwing == null:
		return false
	gs.state["throwKind"] = what
	Input.action_press("throw")
	await wait(1.1)
	Input.action_release("throw")
	await wait(2.0)
	return true

func _shot_throw() -> bool:
	_clock(720.0)
	gs.state["bag"] = ["bottle", "stone"]
	await load_place("plots")
	caption("Rzucanie (trzymaj G): butelka, potem kamień")
	await wait(0.5)
	cut_start()
	await wait(1.0)
	if not await _throw_one("bottle"):
		return false
	await turn(player.rotation_degrees.y + 25.0, 8, 0.6)
	await _throw_one("stone")
	return true

func _shot_bandage() -> bool:
	_clock(720.0)
	gs.state["bag"] = ["bandage"]
	gs.state["health"] = {"legs": 30, "arms": 40}
	await load_place("plots")
	caption("Ranny: utykasz; opatrunek pod H")
	await wait(0.5)
	cut_start()
	await hold([KEY_W], 3.0)
	await press(KEY_H)
	await wait(6.0)
	await hold([KEY_W], 2.0)
	return true

func _shot_elevator() -> bool:
	_clock(720.0)
	await load_place("plots")
	var site := place.get_node_or_null("ElevatorSite")
	if site == null:
		return false
	site.call("set_stage", 3)
	await wait(0.5)
	var it := _interactable(site)
	if it == null:
		return false
	_face(it.global_position, 2.0)
	caption("Winda: tablica etapów budowy")
	await wait(0.5)
	cut_start()
	await wait(2.0)
	it.used.emit()
	await wait(7.0)
	return true

func _shot_wall() -> bool:
	_clock(720.0)
	await load_place("plots")
	var space := player.get_world_3d().direct_space_state
	var eye := player.global_position + Vector3.UP * 1.4
	for deg in range(0, 360, 20):
		var way := Vector3.FORWARD.rotated(Vector3.UP, deg_to_rad(deg))
		var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(eye, eye + way * 6.0, 1, [player.get_rid()]))
		if hit.is_empty() or eye.distance_to(hit["position"]) < 2.5 or (hit["normal"] as Vector3).dot(-way) < 0.9:
			continue
		player.rotation.y = deg_to_rad(deg)
		head.rotation.x = 0.0
		caption("Przy ścianie ręce z latarką się cofają")
		await wait(0.5)
		cut_start()
		await wait(1.0)
		await hold([KEY_W], 2.5)
		await turn(deg + 20.0, 0, 0.8)
		await turn(deg - 20.0, 0, 1.2)
		await hold([KEY_S], 1.0)
		await hold([KEY_W], 1.2)
		return true
	return false
