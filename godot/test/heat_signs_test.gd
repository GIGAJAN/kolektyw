# Headless test of the neighbours' signs and the search protocol (#683: heat_signs.gd, raid_protocol.gd, police_raid.gd):
#  - at every Heat threshold of heat_logic.gd exactly the signs of that level are there, and no tape strip is;
#  - over a minute the right visitor comes to the windows, and at each level there is something to see within 5 seconds;
#  - after a raid the protocol lists exactly what is gone from the stash (counted here, not read from the report), on several
#    sheets when it does not fit on one; E turns the sheets and puts it down, the game goes on, the camera is the player's again;
#  - it lies there and can be read again, also after leaving and coming back, and is gone after a sleep;
#  - the baked pictures equal a fresh bake.
#   godot --headless --path godot -s res://test/heat_signs_test.gd
# Prints "HEAT_SIGNS OK ..." (exit 0) or "HEAT_SIGNS FAIL: <reason>" (exit 1).
extends SceneTree

const Heat := preload("res://scripts/heat_logic.gd")
const Signs := preload("res://scripts/heat_signs.gd")
const SignsArt := preload("res://scripts/heat_signs_art.gd")
const Protocol := preload("res://scripts/raid_protocol.gd")
const Form := preload("res://scripts/raid_protocol_art.gd")
const Data := preload("res://scripts/game_data.gd")
const Tape := preload("res://scripts/hud_tape.gd")

var _frames := 0
var _place: Node
var _gs: Node
var _raid: Node
var _step := 0
var _wait := 0
var _done := false

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	var places := root.get_node_or_null("Places")
	if places != null:
		places.autostart = false
		places.current = "cellar"
	_gs = root.get_node("GameState")
	_gs.reset_state()
	_enter()

func _enter() -> void:
	_place = (load("res://scenes/places/cellar.tscn") as PackedScene).instantiate()
	root.add_child(_place)
	current_scene = _place
	_raid = _place.get_node("PoliceRaid")

func _fail(why: String) -> bool:
	if not _done:
		print("HEAT_SIGNS FAIL: ", why)
		quit(1)
	_done = true
	return true

func _key(code: Key) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.pressed = true
	_raid._input(e)

func _process(_delta: float) -> bool:
	_frames += 1
	if _done or _frames < 4:
		return _done
	if _wait > 0:
		_wait -= 1
		return false
	_step += 1
	match _step:
		1: return _levels()
		2: return _pictures()
		3: return _raid_one_sheet()
		4: return _read_and_close()
		5: return _after_leaving()
		6: return _after_sleep()
		7: return _long_list()
	print("HEAT_SIGNS OK (4 levels, %d windows, protocol = what is gone)" % _raid.signs.windows.size())
	_done = true
	quit(0)
	return true

func _levels() -> bool:
	var signs: Node = _raid.signs
	if signs == null or signs.windows.size() != 2:
		return _fail("expected the signs and two windows")
	var cfg: Dictionary = Data.load_data("heat_signs")["HEAT_SIGNS"]
	# Heat on both sides of every threshold: level, notes, slip, chalk
	for q: Array in [[0, 0], [24, 0], [25, 1], [49, 1], [50, 2], [74, 2], [75, 3], [100, 3], [60, 2], [10, 0]]:
		_gs.state["heat"] = float(q[0])
		var lv := int(q[1])
		if int(Heat.mood(float(q[0]))["tier"]) != lv:
			return _fail("heat_logic changed: %d is level %s" % [q[0], Heat.mood(float(q[0]))])
		signs.hold(3.0)
		var got := [signs.level, signs.slip.visible, signs.chalk.visible, signs.notes["smell"].visible, signs.notes["see"].visible, signs.spill.visible]
		var want := [lv, lv >= 1, lv >= 2, lv >= 1, lv == 3, lv == 3]
		if got != want:
			return _fail("Heat %d: signs %s, expected %s" % [q[0], got, want])
		if signs.notes["see"].get_node("Read").enabled != (lv == 3):
			return _fail("Heat %d: the hidden note can be read" % q[0])
		var seen := {}
		var first := -1.0
		var lit := 0
		var blue := 0
		var tug := 0
		for i in 600:
			signs.hold(i * 0.1)
			var s: Dictionary = Signs.at(lv, i * 0.1, cfg, 2)
			for k in 2:
				if s["windows"][k]["who"] != "":
					seen[s["windows"][k]["who"]] = true
					if first < 0.0:
						first = i * 0.1
				if signs.glass[k].visible != (s["windows"][k]["who"] != "" or float(s["blue"]) > 0.0):
					return _fail("Heat %d: window %d does not show what it should at %.1f s" % [q[0], k, i * 0.1])
			lit += 1 if signs.beam.visible else 0
			blue += 1 if signs.blue.visible else 0
			tug += 1 if signs.crack.visible else 0
		var who: Array = [[], ["slippers"], ["boots"], ["boots", "watcher"]][lv]
		var names := seen.keys()
		names.sort()
		if names != who:
			return _fail("Heat %d: at the windows %s, expected %s" % [q[0], names, who])
		if lv > 0 and (first < 0.0 or first > 5.0):
			return _fail("Heat %d: nothing to see for %.1f s" % [q[0], first])
		if (lit == 0) != (lv < 2) or (lv == 3 and lit != 600) or (blue > 0) != (lv == 3) or (tug > 0) != (lv == 3):
			return _fail("Heat %d: beam %d, blue %d, door %d of 600 moments" % [q[0], lit, blue, tug])
		if q[0] in [0, 25, 50, 75]:
			print("  Heat %d: level %d, at the windows %s, beam %d%%, blue %d%%, door %d%% of a minute" % [q[0], lv, names, lit / 6, blue / 6, tug / 6])
	# No strip of tape about Heat, nobody uses a system font here
	for n in _place.find_children("*", "Label", true, false):
		if String((n as Label).text).contains("Ciepło"):
			return _fail("the old Heat strip is still there: %s" % n.get_path())
	for f in ["heat_meter", "heat_signs", "police_raid", "raid_protocol", "raid_protocol_art"]:
		var text := FileAccess.get_file_as_string("res://scripts/%s.gd" % f)
		if text.contains("SystemFont") or text.contains("hud_tape.gd") or text.contains("menu_sheet.gd"):
			return _fail("%s.gd still uses the old tape, sheet or fonts" % f)
	return false

func _pictures() -> bool:
	for art: GDScript in [SignsArt, Form]:
		for n: String in art.NAMES:
			var baked := Image.load_from_file(ProjectSettings.globalize_path(SignsArt.DIR + n + ".png"))
			var fresh: Image = art.paint(n)
			fresh.convert(Image.FORMAT_RGBA8)
			baked.convert(Image.FORMAT_RGBA8)
			if baked.get_size() != fresh.get_size():
				return _fail("%s.png: re-bake (tools/bake_heat_signs.gd)" % n)
			for i in 400:
				var p := Vector2i((i * 7919) % baked.get_width(), (i * 104729) % baked.get_height())
				if fresh.get_pixelv(p).a > 0.0 and not baked.get_pixelv(p).is_equal_approx(fresh.get_pixelv(p)):
					return _fail("%s.png is not what its painter paints: re-bake (tools/bake_heat_signs.gd)" % n)
	return false

# What is in the stash now: {item or metal id: amount}.
func _stock() -> Dictionary:
	var out := {}
	for e in _gs.state["inventory"]:
		out[e["item"]] = int(out.get(e["item"], 0)) + int(e["count"])
	for m in _gs.state["metals"]:
		out[m] = float(_gs.state["metals"][m])
	return out

# The lines the protocol must have, from the stash before and after.
func _missing(before: Dictionary, after: Dictionary) -> Array:
	var items: Dictionary = Data.load_data("items")["ITEMS"]
	var metals: Dictionary = Data.load_data("metals")["METALS"]
	var out: Array = []
	for id in before:
		var d: float = float(before[id]) - float(after.get(id, 0))
		if d < 0.001:
			continue
		if items.has(id):
			out.append("%d SZT. %s" % [int(roundf(d)), String(items[id]["name"]).to_upper()])
		else:
			out.append("%s KG %s" % [str(snappedf(d, 0.1)), String(metals[id]["name"]).to_upper()])
	return out

func _run_raid(inventory: Array, metals: Dictionary) -> Array:
	_gs.state["inventory"] = inventory
	_gs.state["metals"] = metals
	_gs.state["heat"] = 90.0
	_gs.state["policeDue"] = true
	var before := _stock()
	_raid.begin()
	_raid.set_process(false)  # the test turns the clock by hand
	for i in 400:
		if _raid.protocol.reading:
			break
		_raid.tick(0.05)
	return _missing(before, _stock())

func _written() -> Array:
	var out: Array = []
	for s: Dictionary in Protocol.sheets(_raid.protocol.report, "", 8):
		out += s["rows"]
	return out

func _raid_one_sheet() -> bool:
	var gone := _run_raid([{"item": "extension_cord", "count": 8}, {"item": "old_radio", "count": 3}, {"item": "medal", "count": 1}], {"copper_burnt": 4.0, "aluminium": 6.5, "gold": 0.5})
	if _raid.phase != 2 or not _raid.protocol.reading or not paused:
		return _fail("the raid did not end with the protocol in front of you (phase %s)" % _raid.phase)
	if gone.is_empty() or _written() != gone:
		return _fail("protocol says %s, gone from the stash: %s" % [_written(), gone])
	print("  protocol: ", gone)
	if _raid.signs.level != 0:
		return _fail("somebody still stands at the window after the raid")
	if root.get_viewport().get_camera_3d() == _place.get_node("Player/Head/Camera3D"):
		return _fail("the view did not go to the protocol")
	_key(KEY_E)
	_wait = 240   # the walk back, in real frames
	return false

func _read_and_close() -> bool:
	if _raid.protocol.reading and _wait_more():
		return false
	if _raid.running or paused or _raid.protocol.reading:
		return _fail("E did not put the protocol down (running %s, paused %s)" % [_raid.running, paused])
	if root.get_viewport().get_camera_3d() != _place.get_node("Player/Head/Camera3D"):
		return _fail("the view did not come back to the player")
	_raid.set_process(true)
	if not _raid.protocol.visible or not _raid.protocol.again.enabled:
		return _fail("the protocol does not lie there after the raid")
	_raid.protocol.again.used.emit()
	if not paused or not _raid.protocol.reading:
		return _fail("cannot read it again from the floor")
	_raid.protocol.leave(true)
	if paused:
		return _fail("the game stays frozen after the second reading")
	_place.free()  # out to the yard and back
	_enter()
	_wait = 4
	return false

var _more := 0
func _wait_more() -> bool:  # slow or fast frames: up to 40 x 60 more
	_more += 1
	if _more > 40:
		return false
	_step -= 1
	_wait = 60
	return true

func _after_leaving() -> bool:
	if not _raid.protocol.visible or _written().size() != 5:
		return _fail("the protocol is gone after leaving and coming back: %s" % [_written()])
	_place.get_node("Bed").apply("morning")
	_wait = 3
	return false

func _after_sleep() -> bool:
	if _raid.protocol.visible or _raid.protocol.again.enabled or _gs.state.has("raidProtocol"):
		return _fail("the protocol still lies there after a sleep")
	return false

func _long_list() -> bool:
	var inv: Array = []
	for id in ["extension_cord", "telephone_cable", "power_cable_copper", "power_cable_aluminium", "coax_cable", "lead_sheathed_cable", "motor_winding", "relay_silver"]:
		inv.append({"item": id, "count": 6})
	var gone := _run_raid(inv, {"copper_burnt": 4.0, "aluminium": 6.5, "lead": 3.0})
	if gone.size() != 11 or _written() != gone or _raid.protocol.sheet_count() != 2:
		return _fail("11 kinds taken, protocol: %d lines on %d sheets" % [_written().size(), _raid.protocol.sheet_count()])
	for line: String in gone:
		if line.length() * 9 > 380:
			return _fail("this line does not fit on the form: %s" % line)
		for c in line:
			if c != " " and Form.Pen.glyph(c).is_empty():
				return _fail("no pen stroke for '%s' in %s" % [c, line])
	_key(KEY_E)
	if _raid.protocol.page != 1 or not _raid.running:
		return _fail("E did not turn to the second sheet")
	_raid.close()
	if paused or _raid.running or _raid.protocol.reading:
		return _fail("close() did not release the game")
	# nothing in the stash: the form says so
	gone = _run_raid([], {})
	if not gone.is_empty() or _written() != ["NIC NIE ZNALEZIONO"]:
		return _fail("an empty stash gives %s" % [_written()])
	_raid.close()
	return false
