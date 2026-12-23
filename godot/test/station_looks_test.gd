# The looks of the stations (#1050): every painted sheet equals a fresh bake and has at most 24 colours; the meter's green stretch
# is exactly the minigame's zone; level 2 shows on all four stations as soon as it is saved, and level 1 shows nothing new.
#   godot --headless --path godot -s res://test/station_looks_test.gd
# Prints "STATION LOOKS OK" (exit 0) or "STATION LOOKS FAIL: <reason>" (exit 1).
extends SceneTree

const Bench := preload("res://scripts/bench_art.gd")
const PAINTERS := ["res://scripts/bench_art.gd", "res://scripts/scrap_art.gd", "res://scripts/station_upgrade_art.gd", "res://scripts/plots/plots_cart_note_art.gd"]
const IDS := {"Stove": "stove", "StripBench": "strippingBench", "ElectronicsBench": "electronicsBench", "ScrapStation": "scrapStation"}

var _bad := 0

func _initialize() -> void:
	_run.call_deferred()

func _check(ok: bool, why: String) -> void:
	if not ok:
		_bad += 1
		print("STATION LOOKS FAIL: ", why)

func _run() -> void:
	for path: String in PAINTERS:
		var art: GDScript = load(path)
		for n: String in art.get("NAMES"):
			var baked := Image.load_from_file(ProjectSettings.globalize_path(String(art.get("DIR")) + n + ".png"))
			var fresh: Image = art.call("paint", n)
			baked.convert(Image.FORMAT_RGBA8)
			_check(baked.get_data() == fresh.get_data(), "%s.png is not a fresh bake of %s" % [n, path])
			var seen := {}
			for y in fresh.get_height():
				for x in fresh.get_width():
					if fresh.get_pixel(x, y).a > 0.5:
						seen[fresh.get_pixel(x, y).to_html(false)] = true
			_check(seen.size() <= 24, "%s has %d colours" % [n, seen.size()])
	_scale([0.58, 0.8])
	_scale([0.525, 0.855])
	await _levels()
	if _bad == 0:
		print("STATION LOOKS OK")
	quit(1 if _bad else 0)

# Along the middle of the painted arc: green pixels only inside the zone, and right up to both its ends.
func _scale(zone: Array) -> void:
	var face := Image.load_from_file(ProjectSettings.globalize_path(Bench.DIR + "dial.png"))
	face.convert(Image.FORMAT_RGBA8)
	var img := Bench.scale(face, zone)
	var greens := Bench.GREENS.map(func(c: Color) -> String: return c.to_html(false))
	var lo := 1.0
	var hi := 0.0
	for y in img.get_height():
		for x in img.get_width():
			if img.get_pixel(x, y).to_html(false) in greens:
				var d := Vector2(x + 0.5, y + 0.5) / 2000.0 - Bench.HUB
				var v := (atan2(d.x, -d.y) + Bench.SWING) / (2.0 * Bench.SWING)
				lo = minf(lo, v)
				hi = maxf(hi, v)
	_check(absf(lo - float(zone[0])) < 0.02 and absf(hi - float(zone[1])) < 0.02, "zone %s is painted %.3f..%.3f" % [zone, lo, hi])

func _levels() -> void:
	root.get_node("Places").set("autostart", false)
	var gs := root.get_node("GameState")
	gs.call("reset_state")
	var place := (load("res://scenes/places/cellar.tscn") as PackedScene).instantiate()
	root.add_child(place)
	current_scene = place
	var hosted: Node3D = (load("res://scripts/scrap_station.gd") as GDScript).new()
	hosted.set("with_model", true)
	place.add_child(hosted)
	var prop := hosted.get_node("AnvilProp/Look") as MeshInstance3D
	var plain := prop.mesh.get_faces().size()
	for level: int in [1, 2]:
		for id: String in IDS.values():
			gs.get("state")["upgrades"][id] = level
		await create_timer(0.8).timeout
		for n: String in IDS:
			var s := place.get_node(n)
			var shown: bool = s.get("fire").get("_brick") != null if n == "Stove" else s.has_node("LevelTwo")
			_check(shown == (level == 2), "%s at level %d: the bought thing %s" % [n, level, "shows" if shown else "does not show"])
		_check((prop.mesh.get_faces().size() > plain) == (level == 2), "the hosted anvil at level %d" % level)
