# Headless guard of two team rules, read straight from the .gd source files (#515).
#   godot --headless --path godot -s res://test/rules_test.gd
# Prints "RULES OK" (exit 0) or "RULES FAIL: <reason>" (exit 1). Every hit is listed either way.
#
# Rule 1 (docs/GODOT_MULTIPLAYER.md §2): game state changes only through GameState's functions,
#   never by writing GameState.state[...] from another file. Then multiplayer hooks into one place.
# Rule 2 (CLAUDE.md, MOODBOARD.md): colours come from palette.gd, not hex codes typed into a script.
#
# Old hex colours that were already there when this test was added are counted in HEX_BASELINE:
# a file may keep that many, but not add more. Moving a colour into palette.gd? Lower its number here.
# godot/tools/ (texture bakers that copy the JS archive) and godot/test/ are not checked.
extends SceneTree

const ROOTS := ["res://scripts", "res://scenes"]
const STATE_OWNER := "res://scripts/save_state.gd"
const PALETTE := "res://scripts/palette.gd"
const HEX_BASELINE := {
	"res://scripts/cable_run.gd": 9,
	"res://scripts/player.gd": 1,
	"res://scripts/torch.gd": 1,
}

var _state_write := RegEx.new()
var _hex := RegEx.new()

func _initialize() -> void:
	# A write: assignment (=, +=, ...) to state or one of its keys, or a mutating call on it.
	# Reads and == comparisons pass. (Copying state into a variable first is not caught: don't.)
	_state_write.compile("GameState\\.state\\s*(=(?!=)|\\[.*\\]\\s*[-+*/]?=(?!=)|.*\\.(append|append_array|erase|clear|merge|push_back|push_front|pop_back|pop_front|pop_at|remove_at|insert|sort|sort_custom|assign|resize|fill)\\()")
	_hex.compile("Color\\(\\s*\"#?[0-9a-fA-F]{3,8}\"\\s*\\)|Color\\.html\\(|Color\\.hex(64)?\\(|Color\\(\\s*0x")
	var files: Array[String] = []
	for root in ROOTS:
		_collect(root, files)
	var state_hits: Array[String] = []
	var hex_count := {}
	var hex_lines := {}
	for path in files:
		var lines := FileAccess.get_file_as_string(path).split("\n")
		for i in lines.size():
			var line: String = lines[i]
			if line.strip_edges().begins_with("#"):
				continue  # comments may talk about the rule
			if path != STATE_OWNER and _state_write.search(line):
				state_hits.append("%s:%d  %s" % [path, i + 1, line.strip_edges()])
			if path != PALETTE and _hex.search(line):
				hex_count[path] = int(hex_count.get(path, 0)) + 1
				hex_lines[path] = hex_lines.get(path, []) + ["%s:%d  %s" % [path, i + 1, line.strip_edges()]]
	var fails: Array[String] = []
	for hit in state_hits:
		print("STATE WRITE  " + hit)
	if not state_hits.is_empty():
		fails.append("%d write(s) to GameState.state outside save_state.gd: add a function to GameState and call it" % state_hits.size())
	for path in hex_count:
		var allowed := int(HEX_BASELINE.get(path, 0))
		var tag := "HEX (old)" if hex_count[path] <= allowed else "HEX NEW"
		for l in hex_lines[path]:
			print("%s  %s" % [tag, l])
		if hex_count[path] > allowed:
			fails.append("%s has %d hex colour(s), allowed %d: use a palette.gd constant (add one to palette.gd and MOODBOARD.md if needed)" % [path, hex_count[path], allowed])
	print("checked %d files: %d state writes, %d hex colours outside palette.gd" % [files.size(), state_hits.size(), hex_count.values().reduce(func(a, b): return a + b, 0)])
	if fails.is_empty():
		print("RULES OK")
		quit(0)
	else:
		print("RULES FAIL: " + "; ".join(fails))
		quit(1)

func _collect(dir_path: String, out: Array[String]) -> void:
	var dir := DirAccess.open(dir_path)
	if dir == null:
		return
	for f in dir.get_files():
		if f.ends_with(".gd"):
			out.append(dir_path.path_join(f))
	for d in dir.get_directories():
		_collect(dir_path.path_join(d), out)
