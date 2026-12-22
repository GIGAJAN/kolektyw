# Headless test of vodka as a painkiller (#786): player_health.gd (drink, muted legs, hangover, more drinks, sleep, save),
# player_limp.gd (sway), throwing.gd (spread), player.gd (breath).
#   godot --headless --path godot --fixed-fps 60 -s res://test/vodka_test.gd
# Prints "VODKA OK" (exit 0) or "VODKA FAIL: <reason>" (exit 1). How drunk the sway feels and the sound are not tested here.
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const PlayerScene := preload("res://scenes/player.tscn")

var _player: CharacterBody3D
var _gs: Node
var _health: Node
var _limp: RefCounted
var _fails: Array[String] = []

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	Input.use_accumulated_input = false
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(400, 1, 400)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position.y = -0.5
	world.add_child(floor_body)
	_player = PlayerScene.instantiate() as CharacterBody3D
	world.add_child(_player)
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame

# Walks (or sprints) for two seconds and returns the speed reached.
func _speed(sprint: bool) -> float:
	_player.global_position = Vector3.ZERO
	_player.velocity = Vector3.ZERO
	_player.set("_stamina", 1.0)
	Input.action_press("move_forward")
	if sprint:
		Input.action_press("sprint")
	await _ticks(90)
	var v := Vector2(_player.velocity.x, _player.velocity.z).length()
	Input.action_release("move_forward")
	Input.action_release("sprint")
	await _ticks(30)
	return v

# Stands for `ticks` and returns [largest head roll, largest head rise or sink] the sway and limp give.
func _view(ticks: int) -> Array:
	var roll := 0.0
	var y := 0.0
	for i in ticks:
		await physics_frame
		roll = maxf(roll, absf(float(_limp.cam_roll)))
		y = maxf(y, absf(float(_limp.cam_y)))
	return [rad_to_deg(roll), y]

func _drink() -> void:
	_gs.bag_add("vodka")
	_player.global_position = Vector3.ZERO
	_player.velocity = Vector3.ZERO
	await _ticks(10)
	_check(_health.start_use("vodka"), "start_use refused")
	await _ticks(200)

func _said() -> String:
	var caption: Variant = _health.get("_caption")
	return "" if caption == null or not caption.visible else String(caption.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text).reduce(func(a: String, b: String) -> String: return a + b, "")).replace("\n", " ")

# The widest angle (degrees) between where 20 stones go and where a steady hand sends them.
func _cone(throwing: Node) -> Array:
	var worst := 0.0
	var sum := 0.0
	for i in 20:
		_gs.bag_add("stone")
		_check(throwing.begin("stone"), "could not begin a throw")
		var steady: Node3D = load("res://scripts/throwing.gd").launch(throwing.camera, [] as Array[RID], 0.0, _player.global_position.y, "stone")
		var stone: Node3D = throwing.release()
		var a := rad_to_deg((stone.velocity as Vector3).angle_to(steady.velocity))
		worst = maxf(worst, a)
		sum += a
		steady.free()
		stone.queue_free()
	return [worst, sum / 20.0]

func _now(when: String) -> void:
	print("%s: legs %.0f/60, felt %d, wound %d, speed x%.2f, noise x%.2f, sprint %s, slide %s, drinks %d, spread %.0f, sway %.1f, left %.1f, hangover %.1f, breath x%.2f" % [when,
		_health.hp("legs"), _health.level("legs"), _health.wound_level("legs"), _health.speed_factor(), _health.noise_factor(), _health.can_sprint(), _health.can_slide(),
		_health.drinks(), _health.spread_deg(), _health.sway_deg(), float(_health._drink().get("left", 0.0)), float(_health._drink().get("hangover", 0.0)), _health.breath_time_factor()])

func _run() -> void:
	await _ticks(5)
	_gs = root.get_node("GameState")
	_gs.reset_state()
	_health = _player.get_node("Health")
	_limp = _player.get("_limp")
	var throwing: Node = _player.find_children("*", "Throwing", true, false)[0]
	var cfg: Dictionary = GameData.load_data("health")
	var item: Dictionary = cfg["ITEMS"]["vodka"]
	var block: Dictionary = cfg["PAINKILLER"]
	var thing: Dictionary = GameData.load_data("items")["ITEMS"]["vodka"]
	_check(float(item["useSeconds"]) == 3.0 and int(item["priceRub"]) == 35 and float(thing["weightKg"]) == 0.45 and float(block["seconds"]) == 180.0, "numbers: %s %s" % [item, thing])
	block["seconds"] = 30.0  # shortened for the test
	block["hangoverSeconds"] = [6, 9, 12]

	var walk_ok := await _speed(false)
	var run_ok := await _speed(true)
	_gs.state["health"] = {"legs": 10.0, "arms": 40.0}
	await _ticks(10)
	var walk_bad := await _speed(false)
	var run_bad := await _speed(true)
	_now("bad legs")
	_check(run_bad < walk_ok and not _health.can_sprint() and not _health.can_slide(), "bad legs should refuse sprint and slide")

	# moving while drinking keeps the bottle
	_gs.bag_add("vodka")
	await _ticks(10)
	_health.start_use("vodka")
	await _ticks(60)
	Input.action_press("move_forward")
	await _ticks(30)
	Input.action_release("move_forward")
	await _ticks(200)
	_check((_gs.state["bag"] as Array).count("vodka") == 1 and not _health.relieved(), "moving should interrupt and keep the bottle")
	_gs.state["bag"] = []

	await _drink()
	_now("drunk")
	_check(_health.hp("legs") == 10.0 and (_gs.state["bag"] as Array).is_empty() and _said() == "Wypiłeś czekuszkę", "HP 10, bottle gone, line '%s'" % _said())
	_check(_health.level("legs") == 0 and _health.wound_level("legs") == 2, "legs: felt healthy, wound still bad")
	var walk := await _speed(false)
	var run := await _speed(true)
	print("walk healthy %.2f bad %.2f drunk %.2f; sprint healthy %.2f bad %.2f drunk %.2f" % [walk_ok, walk_bad, walk, run_ok, run_bad, run])
	_check(is_equal_approx(walk, walk_ok) and is_equal_approx(run, run_ok), "walk and sprint should be the healthy speeds")
	_check(_health.can_sprint() and _health.can_slide(), "sprint and slide expected")
	_check(is_equal_approx(float(_player.stealth_state()["limp"]), 1.2), "step noise x1.2 expected: %s" % _player.stealth_state()["limp"])
	var cone := _cone(throwing)
	print("throw cone over 20: widest %.2f deg, mean %.2f deg" % [cone[0], cone[1]])
	_check(float(cone[0]) <= 4.05 and float(cone[1]) > 1.0, "spread should be up to 4 degrees: %s" % [cone])
	var view := await _view(360)
	print("view over 6 s standing: roll %.2f deg, rise %.4f m, limp part %.4f / %.4f" % [view[0], view[1], _limp._y, _limp._roll])
	_check(float(view[0]) > 0.5 and float(view[0]) <= 1.01 and float(view[1]) <= 0.0121 and absf(_limp._y) < 0.0001 and absf(_limp._roll) < 0.0001, "sway within the data, limp camera 0: %s" % [view])
	cfg["LIMP"]["camera"] = false
	view = await _view(120)
	print("camera switch off: roll %.3f deg, rise %.4f m" % view)
	_check(view[0] == 0.0 and view[1] == 0.0, "camera switch off should stop the sway")
	cfg["LIMP"]["camera"] = true

	# a second and third drink: no more time, more cost; no fourth
	var left := float(_health._drink()["left"])
	await _drink()
	_now("second")
	_check(float(_health._drink()["left"]) < left - 3.0 and _health.drinks() == 2 and _said() == "Bardziej już nie pomoże", "second drink: time unchanged, line '%s'" % _said())
	_check(_health.spread_deg() == 8.0 and is_equal_approx(_health.noise_factor(), 1.4) and _health.sway_deg() == 1.5, "second drink: costs up by one step")
	cone = _cone(throwing)
	_check(float(cone[0]) <= 8.05 and float(cone[0]) > 4.0, "second drink cone: %s" % [cone])
	await _drink()
	_gs.state["bag"] = ["vodka"]
	_check(_health.drinks() == 3 and not _health.start_use("vodka") and (_gs.state["bag"] as Array).count("vodka") == 1, "a fourth should be refused")
	_gs.state["bag"] = []

	# save and load keep the remaining time
	left = float(_health._drink()["left"])
	_gs.save_game()
	_gs.state["health"] = {}
	_gs.load_game()
	_now("loaded")
	_check(absf(float(_health._drink().get("left", 0.0)) - left) < 0.05 and _health.drinks() == 3 and _health.hp("legs") == 10.0, "save / load lost the time: %s" % _health._drink())

	# it wears off: bad legs are back, hangover
	await _ticks(int(left * 60.0) + 30)
	_now("worn off")
	_check(not _health.relieved() and _health.hungover() and float(_health._drink()["hangover"]) > 10.0, "hangover of 12 s expected")
	_check(_health.level("legs") == 2 and not _health.can_sprint() and not _health.can_slide() and _health.spread_deg() == 0.0, "bad effects should be back")
	_check(is_equal_approx(await _speed(false), walk_bad), "walk should be the bad speed again")
	_check(is_equal_approx(_health.noise_factor(), float(cfg["LIMP"]["noise"][2])), "noise should be the bad-leg value")
	_check(is_equal_approx(_health.breath_time_factor(), 1.0 / 0.7), "breath 30% slower")
	_gs.state["health"]["legs"] = 60.0
	_player.set("_stamina", 0.0)
	await _ticks(60)
	var slow := float(_player.get("_stamina"))
	await _ticks(800)
	_now("after the hangover")
	_check(not _health.hungover() and _health.drinks() == 0, "hangover should end")
	_player.set("_stamina", 0.0)
	await _ticks(60)
	var fast := float(_player.get("_stamina"))
	print("breath after 1 s: hungover %.3f, sober %.3f (x%.2f)" % [slow, fast, slow / fast])
	_check(absf(slow / fast - 0.7) < 0.02, "breath should come back 30% slower")

	# a long sleep clears everything, a nap does not
	_gs.state["health"] = {"legs": 10.0, "arms": 40.0}
	await _drink()
	_health.rest(359.0, 360.0)
	_check(_health.relieved(), "a nap should not clear it")
	_health.rest(360.0, 360.0)
	_check(not _health.relieved() and not _health.hungover() and _health.drinks() == 0, "a long sleep should clear it")

	DirAccess.remove_absolute("user://save.json")
	if _fails.is_empty():
		print("VODKA OK")
		quit(0)
	else:
		for f in _fails:
			printerr("VODKA FAIL: " + f)
		quit(1)
