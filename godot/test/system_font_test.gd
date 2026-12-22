# No screen falls back to the computer's own fonts (#690): no script builds a system font or asks for the engine's default
# one, and the shared tape / paper helpers hand out the game's font.
#   godot --headless --path godot -s res://test/system_font_test.gd
# Prints "NO SYSTEM FONT OK" (exit 0) or "NO SYSTEM FONT FAIL: <reason>" (exit 1).
extends SceneTree

const BANNED: Array[String] = ["SystemFont", "ThemeDB.fallback_font"]

var _scanned := 0
var _found: Array[String] = []

func _initialize() -> void:
	_scan("res://scripts")
	var body: Font = load("res://scripts/pixel_font.gd").body()
	if load("res://scripts/hud_tape.gd").marker_font() != body:
		_found.append("HudTape.marker_font() is not the game's font")
	var tape: Control = load("res://scripts/ragged_ui.gd").tape_label("Test")
	if (tape.get_child(0) as Label).get_theme_font("font") != body:
		_found.append("RaggedUI.tape_label() without a font is not the game's font")
	tape.free()
	if _scanned < 100:
		_found.append("only %d scripts scanned" % _scanned)
	if _found.is_empty():
		print("NO SYSTEM FONT OK (%d scripts)" % _scanned)
		quit(0)
	else:
		print("NO SYSTEM FONT FAIL: %s" % "; ".join(_found))
		quit(1)

func _scan(dir: String) -> void:
	for f in DirAccess.get_files_at(dir):
		if not f.ends_with(".gd"):
			continue
		_scanned += 1
		var code := FileAccess.get_file_as_string(dir + "/" + f)
		for bad in BANNED:
			if code.contains(bad):
				_found.append("%s/%s uses %s" % [dir, f, bad])
	for d in DirAccess.get_directories_at(dir):
		_scan(dir + "/" + d)
