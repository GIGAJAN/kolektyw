# Headless test of the cellar phone (phone_station.gd, lombard_logic.gd, lombard_panel.gd, phone_calls.gd):
# the cellar has a Phone with an interaction, [E] walks the view up to it (#950), each call opens its screen, the pawnshop pays
# per its rules (only valuables, one haggle per item per day, +15 % / -10 %), the garage call uses the hook or shows
# its line, keys 1..6 / W S / arrows / E Enter dial (#918), the feldsher (#788) takes the right money and heals, a call rings before it opens, Esc
# hangs up and gives control back, the painted sheets are a fresh bake in at most 24 palette colours, and the map no longer has a "Skup złomu" pin.
#   godot --headless --path godot -s res://test/phone_test.gd
# Prints "PHONE OK" (exit 0) or "PHONE FAIL: <reason>" (exit 1).
extends SceneTree

const Art := preload("res://scripts/phone_art.gd")
const Lombard := preload("res://scripts/lombard_logic.gd")

var _frames := 0
var _place: Node
var _gs: Node
var _garage_hits := 0

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	var places := root.get_node_or_null("Places")
	if places != null:
		places.autostart = false
		places.current = "cellar"
	_gs = root.get_node("GameState")
	_gs.reset_state()
	_place = (load("res://scenes/places/cellar.tscn") as PackedScene).instantiate()
	root.add_child(_place)
	current_scene = _place

func _fail(why: String) -> void:
	print("PHONE FAIL: ", why)
	quit(1)

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames != 3:
		return false
	_run()
	return false

# Runs once; awaits frames for the key and click checks (#918).
func _run() -> void:
	var phone := _place.find_child("Phone", true, false)
	if phone == null or phone.find_child("PhoneModel", true, false) == null:
		_fail("no Phone with a model in the cellar")
		return
	var it: Node = null
	for c in phone.get_children():
		if c is Interactable:
			it = c
	if it == null or it.prompt_text != "Zadzwoń":
		_fail("no 'Zadzwoń' interaction on the phone")
		return
	it.used.emit()  # what [E] does
	if not phone.view.on() or not paused:
		_fail("[E] did not walk up to the phone / pause")
		return
	# Skup: the same scrapyard screen as before.
	var s = phone.call_number("scrapyard")
	if s != phone.scrapyard or not s.is_open or phone.view.is_open():
		_fail("Skup call did not open the scrapyard (only)")
		return
	s.close()
	# Lombard: only valuables are bought; the offer is stable for the day and within the condition range.
	_gs.add_item("medal", 2)
	_gs.add_item("extension_cord", 1)
	var l = phone.call_number("pawnshop")
	if l != phone.lombard or not l.is_open:
		_fail("Lombard call did not open the pawnshop")
		return
	var rows: Array = Lombard.valuables(_gs)
	if rows.size() != 1 or rows[0]["item"] != "medal":
		_fail("pawnshop lists %s instead of only the medal" % [rows])
		return
	var base := 90.0
	var o1: int = Lombard.offer_for(_gs, "medal")
	if o1 != Lombard.offer_for(_gs, "medal") or o1 < base * 0.6 * 0.9 - 1.0 or o1 > base * 1.1 * 1.1 + 1.0:
		_fail("medal offer %d is unstable or outside 0.6..1.1 x 0.9..1.1" % o1)
		return
	# Haggle once: win +15 %, a second try does nothing.
	if not Lombard.haggle(_gs, "medal", 1):
		_fail("forced haggle win did not win")
		return
	var o2: int = Lombard.offer_for(_gs, "medal")
	if absi(o2 - roundi(o1 * 1.15)) > 1:
		_fail("haggle win gave %d, expected ~%d" % [o2, roundi(o1 * 1.15)])
		return
	if Lombard.haggle(_gs, "medal", 0) or Lombard.offer_for(_gs, "medal") != o2:
		_fail("a second haggle changed the offer")
		return
	if not Lombard.has_haggled(_gs, "medal"):
		_fail("haggle not remembered")
		return
	# Selling pays the offer, takes the piece, saves; a cord can't be sold here.
	var pay: int = l.sell("medal")
	if pay != o2 or int(_gs.state["money"]) != o2 or _gs.count_item("medal") != 1:
		_fail("sold medal paid %d, money %s, left %d" % [pay, _gs.state["money"], _gs.count_item("medal")])
		return
	if Lombard.sell(_gs, "extension_cord") != 0 or _gs.count_item("extension_cord") != 1:
		_fail("the pawnshop bought a non-valuable")
		return
	# A new day: the haggle is forgotten and the offer is rolled again.
	_gs.state["day"] = int(_gs.state["day"]) + 1
	if Lombard.has_haggled(_gs, "medal"):
		_fail("haggle survived into the next day")
		return
	l.close()
	if paused:
		_fail("closing the pawnshop left the game paused")
		return
	# Garage: with no hook the vehicle garage screen opens (#434); with a hook the hook runs.
	var g = phone.call_number("garage")
	if g == null or g == phone.view or not g.is_inside_tree():
		_fail("garage call did not open the garage screen")
		return
	g.close()
	PhoneCalls.garage_handler = func(): _garage_hits += 1
	phone.call_number("garage")
	PhoneCalls.garage_handler = Callable()
	if _garage_hits != 1 or paused:
		_fail("garage hook ran %d times (paused=%s)" % [_garage_hits, paused])
		return
	var why := _feldsher(phone)
	if why != "":
		_fail(why)
		return
	# No scrapyard pin on the map any more.
	var f := FileAccess.get_file_as_string("res://data/travel_places.json")
	if (JSON.parse_string(f) as Dictionary)["places"].any(func(p): return p["id"] == "scrapyard"):
		_fail("the travel list still has the scrapyard pin")
		return
	why = await _keys(phone)
	if why != "":
		_fail(why)
		return
	why = _paint()
	if why != "":
		_fail(why)
		return
	print("PHONE OK")
	quit(0)

# #918: the numbers from the keyboard; the mouse still clicks. All through the real walk and the real ringing (#950).
func _keys(phone: Node) -> String:
	root.size = Vector2i(1280, 720)  # the headless window is 64 px: too small to click in
	var view: Node = phone.view
	phone.open()
	await process_frame
	_key(KEY_5)
	if view.ringing != 4 or phone.shop.is_open:
		return "key 5 did not dial the kiosk"
	if not await _until(func() -> bool: return view._rang) or view._hand < 1.0:
		return "it never rang, or rang with the handset down (%.2f)" % view._hand
	if not await _until(func() -> bool: return phone.shop.is_open) or view.is_open():
		return "key 5 did not open the kiosk"
	phone.shop.close()
	for down in [[KEY_S, KEY_S], [KEY_DOWN, KEY_DOWN], [KEY_UP, KEY_W, KEY_W, KEY_W]]:  # up from the top wraps: 6, 5, 4, 3
		var hits := _garage_hits
		PhoneCalls.garage_handler = func(): _garage_hits += 1
		phone.open()
		await process_frame
		for code: int in down:
			_key(code)
		await process_frame
		if view.marked != 2 or view.screen.focused != "garage" or not view._phone.mark.visible:
			return "keys %s did not highlight the third number" % [down]
		var pick := KEY_ENTER if down[0] == KEY_S else KEY_E
		_key(pick)
		if _garage_hits != hits or view.ringing != 2:
			return "keys %s: the third number does not ring first" % [down]
		_key(pick)  # do not wait for the ringing
		PhoneCalls.garage_handler = Callable()
		if _garage_hits != hits + 1 or view.is_open():
			return "keys %s then dial did not call the third number" % [down]
	phone.open()
	if not await _until(func() -> bool: return view.screen.k >= 1.0 and not view.screen.is_moving()):
		return "the view never arrived at the phone"
	await process_frame
	_click(view.screen.on_picture("shop"))
	if view.ringing != 4 or not await _until(func() -> bool: return phone.shop.is_open):
		return "a mouse click on Kiosk did not open it"
	phone.shop.close()
	# The feldsher by keys alone: her number, down to "Niech przyjdzie", yes; the price of the data is gone and you are whole.
	var health := _place.get_node("Player/Health")
	_gs.state["health"] = {"legs": 20, "arms": 10}
	_gs.state["money"] = 500
	phone.open()
	await process_frame
	_key(KEY_4)
	if not await _until(func() -> bool: return view.offer > 0) or view.offer != 140 or not view.on():
		return "key 4: the feldsher offered %d, expected 140" % view.offer
	_key(KEY_S)  # Kiosk
	_key(KEY_S)  # Kuźmicz
	_key(KEY_S)
	if view.marked != 6:
		return "down from the feldsher's number does not reach 'Niech przyjdzie' (%d)" % view.marked
	_key(KEY_E)
	if int(_gs.state["money"]) != 360 or health.missing_hp() > 0.0 or view.offer != 0:
		return "'Niech przyjdzie' left %s rub. and %.0f HP missing" % [_gs.state["money"], health.missing_hp()]
	# Esc hangs up in the middle of a call, steps back, and you can walk again.
	_key(KEY_2)
	_key(KEY_ESCAPE)
	if not await _until(func() -> bool: return not view.is_open()) or paused or phone.lombard.is_open:
		return "Esc did not hang up and give control back"
	if not (_place.get_node("Player/Head/Camera3D") as Camera3D).current:
		return "after Esc the view is not back in your head"
	return ""

func _until(done: Callable) -> bool:
	var stop := Time.get_ticks_msec() + 8000
	while not done.call():
		if Time.get_ticks_msec() > stop:
			return false
		await process_frame
	return true

func _click(at: Vector2) -> void:
	var motion := InputEventMouseMotion.new()
	motion.position = at
	root.push_input(motion, true)
	for down in [true, false]:
		var click := InputEventMouseButton.new()
		click.button_index = MOUSE_BUTTON_LEFT
		click.pressed = down
		click.position = at
		root.push_input(click, true)

# The baked sheets: small, few colours, only from the palette, and the same as a fresh bake.
func _paint() -> String:
	for n: String in Art.NAMES:
		var img := Image.load_from_file(ProjectSettings.globalize_path(Art.DIR + n + ".png"))
		if img.get_width() > 512 or img.get_height() > 512:
			return "%s.png is %s, more than 512 px" % [n, img.get_size()]
		var seen := {}
		for y in img.get_height():
			for x in img.get_width():
				var c := img.get_pixel(x, y)
				if c.a > 0.0:
					seen[c.to_html(false)] = true
		var allowed := Art.COLOURS.map(func(c: Color) -> String: return c.to_html(false))
		if seen.size() > 24 or seen.keys().any(func(c: String) -> bool: return not allowed.has(c)):
			return "%s.png has %d colours, or one that is not in the palette" % [n, seen.size()]
		if Art.paint(n).get_data() != img.get_data():
			return "%s.png is not a fresh bake (tools/bake_phone.gd)" % n
	return ""

func _key(code: int) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code as Key
	e.keycode = code as Key
	e.pressed = true
	root.push_input(e)

# #788: the price per missing HP with its floor and ceiling, refusal, "nothing to treat", the clock.
func _feldsher(phone: Node) -> String:
	var health := _place.get_node("Player/Health")
	var say: Dictionary = health._cfg["FELDSHER"]["lines"]
	var minutes: float = float(_gs.state["minutes"])
	# [name, legs, arms, extra health keys, money, price (0 = no offer), line]
	var cases := [
		["70 missing", 20, 10, {"splint": true, "hangover": 60}, 500, 140, String(say["both"]) % 140],
		["5 missing", 55, 40, {}, 500, 30, String(say["legs"]) % 30],
		["75 missing, as after a knock-out", 15, 10, {}, 500, 150, String(say["both"]) % 150],
		["100 missing", 0, 0, {}, 500, 200, String(say["both"]) % 200],
		["too poor", 20, 10, {"splint": true}, 20, 0, String(say["poor"]) % 140],
		["full HP", 60, 40, {}, 500, 0, String(say["nothing"])],
	]
	for c: Array in cases:
		var state: Dictionary = {"legs": c[1], "arms": c[2]}
		state.merge(c[3])
		_gs.state["health"] = state
		_gs.state["money"] = c[4]
		var before := state.duplicate()
		phone.open()
		phone.call_number("feldsher")
		var offer: int = phone.view.offer
		if not phone.view.is_open() or offer != c[5] or phone.view.line != c[6]:
			return "feldsher %s: offered %d, said %s" % [c[0], offer, phone.view.line]
		if int(_gs.state["money"]) != c[4] or _gs.state["health"] != before:
			return "feldsher %s: asking alone changed money or HP" % c[0]
		if phone.view.picks() != (7 if c[5] > 0 else 6) or not phone.view._phone.note.visible:
			return "feldsher %s: %d things to pick, note shown: %s" % [c[0], phone.view.picks(), phone.view._phone.note.visible]
		phone.view.agreed.emit()  # what "Niech przyjdzie" does
		if phone.view.picks() != 6 or phone.view.marked > 5:
			return "feldsher %s: 'Niech przyjdzie' is still there after paying" % c[0]
		phone.view.hang_up(true)
		if paused:
			return "feldsher %s: hanging up left the game paused" % c[0]
		var money := int(_gs.state["money"])
		var after: Dictionary = _gs.state["health"]
		print("feldsher %s: price %d, money %d -> %d, HP %s/%s -> %s/%s" % [c[0], offer, c[4], money, c[1], c[2], health.hp("legs"), health.hp("arms")])
		if money != c[4] - c[5]:
			return "feldsher %s: money %d" % [c[0], money]
		if offer == 0:
			if after != before:
				return "feldsher %s: changed your health for nothing: %s" % [c[0], after]
		elif health.hp("legs") != 60.0 or health.hp("arms") != 40.0 or after.size() != 2:
			return "feldsher %s: health after the visit is %s" % [c[0], after]
		if float(_gs.state["minutes"]) != minutes:
			return "feldsher %s: the clock moved" % c[0]
	return ""
