# Unscrewing radiators and rims (#1287, scripts/scrap_unscrew.gd) on the real PGR, the real Player and Interactor, E held:
# seconds and noise with bare hands and with the wrench against data/scrap.json; letting go or looking away resets and falls
# silent; a full bag (refused at once, unless a cart at hand has room); a thrown piece and a steel rod still go on one press; the wrench arriving mid-look. Then how far the
# car park's watchman hears each, by his own hearing.
#   godot --headless --path godot -s res://test/scrap_unscrew_test.gd --fixed-fps 60        prints "SCRAP UNSCREW OK"
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const Sfx := preload("res://scripts/sfx.gd")
const RaidRun := preload("res://scripts/raid_run.gd")
const ScrapCart := preload("res://scripts/scrap_cart.gd")

const SPOT := Vector3(39.5, 0.2, -72.8)  # the cowshed radiator bx2 (data/pgr/loot.json); test pieces lie there after it

# What a guard's ears read.
class Ears extends Node3D:
	var stealth_noise := 0.0
	var stealth_visibility := 0.0

var _bad := 0
var _cfg: Dictionary
var _gs: Node
var _place: Node3D
var _player: CharacterBody3D
var _n := 0

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	root.get_node("Places").autostart = false
	_gs = root.get_node("GameState")
	_cfg = GameData.load_data("scrap")
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	if not ok:
		_bad += 1
		print("FAIL: ", what)

func _frame() -> void:
	await physics_frame
	await process_frame

func _wait(seconds: float) -> void:
	for i in int(round(seconds * 60.0)):
		await _frame()

func _load(scene: String, id: String) -> void:
	if _place != null:
		_place.queue_free()
		await _wait(0.2)
	_gs.reset_state()
	root.get_node("Places").current = id
	_place = (load(scene) as PackedScene).instantiate()
	root.add_child(_place)
	current_scene = _place
	for n: Node in _place.get_children():
		if n.get_script() == RaidRun:
			n.process_mode = Node.PROCESS_MODE_DISABLED
	var guards := _place.get_node_or_null("Guards")
	if guards != null:
		guards.process_mode = Node.PROCESS_MODE_DISABLED
	await _wait(1.0)
	_player = _place.get_node("Player")

func _piece(item: String, dropped := false) -> Node3D:
	var loot := _place.get_node("Loot")
	_n += 1
	var id := "unscrew%d" % _n
	if dropped:
		return loot.spawn_dropped({"item": item, "uid": id, "pos": [SPOT.x, SPOT.y, SPOT.z]}, false)
	loot._make_spot({"item": item, "id": id, "pos": [SPOT.x, SPOT.y, SPOT.z]})
	return loot.get_child(loot.get_child_count() - 1)

func _it(p: Node) -> Interactable:
	for c in p.get_children():
		if c is Interactable:
			return c
	return null

func _look_at(p: Node3D) -> void:
	var aim := p.global_position + Vector3.UP * 0.1
	_player.velocity = Vector3.ZERO
	_player.global_position = Vector3(aim.x, p.global_position.y + 0.03, aim.z + 1.0)
	_player.rotation = Vector3.ZERO
	_player.reset_physics_interpolation()
	await _wait(0.6)
	var head := _player.get_node("Head") as Node3D
	var eye: Vector3 = (_player.get_node("Head/Camera3D") as Node3D).global_position
	head.rotation.x = atan2(aim.y - eye.y, Vector2(aim.x - eye.x, aim.z - eye.z).length())
	_player.get_node("Head/Camera3D").rotation.x = 0.0
	_player.set("_pitch", head.rotation.x)
	await _wait(0.3)
	_check(_player.get_node("Interactor").aimed == _it(p), "cannot aim at %s" % p.item_id)

# The sounds hanging under a piece's Interactable.
func _sounds(p: Node) -> Array:
	return _it(p).get_children().filter(func(c: Node) -> bool: return c is AudioStreamPlayer3D and not c.is_queued_for_deletion())

func _gone(p: Variant) -> bool:
	return not is_instance_valid(p) or p.is_queued_for_deletion()

# Holds E until the piece is taken: [seconds (-1 = never), noise one second in, sounds then].
func _hold(p: Node3D, most := 8.0) -> Array:
	var frames := 0
	var noise := 0.0
	var sounds := 0
	Input.action_press("interact")
	while not _gone(p) and frames < int(most * 60.0):
		await _frame()
		frames += 1
		if frames == 60 and not _gone(p):
			noise = _player.stealth.noise
			sounds = _sounds(p).size()
	var taken := _gone(p)
	Input.action_release("interact")
	await _wait(0.5)
	return [frames / 60.0 if taken else -1.0, noise, sounds]

func _full(p: Node3D, how: String) -> void:
	var item: String = p.item_id
	_gs.state["bag"] = []
	await _look_at(p)
	var name_pl := String(GameData.load_data("items")["ITEMS"][item]["name"])
	var want := float(_cfg["EXTRACT_SECONDS"][item][how])
	var level := float(_cfg["EXTRACT_NOISE"][how]["level"])
	_check(_it(p).prompt_text == String(_cfg["UNSCREW"]["prompts"][how]) % name_pl, "prompt '%s'" % _it(p).prompt_text)
	var got: Array = await _hold(p)
	print("  %-5s %-14s taken after %.2f s (data %.1f), noise %.2f (data %.2f), after %.2f" % [how, item, got[0], want, got[1], level, _player.stealth.noise])
	_check(absf(got[0] - want) < 0.1, "%s %s took %.2f s" % [how, item, got[0]])
	_check(is_equal_approx(got[1], level) and got[2] == 1, "%s %s noise %.2f, sounds %d" % [how, item, got[1], got[2]])
	_check(_gs.state["bag"] == [item] and _player.stealth.noise < 0.05, "%s %s: bag %s, noise %.2f" % [how, item, _gs.state["bag"], _player.stealth.noise])

# Half a hold, then stopped by letting go or by turning away.
func _broken(p: Node3D, turn: bool) -> void:
	_gs.state["bag"] = []
	await _look_at(p)
	var quiet: float = _player.stealth.noise
	Input.action_press("interact")
	await _wait(3.0)
	var interactor := _player.get_node("Interactor")
	var ring: float = interactor.progress
	var loud: float = _player.stealth.noise
	if turn:
		_player.rotation.y = PI * 0.5
	else:
		Input.action_release("interact")
	await _wait(0.4)
	var what := "turned away" if turn else "let go"
	print("  hands, %s at 3 s: ring %.2f -> %.2f, noise %.2f -> %.2f (standing %.2f), sounds %d" % [what, ring, interactor.progress, loud, _player.stealth.noise, quiet, _sounds(p).size()])
	_check(absf(ring - 0.5) < 0.03 and interactor.progress == 0.0, "%s did not reset" % what)
	_check(_player.stealth.noise < 0.05 and _sounds(p).is_empty() and not _gone(p) and _gs.state["bag"].is_empty(), "%s: not silent" % what)
	Input.action_release("interact")
	await _wait(0.2)

# A bag with no room: the prompt says so, E held for two seconds fills no ring and makes no noise, the thud answers the press.
func _no_room(p: Node3D, how: String) -> void:
	_gs.state["bag"] = []
	await _look_at(p)
	_gs.state["bag"] = ["scrap_radiator", "scrap_radiator", "scrap_radiator"]
	_check(not _gs.bag_fits(p.item_id), "the bag is not full for %s" % p.item_id)
	await _wait(0.1)
	var name_pl := String(GameData.load_data("items")["ITEMS"][p.item_id]["name"])
	_check(_it(p).prompt_text == String(_cfg["UNSCREW"]["prompts"]["noRoom"]) % name_pl, "full bag: prompt '%s'" % _it(p).prompt_text)
	Sfx.last_played = ""
	var quiet: float = _player.stealth.noise
	var loudest := 0.0
	var ring := 0.0
	var sounds := 0
	Input.action_press("interact")
	await _wait(0.1)
	_check(Sfx.last_played == "bagFull", "full bag: no thud on the press but '%s'" % Sfx.last_played)
	for i in 120:
		await _frame()
		loudest = maxf(loudest, _player.stealth.noise)
		ring = maxf(ring, _player.get_node("Interactor").progress)
		sounds = maxi(sounds, _sounds(p).size())
	Input.action_release("interact")
	await _wait(0.2)
	print("  full bag, %s, %s: '%s', ring %.2f, noise %.2f, sounds %d" % [how, p.item_id, _it(p).prompt_text.replace("\n", " / "), ring, loudest, sounds])
	_check(ring == 0.0 and sounds == 0 and loudest <= quiet + 0.01, "full bag: it was still unscrewed")
	_check(not _gone(p) and _gs.state["bag"].size() == 3, "full bag: the piece went")

# The bag still full: an empty cart beside you takes the piece, so it may be unscrewed; a full cart may not.
func _cart(p: Node3D) -> void:
	var cart := ScrapCart.placed("kolkhoz")
	_place.add_child(cart)
	cart.global_position = _player.global_position + Vector3(0.0, 0.0, 1.2)
	cart.set_physics_process(false)
	await _wait(0.1)
	var name_pl := String(GameData.load_data("items")["ITEMS"][p.item_id]["name"])
	_check(ScrapCart.reachable(p) == cart, "the cart is not at hand")
	_check(_it(p).hold_seconds > 0.0 and _it(p).prompt_text == String(_cfg["UNSCREW"]["prompts"]["hands"]) % name_pl, "a cart at hand: '%s'" % _it(p).prompt_text)
	while cart.has_room("scrap_radiator"):
		cart.load_ids.append("scrap_radiator")
	await _wait(0.1)
	_check(_it(p).hold_seconds == 0.0 and _it(p).prompt_text == String(_cfg["UNSCREW"]["prompts"]["noRoom"]) % name_pl, "a full cart: '%s'" % _it(p).prompt_text)
	print("  full bag with a cart at hand: empty cart lets it be unscrewed, a full one does not")
	cart.free()
	await _wait(0.1)

func _tap(p: Node3D, what: String) -> void:
	var item: String = p.item_id
	_gs.state["bag"] = []
	await _look_at(p)
	_check(_it(p).prompt_text.begins_with("Podnieś") and _it(p).hold_seconds == 0.0, "%s: prompt '%s'" % [what, _it(p).prompt_text])
	Input.action_press("interact")
	await _wait(0.1)
	Input.action_release("interact")
	await _wait(0.4)
	_check(_gone(p) and _gs.state["bag"] == [item] and _player.stealth.noise < 0.05, "%s not taken on one press" % what)
	print("  %s: one press, bag %s" % [what, _gs.state["bag"]])

func _pgr() -> void:
	await _load("res://scenes/places/pgr.tscn", "kolkhoz")
	var radiator: Node3D
	for n: Node in _place.get_node("Loot").get_children():
		if n.spot_id == "bx2":
			radiator = n
	_check(radiator != null and radiator.item_id == "scrap_radiator", "no bx2 radiator")
	await _broken(radiator, false)
	await _broken(radiator, true)
	await _full(radiator, "hands")
	await _full(_piece("scrap_rim"), "hands")

	# a full bag: refused at once and in silence, with and without the wrench; a cart at hand with room lifts it
	var rim := _piece("scrap_rim")
	await _no_room(rim, "hands")
	rim.queue_free()
	await _wait(0.1)
	var p := _piece("scrap_radiator")
	await _no_room(p, "hands")
	(_gs.state["tools"] as Array).append("wrench")
	await _no_room(p, "wrench")
	(_gs.state["tools"] as Array).erase("wrench")
	await _cart(p)

	# the wrench arrives while you look
	_gs.state["bag"] = []
	await _wait(0.1)
	var before := _it(p).prompt_text
	(_gs.state["tools"] as Array).append("wrench")
	await _wait(0.1)
	print("  wrench arrives: '%s' -> '%s', hold %.1f s" % [before.replace("\n", " / "), _it(p).prompt_text, _it(p).hold_seconds])
	_check(before != _it(p).prompt_text and is_equal_approx(_it(p).hold_seconds, 1.5), "the prompt did not follow the wrench")
	await _full(p, "wrench")
	await _full(_piece("scrap_rim"), "wrench")

	(_gs.state["tools"] as Array).erase("wrench")
	await _tap(_piece("scrap_radiator", true), "thrown radiator")
	await _tap(_piece("scrap_rim", true), "thrown rim")
	await _tap(_piece("scrap_rod"), "steel rod")

# The farthest the car park's watchman still hears a noise, in the open, by his own hearing.
func _hearing() -> void:
	await _load("res://scenes/places/carpark.tscn", "carpark")
	var brain: GuardBrain = _place.get_node("Guards").brains[0]
	var ears := Ears.new()
	_place.add_child(ears)
	var at := brain.guard.eye_position()
	var reach := {}
	for how: String in ["hands", "wrench"]:
		ears.stealth_noise = float(_cfg["EXTRACT_NOISE"][how]["level"])
		var best := 0.0
		for k in 16:  # the most open way out of the booth
			var way := Vector3(cos(TAU * k / 16.0), 0.0, sin(TAU * k / 16.0))
			var d := 1.0
			while d < 60.0:
				ears.global_position = Vector3(at.x, 0.0, at.z) + way * d
				var r: Dictionary = brain._perceive_player(ears)
				if float(r["hear"]) < 1.0:
					break
				best = maxf(best, float(r["dist"]))
				d += 0.1
		reach[how] = best
		print("  watchman (hearRunning %.0f m, x%.2f) hears %s up to %.1f m" % [float(brain.cfg["hearRunning"]), brain.hear_mult(), how, best])
	_check(reach["wrench"] > 1.0 and reach["wrench"] < reach["hands"] * 0.5, "the wrench is not clearly quieter: %s" % reach)

func _run() -> void:
	await _pgr()
	await _hearing()
	DirAccess.remove_absolute("user://save.json")
	print("SCRAP UNSCREW OK" if _bad == 0 else "SCRAP UNSCREW FAIL: %d checks" % _bad)
	quit(0 if _bad == 0 else 1)
