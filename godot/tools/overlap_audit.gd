# Lists solids that pass into each other on a map (#653). Only reports; nothing in the game changes.
#   godot --headless --path godot -s res://tools/overlap_audit.gd -- <depot|depot6|cellar|courtyard> [out_dir] [stats]
# Writes <out_dir>/overlap_<map>.md and .json (default user://overlap_audit/). "stats" stops after the mesh counts.
# Not covered: things that move or appear during play (guards, hands, random loot, elevator stages).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const Audit := preload("res://scripts/overlap_audit_lib.gd")

var _scene: Node
var _map := ""
var _out := "user://overlap_audit"
var _stats_only := false
var _frames := 0

func _initialize() -> void:
	var a := Array(OS.get_cmdline_user_args())
	if a.has("stats"):
		_stats_only = true
		a.erase("stats")
	if a.is_empty():
		print("usage: overlap_audit.gd -- <map> [out_dir] [stats]")
		quit(1)
		return
	_map = a[0]
	if a.size() > 1:
		_out = a[1]
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	_scene = (load("res://scenes/places/%s.tscn" % _map) as PackedScene).instantiate()
	root.add_child(_scene)

func _process(_d: float) -> bool:
	_frames += 1
	if _frames == 10 and _scene != null:
		_run()
		quit(0)
	return false

func _run() -> void:
	var t0 := Time.get_ticks_msec()
	var audit := Audit.new(GameData.load_data("overlap_audit"), _map)
	# Depot 6 hides hall interiors far from the player (Depot6Cells); audit them all.
	var force := []
	if "cells" in _scene:
		for c in _scene.get("cells").cells:
			force.append(c["interior"])
	audit.collect(_scene, force)
	var s: Dictionary = audit.stats
	print("STATS %s meshes=%d triangles=%d islands=%d closed=%d most_islands_in_one_mesh=%d (%s) multimeshes=%d instances=%d" % [
		_map, s["meshes"], s["triangles"], s["islands"], s["closed"], s["max_islands"], s["max_islands_at"], s["multi_meshes"], s["multimesh_instances"]])
	if _stats_only:
		return
	var res := audit.run(true)
	var secs := (Time.get_ticks_msec() - t0) / 1000.0
	DirAccess.make_dir_recursive_absolute(_out)
	var c: Dictionary = res["counts"]
	var hits: Array = res["hits"]
	var data := {"map": _map, "stats": s, "counts": c, "time_s": secs, "hits": hits, "vegetation": res["vegetation"], "contained": res["contained"], "unchecked": res["unchecked"]}
	_write("%s/overlap_%s.json" % [_out, _map], JSON.stringify(data, " "))
	var md := "# Overlap audit: %s\n\n%s\n\n%s\n\n## Passing into each other (%d)\n\n" % [_map, JSON.stringify(s), JSON.stringify(c), hits.size()]
	md += _table(hits)
	md += "\n## Foliage through a solid thing, to judge by eye (%d)\n\n" % res["vegetation"].size()
	md += _table(res["vegetation"])
	md += "\n## Wholly inside a much bigger solid (%d)\n\n" % res["contained"].size()
	md += _table(res["contained"])
	md += "\n## Box overlap only, not checked exactly (limit hit) (%d)\n\n" % res["unchecked"].size()
	for u in res["unchecked"]:
		md += "- %s  x  %s at %s\n" % [_esc(u["a"]), _esc(u["b"]), _xyz(u["point"])]
	_write("%s/overlap_%s.md" % [_out, _map], md)
	for i in mini(15, hits.size()):
		var h: Dictionary = hits[i]
		print("%2d | %.1f cm | %s | %s x %s" % [i + 1, h["depth_cm"], _xyz(h["point"]), h["a"], h["b"]])
	print("COUNTS %s %s contained=%d vegetation=%d" % [_map, JSON.stringify(c), res["contained"].size(), res["vegetation"].size()])
	print("OUT %s" % ProjectSettings.globalize_path("%s/overlap_%s.md" % [_out, _map]))
	print("OVERLAP %s pairs=%d worst_cm=%.1f checked=%d skipped=%d time_s=%.1f" % [
		_map, hits.size(), hits[0]["depth_cm"] if not hits.is_empty() else 0.0, c["checked"], c["unchecked"], secs])

func _table(rows: Array) -> String:
	var t := "| # | map | object A | object B | x y z | depth cm | A pts in B / B in A | box A | box B |\n|---|---|---|---|---|---|---|---|---|\n"
	for i in rows.size():
		var h: Dictionary = rows[i]
		t += "| %d | %s | %s | %s | %s | %.1f%s | %d / %d | %s | %s |\n" % [i + 1, _map, _esc(h["a"]), _esc(h["b"]), _xyz(h["point"]),
			h["depth_cm"], " (partial)" if h["partial"] else "", h["a_in_b"], h["b_in_a"], _xyz(h["a_size"]), _xyz(h["b_size"])]
	return t

func _xyz(p: Array) -> String:
	return "%.2f %.2f %.2f" % [p[0], p[1], p[2]]

func _esc(s: String) -> String:
	return s.replace("|", "\\|")

func _write(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	if f == null:
		push_error("cannot write " + path)
		return
	f.store_string(text)
