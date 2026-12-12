# Headless test of the sound pack: every sound in data/sfx.json has loadable .wav files, and calling Sfx does not
# error (it plays nothing in --headless).
#   godot --headless --path godot -s res://test/sfx_test.gd
# Prints "SFX OK" (exit 0) or "SFX FAIL: <reason>" (exit 1).
extends SceneTree

const Sfx := preload("res://scripts/sfx.gd")
const GameData := preload("res://scripts/game_data.gd")

func _initialize() -> void:
	var sounds := GameData.load_data("sfx")["SFX"]["sounds"] as Dictionary
	for name in sounds:
		var cfg := sounds[name] as Dictionary
		for f in cfg["files"]:
			var path := "res://places/%s/sounds/%s.wav" % [cfg["dir"], f]
			var st := load(path) as AudioStreamWAV
			if st == null or st.get_length() < 0.05:
				_fail("%s did not load or is too short" % path)
				return
		if Sfx.stream(String(name)) == null:
			_fail("Sfx.stream(%s) is null" % name)
			return
		Sfx.play(String(name), 0.5)  # a no-op in headless; must not error
	var holder := Node3D.new()
	root.add_child(holder)
	Sfx.play_at(holder, "hatch", 0.6)
	Sfx.stop_loop(Sfx.loop_at(holder, "stoveRoar", 0.5))
	print("SFX OK")
	quit(0)

func _fail(why: String) -> void:
	print("SFX FAIL: ", why)
	quit(1)
