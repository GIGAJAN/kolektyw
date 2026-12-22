# The sounds of the title stairwell (#689): the bulb and the wind play, a switched fuse clicks, and nothing is left playing
# once the stairwell goes deaf or away. How it sounds is for a person to judge.
#   godot --headless --path godot -s res://test/title_sounds.gd --fixed-fps 60  -> "TITLE SOUNDS OK"
extends SceneTree

const MenuSounds := preload("res://scripts/menu_sounds.gd")

var _failed := false

func _initialize() -> void:
	_run.call_deferred()

func _fail(reason: String) -> void:
	print("TITLE SOUNDS FAIL: %s" % reason)
	_failed = true

func _playing(s: Node) -> Array:
	return s.players.keys().filter(func(n: String) -> bool: return (s.players[n] as AudioStreamPlayer).playing)

func _run() -> void:
	await process_frame
	MenuSounds.force = true  # headless has no sound card; the dummy driver still runs the players
	var menu := root.get_node("Menu")
	menu.call("open_title")
	await process_frame
	var stair: Control = menu.get("_stair")
	var s: Node = stair.sounds
	print("  ready: %s" % str(_playing(s)))
	if _playing(s) != ["hum", "wind"]:
		_fail("hum and wind should play")
	for n: String in s.players:
		var w: AudioStreamWAV = MenuSounds.stream(n)
		print("  %-5s %.2f s, loop %s, %.1f dB" % [n, w.get_length(), w.loop_mode != AudioStreamWAV.LOOP_DISABLED, s.players[n].volume_db])
		if w.get_length() <= 0.0 or (n in MenuSounds.LOOPS) != (w.loop_mode != AudioStreamWAV.LOOP_DISABLED):
			_fail("%s is empty or loops wrongly" % n)
	menu.call("_settings_screen")
	await process_frame
	if not _playing(s).has("door") or not _playing(s).has("hum"):
		_fail("opening the cabinet: %s" % str(_playing(s)))
	var switch := ""
	for c: Dictionary in stair.screen.controls:
		if c["kind"] != "button" and c["kind"] != "text":
			switch = c["id"]
	stair.screen.changed.emit(switch)
	print("  '%s' changed: %s" % [switch, str(_playing(s))])
	if not _playing(s).has("click"):
		_fail("no click for a changed value")
	stair.walk_back()
	if not _playing(s).has("step"):
		_fail("no step walking back")
	stair.set_active(false)
	print("  deaf: %s" % str(_playing(s)))
	if not _playing(s).is_empty():
		_fail("still playing after set_active(false): %s" % str(_playing(s)))
	stair.set_active(true)
	if _playing(s) != ["hum", "wind"]:
		_fail("the loops do not come back")
	var players: Array = s.players.values()
	var holder := stair.get_parent()
	holder.remove_child(stair)  # out of the tree, as when the game starts
	if players.any(func(p: AudioStreamPlayer) -> bool: return p.playing):
		_fail("still playing outside the tree")
	holder.add_child(stair)
	menu.call("_close")
	await process_frame
	if players.any(func(p: Variant) -> bool: return is_instance_valid(p)):
		_fail("sound players outlive the menu")
	if not _failed:
		print("TITLE SOUNDS OK")
	quit(1 if _failed else 0)
