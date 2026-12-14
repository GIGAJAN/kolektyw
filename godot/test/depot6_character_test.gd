# Depot 6 character map (#492): per-building dirt weights land where the data says, the globals are on only in depot 6.
#   godot --headless --path godot -s res://test/depot6_character_test.gd
# Prints "DEPOT6_CHARACTER OK" (exit 0) or "DEPOT6_CHARACTER FAIL: <reason>" (exit 1).
extends SceneTree

var _fails: Array[String] = []

func _check(ok: bool, why: String) -> void:
	if not ok:
		_fails.append(why)

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _run() -> void:
	_check(not Depot6Character.on, "place_char_on should start at 0")
	var cellar := load("res://scenes/places/cellar.tscn") as PackedScene
	if cellar != null:
		var c := cellar.instantiate()
		root.add_child(c)
		await process_frame
		_check(not Depot6Character.on, "the cellar must not switch the character map on")
		c.queue_free()
		await process_frame
	var packed := load("res://scenes/places/depot6.tscn") as PackedScene
	var d := packed.instantiate()
	root.add_child(d)
	await process_frame
	_check(Depot6Character.on and Depot6Character.image != null, "depot 6 should install the map")
	if Depot6Character.image != null:
		var img := Depot6Character.image
		var r := Depot6Character.rect
		_check(img.get_width() > 300 and img.get_height() > 300, "map too small")
		var lak := Depot6Character.sample(img, r, -61.0, 27.0)  # lakiernia
		_check(lak.b > 0.5 and lak.a > 0.9, "lakiernia: paint %.2f indoor %.2f" % [lak.b, lak.a])
		var lok := Color(0, 0, 0, 0)  # halaLok: soot everywhere, oil as dashes along track t5 (z 60.5): take the strongest
		for i in 40:
			var p := Depot6Character.sample(img, r, -70.0 + i * 0.5, 60.5)
			lok = Color(p.r, maxf(lok.g, p.g), 0, 1)
		_check(lok.r > 0.3 and lok.g > 0.3, "halaLok: soot %.2f oil %.2f" % [lok.r, lok.g])
		var bur := Depot6Character.sample(img, r, -80.0, 146.0)  # biuro
		_check(bur.r < 0.05 and bur.g < 0.05 and bur.b < 0.05 and bur.a > 0.9, "biuro should be clean and indoor: %s" % bur)
		var lot := Depot6Character.sample(img, r, 1.0, 52.0)  # placWoz, a lot
		_check(lot.a < 0.1, "a lot is outdoor: A %.2f" % lot.a)
		var forge := Depot6Character.sample(img, r, -33.0, 82.0)  # kuznia, at the furnace
		_check(forge.r > 0.9, "kuznia soot %.2f" % forge.r)
		var cold := Depot6Character.sample(img, r, 80.0, 150.0)  # empty corner, far from everything
		_check(cold.r + cold.g + cold.b + cold.a < 0.01, "an empty corner should be blank: %s" % cold)
	d.queue_free()
	await process_frame
	_check(not Depot6Character.on, "leaving depot 6 should switch the map off")
	if _fails.is_empty():
		print("DEPOT6_CHARACTER OK")
		quit(0)
	else:
		print("DEPOT6_CHARACTER FAIL: ", "; ".join(_fails))
		quit(1)
