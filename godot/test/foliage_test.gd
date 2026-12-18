# PS1 foliage atlas (#558): deterministic, the committed png equals a fresh bake, hard alpha, only palette colours, ragged (holes + cut edge).
#   godot --headless --path godot -s res://test/foliage_test.gd     prints "FOLIAGE OK" or "FOLIAGE FAIL: <reason>"
extends SceneTree

func _initialize() -> void:
	var fails: Array[String] = []
	var cfg := FoliageAtlas.config()
	var a := FoliageAtlas.paint(cfg)
	if a.get_data() != FoliageAtlas.paint(cfg).get_data():
		fails.append("same seed gave different pixels")
	var n := int(cfg["tile"])
	var vs: Array = cfg["variants"]
	if a.get_width() != n * vs.size() or a.get_height() != n:
		fails.append("atlas is %dx%d" % [a.get_width(), a.get_height()])
	var committed := Image.load_from_file(ProjectSettings.globalize_path(FoliageAtlas.PNG_PATH))
	if committed == null or committed.get_data() != a.get_data():
		fails.append("committed bush_atlas.png differs from a fresh bake (run tools/bake_foliage.gd)")
	var consts := (Palette as GDScript).get_script_constant_map()
	var allowed := {}
	for v in vs:
		for nm in v["palette"]:
			allowed[(consts[String(nm)] as Color).to_html(false)] = true
	allowed[(consts[String(cfg["twig"])] as Color).to_html(false)] = true
	for i in vs.size():
		var solid := 0
		var bottom_solid := 0
		var seen := {}
		for y in n:
			for x in n:
				var c := a.get_pixel(i * n + x, y)
				if c.a != 0.0 and c.a != 1.0:
					fails.append("tile %d has a half-transparent pixel" % i)
					break
				if c.a == 1.0:
					solid += 1
					seen[c.to_html(false)] = true
					if not allowed.has(c.to_html(false)):
						fails.append("tile %d has a colour outside the palette: %s" % [i, c.to_html(false)])
						break
					if y == n - 1:
						bottom_solid += 1
		var share := float(solid) / (n * n)
		var weed: bool = String(vs[i].get("kind", "")) == "weed"
		if share < (0.08 if weed else 0.25) or share > (0.4 if weed else 0.7):
			fails.append("tile %d covers %.2f of the card (want 0.25..0.7: ragged, see-through)" % [i, share])
		if seen.size() < 4:
			fails.append("tile %d uses only %d colours" % [i, seen.size()])
		if bottom_solid == 0:
			fails.append("tile %d has nothing on the bottom row (no foot in the grass)" % i)
	if fails.is_empty():
		print("FOLIAGE OK")
		quit(0)
	else:
		for f in fails:
			print("FOLIAGE FAIL: ", f)
		quit(1)
