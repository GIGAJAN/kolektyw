# The crowbar from the kiosk (#1212): bought for its price it really opens a lid of the car park in 4 s instead of 12 s, both prompts
# speak of it, and its card promises just that. The tools that do nothing yet are not on sale.
#   godot --headless --path godot --fixed-fps 60 -s res://test/crowbar_kiosk_test.gd        prints "CROWBAR KIOSK OK"
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const Shop := preload("res://scripts/shop_logic.gd")
# Hidden on purpose: no script reads them. Whoever makes one work puts it in shop.json and takes it off this list.
const HIDDEN := ["wrench", "bolt_cutters", "voltage_tester"]

var _bad := 0
var _gs: Node
var _player: CharacterBody3D

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	root.get_node("Places").autostart = false
	_gs = root.get_node("GameState")
	_run.call_deferred()

func _check(ok: bool, what: String) -> void:
	if not ok:
		_bad += 1
		print("CROWBAR KIOSK FAIL: ", what)

func _wait(seconds: float) -> void:
	for i in roundi(seconds * 60.0):
		await physics_frame
		await process_frame

func _look_at(aim: Vector3) -> void:
	_player.velocity = Vector3.ZERO
	_player.global_position = aim + Vector3(0, 0.03, 0.9)
	_player.rotation = Vector3.ZERO
	_player.reset_physics_interpolation()
	await _wait(0.6)
	var eye: Vector3 = (_player.get_node("Head/Camera3D") as Node3D).global_position
	var pitch := atan2(aim.y - eye.y, 0.9)
	(_player.get_node("Head") as Node3D).rotation.x = pitch
	_player.set("_pitch", pitch)
	await _wait(0.3)

func _prompt() -> String:
	var a: Variant = _player.get_node("Interactor").get("aimed")
	return "" if a == null else String(a.prompt_text)

# Holds E until the lid is off: seconds, or -1.
func _prise(lid: Node3D) -> float:
	var frames := 0
	Input.action_press("interact")
	while not lid.open and frames < 14 * 60:
		await physics_frame
		await process_frame
		frames += 1
	Input.action_release("interact")
	await _wait(0.2)
	return frames / 60.0 if lid.open else -1.0

func _run() -> void:
	_gs.reset_state()
	for id: String in HIDDEN:
		_check(not Shop.ids().has(id) and Shop.buy(_gs, id) == "unknown", "%s is on sale and does nothing" % id)
	var spots: Dictionary = GameData.load_data("manhole_spots")
	var desc := String(Shop.tool("crowbar")["desc"])
	_check(desc.contains("w %d sekundy zamiast %d" % [int(spots["seconds"]["crowbar"]), int(spots["seconds"]["hands"])]), "the card promises something else: %s" % desc)

	root.get_node("Places").current = "carpark"
	var place := (load("res://scenes/places/carpark.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(place)
	current_scene = place
	await _wait(1.0)
	_player = place.get_node("Player")
	place.get_node("Guards").process_mode = Node.PROCESS_MODE_DISABLED  # nobody interrupts
	var lids := place.get_children().filter(func(n: Node) -> bool: return String(n.name).begins_with("Manhole_"))

	await _look_at(lids[0].global_position + Vector3.UP * 0.04)
	_check(_prompt().contains("gołymi rękami") and _prompt().contains("łomem"), "bare hands: '%s'" % _prompt())
	var hands := await _prise(lids[0])

	_gs.state["money"] = 299
	_check(Shop.buy(_gs, "crowbar") == "money", "sold for 299")
	_gs.state["money"] = 300
	_check(Shop.buy(_gs, "crowbar") == "" and int(_gs.state["money"]) == 0 and _gs.state["tools"] == ["crowbar"], "buying: money %s, tools %s" % [_gs.state["money"], _gs.state["tools"]])
	await _look_at(lids[1].global_position + Vector3.UP * 0.04)
	_check(_prompt().contains("łom") and not _prompt().contains("rękami"), "with the crowbar: '%s'" % _prompt())
	var bar := await _prise(lids[1])
	print("lid: bare hands %.2f s, crowbar from the kiosk %.2f s" % [hands, bar])
	_check(absf(hands - 12.0) < 0.1 and absf(bar - 4.0) < 0.1, "times %.2f / %.2f" % [hands, bar])
	DirAccess.remove_absolute("user://save.json")
	if _bad == 0:
		print("CROWBAR KIOSK OK")
	quit(mini(_bad, 1))
