# Headless test of zero HP (#765): player_health.gd, knockout.gd, RaidRun.knocked_out.
#   godot --headless --path godot --fixed-fps 60 -s res://test/knockout_test.gd
# Prints "KNOCKOUT OK" (exit 0) or "KNOCKOUT FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const PlayerScene := preload("res://scenes/player.tscn")
const RaidRunScript := preload("res://scripts/raid_run.gd")
const SpawnerScript := preload("res://scripts/pickup_spawner.gd")
const Knockout := preload("res://scripts/knockout.gd")

const BAG := ["stone", "telephone_cable", "sausage", "extension_cord"]

var _gs: Node
var _places: Node
var _player: CharacterBody3D
var _health: Node
var _raid: Node3D
var _cfg: Dictionary

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame

func _fail(reason: String) -> void:
	print("KNOCKOUT FAIL: %s" % reason)
	quit(1)

# A raid place: floor, floor items, the player and a RaidRun. `with_raid` false = a place without a raid.
func _scene(with_raid := true) -> void:
	if current_scene != null:
		var old := current_scene
		root.remove_child(old)
		old.queue_free()
	var scene := Node3D.new()
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(60, 1, 60)
	shape.shape = box
	body.add_child(shape)
	body.position.y = -0.5
	scene.add_child(body)
	var loot: Node3D = SpawnerScript.new()
	loot.set("place_id", "knockTest")
	scene.add_child(loot)
	_player = PlayerScene.instantiate() as CharacterBody3D
	_player.name = "Player"
	scene.add_child(_player)
	_raid = null
	if with_raid:
		_raid = RaidRunScript.new()
		_raid.set("place_id", "knockTest")
		_raid.set("vehicle_position", Vector3(20, 0, 20))
		scene.add_child(_raid)
	root.add_child(scene)
	current_scene = scene
	_health = _player.get_node("Health")
	await _ticks(30)

func _set_up(legs: float, arms: float) -> void:
	_gs.state["health"] = {"legs": legs, "arms": arms}
	_gs.state["bag"] = BAG.duplicate()
	_gs.state["dropped"] = {}
	_gs.state["minutes"] = 1320.0   # 22:00
	_places.last_note = ""
	_places.pending_note = ""

# Waits for the whole sink, fade and way home.
func _go_home() -> bool:
	for i in 900:
		await physics_frame
		if _places.current == "cellar" and not _places.fading and _places.last_note != "":
			return true
	return false

func _run() -> void:
	await process_frame
	_gs = root.get_node("GameState")
	_places = root.get_node("Places")
	_places.autostart = false
	_cfg = GameData.load_data("health")["KNOCKOUT"]

	# 0. When you wake: until 7:00, never sooner than the data's minimum.
	for c: Array in [[1320.0, 540.0], [0.0, 420.0], [360.0, 240.0], [480.0, 1380.0]]:
		var got := Knockout.minutes_until_wake(c[0], _cfg)
		print("knocked out at %02d:00: %.0f min pass" % [int(c[0]) / 60, got])
		if not is_equal_approx(got, c[1]):
			return _fail("wake %.0f -> %.0f, want %.0f" % [c[0], got, c[1]])

	# 1. A fall that leaves 1 HP in the arms does not end the raid.
	await _scene()
	_set_up(20.0, 16.0)
	_health.fell(4.1)
	await _ticks(300)
	print("4.1 m with legs 20, arms 16: legs %.0f arms %.0f, raid running %s" % [_health.hp("legs"), _health.hp("arms"), _raid.running])
	if _health.hp("arms") != 1.0 or not _raid.running or current_scene.get_node_or_null("Knockout") != null or (_gs.state["bag"] as Array).size() != 4:
		return _fail("1 HP left ended the raid")

	# 2. 45 damage on legs 20 and arms 5: home.
	_set_up(20.0, 5.0)
	_places.arrived("knockTest")
	var kg: float = _gs.bag_weight()
	var day := int(_gs.state["day"])
	var camera := _player.get_node("Head/Camera3D") as Camera3D
	var eye := camera.global_position.y
	_health.hurt("legs", 45.0)
	await _ticks(70)
	var low := camera.global_position.y
	print("eyes %.2f m -> %.2f m during the sink" % [eye, low])
	if low > eye - 0.5 or _player.process_mode != Node.PROCESS_MODE_DISABLED or _raid.running or _raid.leave_clean():
		return _fail("no sink, or you could still act")
	if not await _go_home():
		return _fail("never got home")
	var bag: Array = _gs.state["bag"]
	var dropped: Array = _gs.dropped_in("knockTest").map(func(e: Dictionary) -> String: return e["item"])
	print("HP legs %.0f arms %.0f; bag %.1f kg -> %.1f kg %s, left on the floor %s" % [_health_of("legs"), _health_of("arms"), kg, _gs.bag_weight(), str(bag), str(dropped)])
	print("clock: day %d 22:00 -> day %d %.0f min; note: %s" % [day, _gs.state["day"], _gs.state["minutes"], _places.last_note.replace("\n", " | ")])
	if _health_of("legs") != 15.0 or _health_of("arms") != 10.0:
		return _fail("wake HP")
	if bag != ["stone", "sausage", "extension_cord"] or dropped != ["telephone_cable"]:
		return _fail("wrong pieces lost")
	if int(_gs.state["day"]) != day + 1 or absf(float(_gs.state["minutes"]) - 420.0) > 3.0:
		return _fail("clock")
	if not _places.last_note.begins_with("Obudziłeś się w piwnicy o 07:0") or not _places.last_note.contains("Kabel telefoniczny") or _gs.state["place"] != "cellar":
		return _fail("note or place")

	# 3. A place without a raid: home too, the bag as it was.
	await _scene(false)
	_set_up(0.0, 5.0)
	_health.hurt("legs", 45.0)
	if not await _go_home():
		return _fail("no raid: never got home")
	print("no raid: bag %d pieces; note: %s" % [(_gs.state["bag"] as Array).size(), _places.last_note.replace("\n", " | ")])
	if (_gs.state["bag"] as Array).size() != 4 or _health_of("arms") != 10.0:
		return _fail("no raid")

	# 4. A guest in a joint raid: only his own raid ends ("caught"), the clock stays, the waiting screen gets him.
	var stub := GDScript.new()
	stub.source_code = "extends Node\nvar online := true\nvar loot = null\nvar raid := Raid.new()\nclass Raid:\n\tvar raid_place := 'knockTest'\n\tvar told: Array = []\n\tfunc finish(o: String, _r: float) -> bool:\n\t\ttold.append(o)\n\t\treturn true\n"
	stub.reload()
	var net := root.get_node("Net")
	net.name = "RealNet"
	var fake: Node = stub.new()
	fake.name = "Net"
	root.add_child(fake)
	await _scene()
	_set_up(20.0, 5.0)
	_places.current = "knockTest"
	_health.hurt("legs", 45.0)
	await _ticks(400)
	print("joint raid: told the host %s, clock %.0f, still in %s; note: %s" % [str(fake.raid.told), _gs.state["minutes"], _places.current, _places.pending_note.replace("\n", " | ")])
	if fake.raid.told != ["caught"] or float(_gs.state["minutes"]) > 1340.0 or _places.current != "knockTest" or not _places.pending_note.begins_with("Ocknąłeś"):
		return _fail("joint raid knock-out")
	fake.free()
	net.name = "Net"

	# 5. The host's side of the same: a guest who is out leaves the host inside.
	var host: Node = (load("res://scripts/net_raid.gd") as GDScript).new()
	root.add_child(host)
	host._raid = {"place": "knockTest", "states": {1: "inside", 2: "inside"}}
	host._server_finished(2, "caught")
	print("host's list after the guest is out: %s" % str(host._raid.get("states")))
	if host._raid.get("states", {}) != {1: "inside", 2: "caught"}:
		return _fail("the guest ended the host's raid")

	DirAccess.remove_absolute("user://save.json")
	print("KNOCKOUT OK")
	quit(0)

func _health_of(zone: String) -> float:
	return float((_gs.state["health"] as Dictionary).get(zone, -1.0))
