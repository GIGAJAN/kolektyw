# The PS1 picture (retro_pass.gd) per place (#660): depot 6 has its own fatter picture, every other place keeps the common numbers.
#   godot --headless --path godot -s res://test/retro_pass_test.gd      prints "RETRO_PASS OK"
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const RetroPass := preload("res://scripts/retro_pass.gd")

var _fails := 0

func _initialize() -> void:
	_run()

func _check(ok: bool, what: String) -> void:
	if not ok:
		_fails += 1
		print("FAIL: " + what)

func _run() -> void:
	var base: Dictionary = GameData.load_data("retro")["RETRO"]
	# small picture height per window height, common numbers: what the game had before #660
	var common := {720.0: 432, 768.0: 461, 1080.0: 648, 1440.0: 720, 2160.0: 720}
	for h: float in common:
		_check(RetroPass.small_height(h, RetroPass.for_place(base, "cellar")) == common[h], "common picture at window %d changed" % h)
		_check(RetroPass.small_height(h, RetroPass.for_place(base, "depot6")) == 320, "depot 6 picture at window %d is not 320 lines" % h)
	_check(RetroPass.small_height(240.0, RetroPass.for_place(base, "depot6")) == 240, "a window smaller than the picture must keep its own pixels")
	# the real scenes find their own numbers
	for id: String in ["cellar", "courtyard", "depot6"]:
		var scene := (load("res://scenes/places/%s.tscn" % id) as PackedScene).instantiate()
		var passes := scene.find_children("*", "CanvasLayer", true, false).filter(func(n: Node) -> bool: return n.get_script() == RetroPass)
		_check(passes.size() == 1, "%s has %d retro passes" % [id, passes.size()])
		for p: Node in passes:
			var cfg := RetroPass.for_place(base, (p.owner as Node).scene_file_path.get_file().get_basename())
			var fat := id == "depot6"
			print("%-9s %d lines at 1080, levels %d, dither %.2f" % [id, RetroPass.small_height(1080.0, cfg), cfg["levels"], cfg["dither"]])
			_check(int(cfg["levels"]) == (20 if fat else 32) and is_equal_approx(cfg["dither"], 0.8 if fat else 0.55), "%s has the wrong colour levels or dither" % id)
		scene.free()
	print("RETRO_PASS OK" if _fails == 0 else "RETRO_PASS FAIL: %d" % _fails)
	quit(0 if _fails == 0 else 1)
