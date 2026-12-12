# Headless test of the shared wear toolkit (wear_kit.gd) and the raggedy UI helpers (ragged_ui.gd).
#   godot --headless --path godot -s res://test/wear_kit_test.gd
# Prints "WEAR_KIT OK" (exit 0) or "WEAR_KIT FAIL: <reason>" (exit 1).
extends SceneTree

func _initialize() -> void:
	var a := WearKit.base_texture("concrete", 64, 5).get_image()
	var b := WearKit.base_texture("concrete", 64, 5).get_image()
	var c := WearKit.base_texture("concrete", 64, 6).get_image()
	if a.get_data() != b.get_data():
		return _fail("same seed gave different pixels")
	if a.get_data() == c.get_data():
		return _fail("different seed gave the same pixels")
	for kind in ["concrete", "rust", "wood", "paint_green", "paper"]:
		var im := WearKit.base_texture(kind, 64, 3).get_image()
		var lo := 1.0
		var hi := 0.0
		for y in 64:
			for x in 64:
				var v := im.get_pixel(x, y).v
				lo = minf(lo, v)
				hi = maxf(hi, v)
		if hi - lo < 0.05:
			return _fail("%s is nearly flat (spread %.3f)" % [kind, hi - lo])
	var t := Image.create(160, 40, false, Image.FORMAT_RGBA8)
	WearKit.stencil_text(t, "Złom ŻĄĘ 12", Vector2(4, 12), 21.0, 9)
	var t2 := Image.create(160, 40, false, Image.FORMAT_RGBA8)
	WearKit.stencil_text(t2, "Złom ŻĄĘ 12", Vector2(4, 12), 21.0, 9)
	var painted := 0
	for y in 40:
		for x in 160:
			if t.get_pixel(x, y).a > 0.0:
				painted += 1
	if painted < 100:
		return _fail("stencil_text painted only %d pixels" % painted)
	if t.get_data() != t2.get_data():
		return _fail("stencil_text is not deterministic")
	var pts: Array[Vector2] = [Vector2(10, 4)]
	var r := Image.create(32, 64, false, Image.FORMAT_RGBA8)
	r.fill(Palette.CONCRETE)
	var before := r.get_data()
	WearKit.rust_streaks(r, pts, 1)
	WearKit.edge_chips(r, Palette.RUST, 1, 4.0, 1.0)
	WearKit.grime(r, 1)
	WearKit.scratches(r, Rect2i(0, 0, 32, 64), 1, 3)
	if r.get_data() == before:
		return _fail("rust/chips/grime/scratches changed nothing")
	var sheet := RaggedUI.paper_sheet(2)
	var ui: Array = [sheet, RaggedUI.tape_label("TEST", 3), RaggedUI.plate(120, 40, 4), RaggedUI.tape_measure_bar(0.5), RaggedUI.marker_underline(0, 80, 10)]
	for n in ui:
		if n == null:
			return _fail("a RaggedUI helper returned null")
		root.add_child(n)
	await process_frame
	for n in ui:
		n.queue_free()
	print("WEAR_KIT OK")
	quit(0)

func _fail(why: String) -> void:
	print("WEAR_KIT FAIL: ", why)
	quit(1)
