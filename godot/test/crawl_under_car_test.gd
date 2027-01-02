# Lying down and crawling (#1243) on the real car park, on the keys: under every car that stands high from all four sides and
# out on the far side; under it nothing gets you up; crouched you still stop at it; not under a low car; not through a wheel;
# beside something you can still stand up.
#   godot --headless --path godot --fixed-fps 60 -s res://test/crawl_under_car_test.gd        prints "CRAWL UNDER CAR OK"
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const OUT := 1.6          # the start: this far outside the car's face
const STALL_S := 1.0      # standing still longer than this = stuck
const SIDES := {"left": Vector2(-1, 0), "right": Vector2(1, 0), "front": Vector2(0, 1), "back": Vector2(0, -1)}  # where you come from, in the car's x, z

var _bad := 0
var _cfg: Dictionary
var _sample: Dictionary
var _sizes: Dictionary
var _player: CharacterBody3D
var _p: Dictionary

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	DirAccess.remove_absolute("user://settings.json")
	Input.use_accumulated_input = false
	var places := root.get_node("Places")
	places.autostart = false
	places.current = "carpark"
	root.get_node("GameState").reset_state()
	_cfg = GameData.load_data("carpark/site")
	_sample = GameData.load_data("carpark/sample")
	_sizes = GameData.load_data("carpark/cars")
	_p = GameData.load_data("player")["PLAYER"]
	var place := (load("res://scenes/places/carpark.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(place)
	current_scene = place
	_player = place.get_node("Player")
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	if not ok:
		_bad += 1
		print("FAIL: ", what)

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame

func _key(code: Key, down: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = down
	Input.parse_input_event(e)

func _tap(code: Key) -> void:
	_key(code, true)
	await _ticks(3)
	_key(code, false)
	await _ticks(30)

# The car's middle, turn and size: a lot car of the site, or the sample's own estate.
func _car(id: String) -> Dictionary:
	if _sample["cars"].has(id):
		var s: Dictionary = _sample["cars"][id]
		return {"id": id, "at": Vector3(s["at"][0], 0, s["at"][1]), "ry": float(s["ry"]), "size": s["size"]}
	for c: Dictionary in _cfg["cars"]["list"]:
		if c["id"] == id:
			return {"id": id, "at": Vector3(c["at"][0], 0, c["at"][1]), "ry": float(c["ry"]), "size": _sizes[id]["size"]}
	return {}

# Standing `OUT` outside the face on that side, facing the car, `along` metres off its middle line. Returns the way to walk.
func _stand(car: Dictionary, side: String, along := 0.0, out := OUT) -> Dictionary:
	var from: Vector2 = SIDES[side]
	var half := float(car["size"][0 if from.x != 0.0 else 2]) * 0.5
	var turn := Basis(Vector3.UP, deg_to_rad(float(car["ry"])))
	var back := turn * Vector3(from.x, 0, from.y)
	var across := turn * Vector3(from.y, 0, from.x).abs()
	var start: Vector3 = car["at"] + back * (half + out) + across * along
	_player.global_position = start + Vector3.UP * 0.05
	_player.velocity = Vector3.ZERO
	_player.rotation = Vector3(0, atan2(back.x, back.z), 0)
	_player.set("_crouch_toggle", false)
	if _player.stealth_state()["prone"]:
		_player.call("_apply_capsule", false)
	_player.reset_physics_interpolation()
	await _ticks(40)
	return {"dir": -back, "half": half, "dist": half + out, "at": car["at"]}

# How far past the car's middle you are, along the way you walk (negative = not there yet).
func _past(way: Dictionary) -> float:
	return (_player.global_position - (way["at"] as Vector3)).dot(way["dir"])

# Forward until you are `to` past the middle or the time is up. Returns [reached, longest stand-still in s, seconds].
func _forward(way: Dictionary, to: float, seconds: float) -> Array:
	var still := 0
	var longest := 0
	var ticks := 0
	var last := _player.global_position
	_key(KEY_W, true)
	while ticks < int(seconds * 60.0) and _past(way) < to:
		await physics_frame
		ticks += 1
		var moved := Vector2(_player.global_position.x - last.x, _player.global_position.z - last.z).length()
		last = _player.global_position
		still = still + 1 if moved < 0.002 and ticks > 30 else 0
		longest = maxi(longest, still)
	_key(KEY_W, false)
	await _ticks(20)
	return [_past(way) >= to, longest / 60.0, ticks / 60.0]

func _tall() -> float:
	return ((_player.get_node("CollisionShape3D") as CollisionShape3D).shape as CapsuleShape3D).height

func _lying(what: String) -> void:
	var eye := (_player.get_node("Head") as Node3D).position.y
	_check(_player.stealth_state()["prone"] and _player.stealth_state()["crouched"] and is_equal_approx(_tall(), float(_p["proneHeight"])), "%s: not lying (capsule %.2f)" % [what, _tall()])
	_check(absf(eye - float(_p["proneEyeHeight"])) < 0.04, "%s: eye at %.2f m" % [what, eye])

func _up(what: String) -> void:
	var full := float(_p["eyeHeight"]) + float(_p["headroom"])
	_check(not _player.stealth_state()["prone"] and not _player.stealth_state()["crouched"] and is_equal_approx(_tall(), full), "%s: not standing (capsule %.2f)" % [what, _tall()])

func _run() -> void:
	await _ticks(60)
	current_scene.get_node("Guards").process_mode = Node.PROCESS_MODE_DISABLED  # the watchman has his own tests
	var high: Array = ["estate_3"]
	for c: Dictionary in _cfg["cars"]["list"]:
		if c.has("work") and not bool(c.get("sample", false)):
			high.append(c["id"])
	for id: String in high:
		await _across(_car(id))
	for id: String in ["lot_g", "estate_3"]:
		await _under(_car(id))
		await _crouched_stops(_car(id))
		await _wheel(_car(id))
		await _beside(_car(id))
	for id: String in ["lot_h", "saloon_2"]:
		await _low(_car(id))
	await _on_keys(_car("lot_g"))
	print("CRAWL UNDER CAR OK" if _bad == 0 else "CRAWL UNDER CAR FAILED: %d" % _bad)
	quit(0 if _bad == 0 else 1)

# From every side: lie down, crawl, come out on the other.
func _across(car: Dictionary) -> void:
	for side: String in SIDES:
		var way := await _stand(car, side)
		var to: float = way["dist"] - 0.3
		await _tap(KEY_Z)
		_lying("%s %s, Z" % [car["id"], side])
		var limit: float = (way["dist"] + to) / float(_p["proneSpeed"]) * 1.5
		var got := await _forward(way, to, limit)
		print("%-8s %-5s start %.2f m before the middle, ended %.2f m past it (want %.2f), %.1f s of %.1f, longest stop %.2f s" % [car["id"], side, way["dist"], _past(way), to, got[2], limit, got[1]])
		_check(got[0] and got[1] < STALL_S, "%s %s: did not get across" % [car["id"], side])

# In the middle under it: no key gets you up. Out on the other side, Z does.
func _under(car: Dictionary) -> void:
	var way := await _stand(car, "left")
	await _tap(KEY_Z)
	await _forward(way, 0.0, 12.0)
	_check(absf(_past(way)) < 0.2, "%s: not in the middle (%.2f)" % [car["id"], _past(way)])
	for key: Array in [[KEY_Z, "Z"], [KEY_C, "C"], [KEY_SPACE, "Space"], [KEY_CTRL, "Ctrl"]]:
		var y := _player.global_position.y
		await _tap(key[0])
		_lying("%s, under it, %s" % [car["id"], key[1]])
		_check(absf(_player.global_position.y - y) < 0.02, "%s: %s moved you up" % [car["id"], key[1]])
	await _forward(way, way["dist"], 12.0)
	await _tap(KEY_Z)
	_up("%s, out again, Z" % car["id"])

# Crouched is not lying: the car still stops you.
func _crouched_stops(car: Dictionary) -> void:
	for side: String in SIDES:
		var way := await _stand(car, side)
		await _tap(KEY_C)
		await _forward(way, way["dist"], 4.0)
		print("%-8s %-5s crouched: stops %.2f m from the middle (face %.2f)" % [car["id"], side, -_past(way), way["half"]])
		_check(-_past(way) > float(way["half"]) + 0.25, "%s %s: crouched got to %.2f" % [car["id"], side, _past(way)])

# Straight at a wheel from either side: you stop at it.
func _wheel(car: Dictionary) -> void:
	var z := float(_cfg["cars"]["wheels"]["z"])
	for side: String in ["left", "right"]:
		for along: float in [z, -z]:
			var way := await _stand(car, side, along)
			await _tap(KEY_Z)
			await _forward(way, way["dist"], 8.0)
			print("%-8s %-5s at the wheel z %+.2f: stops %.2f m from the middle" % [car["id"], side, along, -_past(way)])
			_check(-_past(way) > 0.7, "%s %s: through the wheel (%.2f)" % [car["id"], side, _past(way)])

# Lying right beside it you are too close to stand where you are: you step off and stand, not under it.
func _beside(car: Dictionary) -> void:
	for side: String in SIDES:
		var way := await _stand(car, side)
		await _tap(KEY_Z)
		await _forward(way, -float(way["half"]) - 0.17, 6.0)
		var before := -_past(way)
		await _tap(KEY_Z)
		print("%-8s %-5s Z lying %.2f m off its face: now %.2f m off, capsule %.2f" % [car["id"], side, before - way["half"], -_past(way) - way["half"], _tall()])
		_up("%s %s, beside it, Z" % [car["id"], side])

# A car that sits low stays shut.
func _low(car: Dictionary) -> void:
	for side: String in SIDES:
		var way := await _stand(car, side)
		await _tap(KEY_Z)
		await _forward(way, way["dist"], 6.0)
		print("%-8s %-5s low car, lying: stops %.2f m from the middle (face %.2f)" % [car["id"], side, -_past(way), way["half"]])
		_check(-_past(way) > float(way["half"]) - 0.1, "%s %s: got under a low car (%.2f)" % [car["id"], side, _past(way)])

# The other keys in the open: C to a crouch, Space to your feet (no jump), lying is slow, quiet and hides like "prone".
func _on_keys(car: Dictionary) -> void:
	await _stand(car, "left", 0.0, 3.0)
	await _tap(KEY_Z)
	await _tap(KEY_C)
	_check(not _player.stealth_state()["prone"] and _player.stealth_state()["crouched"], "C lying: not crouched")
	await _tap(KEY_Z)
	_lying("Z from a crouch")
	var y := _player.global_position.y
	var top := y
	_key(KEY_SPACE, true)
	for i in 30:
		await physics_frame
		top = maxf(top, _player.global_position.y)
	_key(KEY_SPACE, false)
	await _ticks(10)
	_up("Space lying")
	_check(top - y < 0.05, "Space lying jumped %.2f m" % (top - y))
	await _tap(KEY_Z)
	_key(KEY_W, true)
	_key(KEY_SHIFT, true)
	await _ticks(60)
	var speed := Vector2(_player.velocity.x, _player.velocity.z).length()
	var st: Node = _player.stealth
	print("crawling with Shift: %.2f m/s, noise %.3f, stance %s, prone %s" % [speed, st.noise, st.stance, st.prone])
	_check(absf(speed - float(_p["proneSpeed"])) < 0.05, "crawl speed %.2f" % speed)
	var quiet: float = GameData.load_data("stealth")["NOISE"]["prone"]
	_check(st.prone and st.noise <= quiet * 1.5, "crawling noise %.3f (NOISE.prone %.3f)" % [st.noise, quiet])
	_key(KEY_W, false)
	_key(KEY_SHIFT, false)
	await _tap(KEY_Z)
	_up("Z lying in the open")
