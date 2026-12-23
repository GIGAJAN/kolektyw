# The collective farm's loot (#857, data/pgr/loot.json) on the real place: every find exists, is not inside a solid, is in the
# building it names and clear of the pit's steps and the doorways; the real player walks from the bicycle, looks at each one and
# takes it with E; totals per metal; taken stays taken that day and is back the next; a second peer sees the same finds.
#   godot --headless --path godot --fixed-fps 60 -s res://test/pgr_loot_test.gd        prints "PGR LOOT OK"
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const CableScript := preload("res://scripts/cable_run.gd")
const NetScript := preload("res://scripts/net.gd")
const InteractHud := preload("res://scripts/interact_hud.gd")

const PIECE_KG := 146.3
const METALS := {"copper": 31.6, "steel": 45.0, "aluminium": 27.6, "lead": 5.6}
# No single room (the sheds' halls, the feed room, the workshop's floor, its office, the yard, the transformer) holds more than this.
const ROOM_KG := 30.0
const ROOMS := {"feed room": [35.3, 39.7, 46.3, 50.7], "office": [14.7, 17.8, 60.2, 63.8]}
# [x0, x1, n0, n1] in plan metres (x, north)
const INSIDE := {"cowshed_a": [35.0, 80.0, 46.0, 58.0], "cowshed_b": [35.0, 80.0, 66.0, 78.0], "workshop": [8.0, 18.0, 46.0, 64.0]}
# The pit's steps and the ways in: nothing may lie there.
const KEEP_CLEAR := {
	"the pit steps": [12.5, 13.5, 56.0, 57.7], "A's west gate": [34.5, 36.0, 50.6, 53.4], "A's east gate": [79.0, 80.5, 50.6, 53.4],
	"B's west gate": [34.5, 36.0, 70.6, 73.4], "the workshop's big door": [10.8, 15.2, 45.2, 47.2], "its side door": [17.0, 18.8, 49.8, 51.2],
	"the office door": [14.0, 15.4, 62.0, 63.2], "the feed room door": [36.2, 37.3, 49.9, 51.0],
}
# The walk, in order, from the bicycle: [x, n] points; a String = stand here and take that find.
const ROUTE := [
	[19.0, 6.0], [20.0, 12.0], [20.0, 40.0], [23.0, 43.5], "yx1", [20.5, 45.8], "yx2", [21.0, 49.0], [19.8, 51.2], "y1",
	[19.4, 50.6], [16.6, 50.5], [14.8, 49.6], "wx2", [12.6, 48.4], [11.2, 48.6], "wx1", [11.3, 51.0], [10.2, 51.8], "w3", "wx3",
	[10.4, 56.7], "w2", [9.8, 57.8], "c4", [10.6, 60.0], [11.3, 58.6], [13.0, 58.8], [13.0, 52.9], "w1",
	[13.0, 58.8], [13.3, 62.6], [15.4, 62.6], [16.3, 62.0], "w4", "wx4", "wx5", [16.9, 62.3], "wx6", [16.2, 62.6], "wx7", [15.9, 61.7], "wx8", [17.0, 62.5], "wx9",
	[13.3, 62.6], [13.0, 59.6], [11.3, 58.5], [11.9, 47.5], [11.9, 44.0], [20.0, 42.0], [25.0, 56.2], "yx3", [29.2, 50.4], "yx4", [33.0, 51.4], [36.5, 51.4],
	[36.75, 50.0], [37.4, 47.8], "ax9", [37.6, 48.3], "a1", "ax10", "ax11", "ax12", "ax13", [37.6, 48.8], [36.75, 50.0], [36.75, 51.6],
	[36.4, 52.0], [36.4, 56.9], [47.5, 56.6], "c1", [62.0, 56.6], "ax8", [64.8, 56.8], "a2",
	[47.8, 56.9], [47.8, 52.0], [43.5, 52.1], "ax1", [51.5, 52.1], "ax2", [59.5, 52.0], "ax3", [60.6, 52.0], [60.6, 49.5], [59.9, 47.3], [47.5, 47.4], "ax6", [59.9, 47.3], [60.6, 49.5], [60.6, 52.0],
	[68.5, 52.1], "ax4", [75.5, 52.0], "ax5", [78.9, 52.0], [78.9, 47.2], [69.5, 47.2], "c2", [78.9, 47.2], [78.9, 56.9], [75.5, 56.8], "ax7", [78.9, 56.9], [78.9, 52.0],
	[82.5, 52.3], [82.5, 72.0], [76.1, 72.2], "b2", [71.5, 72.4], "bx3", [63.5, 71.6], "bx1",
	[57.0, 72.0],
	[54.6, 72.0], [54.6, 76.8], [63.5, 76.6], "bx4", [54.6, 76.8], [45.5, 76.6], "c3", [39.5, 76.6], "bx5", [45.5, 76.6], [54.6, 76.8], [54.6, 72.0], [45.5, 71.8], "b1", [39.5, 71.8], "bx2",
	[57.0, 72.0], [70.0, 72.6], [82.5, 72.0], [82.5, 65.0], [102.0, 65.0], [102.0, 67.2], "c5", [101.0, 66.0], "tx1",
]

var _bad := 0
var _place: Node3D
var _player: CharacterBody3D
var _gs: Node

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	if not ok:
		_bad += 1
		print("FAIL: ", what)

func _visit() -> void:
	if _place != null:
		_place.queue_free()
		await process_frame
	_place = (load("res://scenes/places/pgr.tscn") as PackedScene).instantiate()
	root.add_child(_place)
	_player = _place.get_node("Player")
	for i in 30:
		await physics_frame

func _spots() -> Dictionary:
	var out := {}
	for n in _place.get_node("Loot").get_children():
		if not n.is_queued_for_deletion():
			out[String(n.spot_id)] = n
	return out

func _run() -> void:
	_gs = root.get_node("GameState")
	root.get_node("Places").set("autostart", false)
	_gs.reset_state()
	await _visit()
	var data: Array = GameData.load_data("pgr/loot")["kolkhoz"]
	var spots := _spots()
	_check(spots.size() == data.size(), "%d finds on the floor, %d in the data" % [spots.size(), data.size()])
	_totals(data)
	_places(data, spots)
	await _walk_and_take(data)
	await _days(data)
	await _two_peers()
	DirAccess.remove_absolute("user://save.json")
	print("PGR LOOT OK" if _bad == 0 else "PGR LOOT FAILED: %d" % _bad)
	quit(0 if _bad == 0 else 1)

func _totals(data: Array) -> void:
	var items: Dictionary = GameData.load_data("items")["ITEMS"]
	var kg := 0.0
	var got := {}
	for p: Dictionary in data:
		var item: Dictionary = items[p["item"]]
		kg += float(item["weightKg"])
		for m: String in item.get("contains", {}):
			got[m] = float(got.get(m, 0.0)) + float(item["contains"][m])
	print("  %d finds, %.2f kg (bag %.0f kg), metals %s" % [data.size(), kg, _gs.bag_capacity(), got])
	_check(is_equal_approx(kg, PIECE_KG), "%.2f kg on the farm, want %.2f" % [kg, PIECE_KG])
	# three players, each with the car's bag, cannot take it all; a bicycle cannot take the motor
	var car: float = _gs.bag_capacity() + float(GameData.load_data("vehicles")["VEHICLES"]["lada"]["bonusKg"])
	_check(kg > 3.0 * car, "three players with the car (%.0f kg each) could take all %.1f kg" % [car, kg])
	_check(float(items["electric_motor"]["weightKg"]) > _gs.bag_capacity(), "the motor fits a bicycle bag")
	var rooms := {}
	for p: Dictionary in data:
		var room := String(p["in"])
		for r: String in ROOMS:
			if _in_rect(ROOMS[r], float(p["pos"][0]), -float(p["pos"][2])):
				room = r
		rooms[room] = float(rooms.get(room, 0.0)) + float(items[p["item"]]["weightKg"])
	print("  by room: ", rooms)
	for room: String in rooms:
		_check(rooms[room] <= ROOM_KG, "%s holds %.1f kg" % [room, rooms[room]])
	for m: String in METALS:
		_check(is_equal_approx(float(got.get(m, 0.0)), float(METALS[m])), "%s: %.2f kg, want %.2f" % [m, got.get(m, 0.0), METALS[m]])

func _in_rect(q: Array, x: float, n: float) -> bool:
	return x > q[0] and x < q[1] and n > q[2] and n < q[3]

func _places(data: Array, spots: Dictionary) -> void:
	var space := _place.get_world_3d().direct_space_state
	for p: Dictionary in data:
		var id := String(p["id"])
		var node: Node3D = spots.get(id)
		if node == null:
			_check(false, id + " is missing")
			continue
		var cable: bool = node is CableScript
		var at := node.global_position
		if cable:
			_check(node.snapped, id + " did not snap to a wall")
			at += node.normal * 0.08 + Vector3.UP * float(p["h"])
		else:
			at += Vector3.UP * 0.05
		var q := PhysicsPointQueryParameters3D.new()
		q.position = at
		q.collision_mask = 1
		q.exclude = [_player.get_rid()]
		for hit in space.intersect_point(q):
			var body: Object = hit["collider"]
			var shape := (body as CollisionObject3D).shape_owner_get_owner((body as CollisionObject3D).shape_find_owner(hit["shape"])) as Node
			_check(false, "%s is inside %s/%s at %s" % [id, (body as Node).name, shape.name, at])
		var x: float = at.x
		var n: float = -at.z
		var where := String(p["in"])
		if INSIDE.has(where):
			_check(_in_rect(INSIDE[where], x, n), "%s is not inside %s (%.1f, %.1f)" % [id, where, x, n])
		else:
			for b: String in INSIDE:
				_check(not _in_rect(INSIDE[b], x, n), "%s says %s but lies in %s" % [id, where, b])
		if not cable:
			for k: String in KEEP_CLEAR:
				_check(not _in_rect(KEEP_CLEAR[k], x, n), "%s lies in %s" % [id, k])
			print("  %s %s at (%.2f, %.2f, %.2f)" % [id, p["item"], x, node.global_position.y, n])

func _walk_and_take(data: Array) -> void:
	_player.global_position = Vector3(18.5, 0.15, -5.0)
	_player.velocity = Vector3.ZERO
	for i in 30:
		await physics_frame
	# interact_hud.gd reads "aimed" after the taken piece is freed and logs a script error (every place, not this one): no HUD here.
	for n in _player.find_children("*", "", true, false):
		if n.get_script() == InteractHud:
			n.process_mode = Node.PROCESS_MODE_DISABLED
	var taken := 0
	for step: Variant in ROUTE:
		if step is Array:
			if not await _go(step):
				return
		else:
			taken += 1 if await _take(String(step), data) else 0
	_check(taken == data.size(), "took %d of %d" % [taken, data.size()])

func _go(to: Array) -> bool:
	var goal := Vector2(to[0], -float(to[1]))
	var ticks := 0
	var near := 9.0
	_key(true)
	while ticks < 2400:
		var here := Vector2(_player.global_position.x, _player.global_position.z)
		near = here.distance_to(goal)
		if near < 0.22:
			break
		_player.rotation.y = atan2(-(goal.x - here.x), -(goal.y - here.y))
		await physics_frame
		ticks += 1
	_key(false)
	_check(near < 0.22, "stuck %.2f m before %s, at (%.2f, %.2f, %.2f)" % [near, to, _player.global_position.x, _player.global_position.y, -_player.global_position.z])
	return near < 0.22

# Stand still, look at the thing, press (or hold) E.
func _take(id: String, data: Array) -> bool:
	var node: Node3D = _spots().get(id)
	if node == null:
		_check(false, "no %s to take" % id)
		return false
	var it: Area3D = node.find_children("*", "Area3D", false, false)[0]
	var target: Vector3 = (it.get_child(0) as Node3D).global_position
	for i in 15:
		await physics_frame
	var camera: Camera3D = _player.get_node("Head/Camera3D")
	var d := target - camera.global_position
	_player.rotation.y = atan2(-d.x, -d.z)
	(_player.get_node("Head") as Node3D).rotation.x = atan2(d.y, Vector2(d.x, d.z).length())
	for i in 8:
		await physics_frame
	if _player.get("interactor").aimed != it:
		var other: Variant = _player.get("interactor").aimed
		_check(false, "%s: cannot be aimed at from here (%.2f m away, aimed: %s)" % [id, d.length(), other.prompt_text if other != null else "nothing"])
		return false
	_gs.state["bag"] = []   # the whole farm is more than one bag
	var item: String = node.item_id
	if item == "electric_motor":  # the heavy one: the bicycle's bag refuses it, the car's takes it
		Input.action_press("interact")
		for i in 30:
			await physics_frame
		Input.action_release("interact")
		await physics_frame
		_check(is_instance_valid(node) and _gs.bag_weight() == 0.0, "a bicycle carried the motor away")
		_gs.state["vehicle"] = "lada"
	Input.action_press("interact")
	var ticks := 0
	while ticks < 600 and is_instance_valid(node) and not node.is_queued_for_deletion():
		await physics_frame
		ticks += 1
	Input.action_release("interact")
	await physics_frame
	var kg := float(GameData.load_data("items")["ITEMS"][item]["weightKg"])
	var ok: bool = _gs.is_picked("kolkhoz", id) and is_equal_approx(_gs.bag_weight(), kg)
	print("  took %s (%s) from %.2f m" % [id, item, d.length()])
	_check(ok, "%s was not taken (%s)" % [id, item])
	return ok

func _days(data: Array) -> void:
	_gs.save_game()
	_gs.load_game()
	await _visit()
	_check(_spots().is_empty(), "taken finds are back the same day: %s" % [_spots().keys()])
	_gs.state["day"] = int(_gs.state["day"]) + 1
	await _visit()
	_check(_spots().size() == data.size(), "%d finds back the next day, want %d" % [_spots().size(), data.size()])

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
	return n

func _until(cond: Callable, ms := 4000) -> bool:
	var end := Time.get_ticks_msec() + ms
	while Time.get_ticks_msec() < end:
		if cond.call():
			return true
		await process_frame
	return cond.call()

# A joint raid: the guest asks for a cable and a floor piece of the farm's list, the host knows them and they go for both.
func _two_peers() -> void:
	_gs.reset_state()
	await _visit()
	var h := _make("H")
	var g := _make("G")
	var port: int = int(JSON.parse_string(FileAccess.get_file_as_string("res://data/net.json"))["NET"]["port"]) + 37
	_check(h.host("Janek", port) == OK, "host() failed")
	g.join("127.0.0.1:%d" % port, "Ola")
	_check(await _until(func(): return h.players.size() == 2 and g.players.size() == 2), "room did not fill")
	h.raid.raid_place = "kolkhoz"
	g.raid.raid_place = "kolkhoz"
	var mine := {}
	var friend := {}
	for side: Array in [[h, mine], [g, friend]]:
		for p: Dictionary in GameData.load_data("pgr/loot")["kolkhoz"]:
			var f := FakeItem.new()
			f.item_id = p["item"]
			f.place_id = "kolkhoz"
			f.spot_id = p["id"]
			root.add_child(f)
			side[0].loot.register(f)
			side[1][p["id"]] = f
	for id in ["c1", "a2"]:
		_check(g.loot.ask(friend[id]), "the guest could not ask for " + id)
		_check(await _until(func(): return friend[id].taken == 1 and mine[id].gone == 1), "%s: guest took %d, host saw it go %d" % [id, friend[id].taken, mine[id].gone])
	g.leave()
	h.leave()

# A floor piece as net_loot.gd sees it.
class FakeItem extends Node:
	var item_id := ""
	var place_id := ""
	var spot_id := ""
	var dropped := false
	var taken := 0
	var gone := 0
	func net_take() -> bool:
		taken += 1
		return true
	func net_gone() -> void:
		gone += 1

func _key(down: bool) -> void:
	var ev := InputEventKey.new()
	ev.physical_keycode = KEY_W
	ev.keycode = KEY_W
	ev.pressed = down
	Input.parse_input_event(ev)
