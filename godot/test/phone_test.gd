# Headless test of the cellar phone (phone_station.gd, lombard_logic.gd, lombard_panel.gd, phone_calls.gd):
# the cellar has a Phone with an interaction, [E] opens the call menu, each call opens its screen, the pawnshop pays
# per its rules (only valuables, one haggle per item per day, +15 % / -10 %), the garage call uses the hook or shows
# its line, the feldsher (#788) takes the right money and heals, and the map no longer has a "Skup złomu" pin.
#   godot --headless --path godot -s res://test/phone_test.gd
# Prints "PHONE OK" (exit 0) or "PHONE FAIL: <reason>" (exit 1).
extends SceneTree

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

func _fail(why: String) -> bool:
	print("PHONE FAIL: ", why)
	quit(1)
	return true

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames < 3:
		return false
	var phone := _place.find_child("Phone", true, false)
	if phone == null or phone.find_child("PhoneModel", true, false) == null:
		return _fail("no Phone with a model in the cellar")
	var it: Node = null
	for c in phone.get_children():
		if c is Interactable:
			it = c
	if it == null or it.prompt_text != "Zadzwoń":
		return _fail("no 'Zadzwoń' interaction on the phone")
	it.used.emit()  # what [E] does
	if not phone.screen.is_open or not paused:
		return _fail("[E] did not open the call menu / pause")
	# Skup: the same scrapyard screen as before.
	var s = phone.call_number("scrapyard")
	if s != phone.scrapyard or not s.is_open or phone.screen.is_open:
		return _fail("Skup call did not open the scrapyard (only)")
	s.close()
	# Lombard: only valuables are bought; the offer is stable for the day and within the condition range.
	_gs.add_item("medal", 2)
	_gs.add_item("extension_cord", 1)
	var l = phone.call_number("pawnshop")
	if l != phone.lombard or not l.is_open:
		return _fail("Lombard call did not open the pawnshop")
	var rows: Array = Lombard.valuables(_gs)
	if rows.size() != 1 or rows[0]["item"] != "medal":
		return _fail("pawnshop lists %s instead of only the medal" % [rows])
	var base := 90.0
	var o1: int = Lombard.offer_for(_gs, "medal")
	if o1 != Lombard.offer_for(_gs, "medal") or o1 < base * 0.6 * 0.9 - 1.0 or o1 > base * 1.1 * 1.1 + 1.0:
		return _fail("medal offer %d is unstable or outside 0.6..1.1 x 0.9..1.1" % o1)
	# Haggle once: win +15 %, a second try does nothing.
	if not Lombard.haggle(_gs, "medal", 1):
		return _fail("forced haggle win did not win")
	var o2: int = Lombard.offer_for(_gs, "medal")
	if absi(o2 - roundi(o1 * 1.15)) > 1:
		return _fail("haggle win gave %d, expected ~%d" % [o2, roundi(o1 * 1.15)])
	if Lombard.haggle(_gs, "medal", 0) or Lombard.offer_for(_gs, "medal") != o2:
		return _fail("a second haggle changed the offer")
	if not Lombard.has_haggled(_gs, "medal"):
		return _fail("haggle not remembered")
	# Selling pays the offer, takes the piece, saves; a cord can't be sold here.
	var pay: int = l.sell("medal")
	if pay != o2 or int(_gs.state["money"]) != o2 or _gs.count_item("medal") != 1:
		return _fail("sold medal paid %d, money %s, left %d" % [pay, _gs.state["money"], _gs.count_item("medal")])
	if Lombard.sell(_gs, "extension_cord") != 0 or _gs.count_item("extension_cord") != 1:
		return _fail("the pawnshop bought a non-valuable")
	# A new day: the haggle is forgotten and the offer is rolled again.
	_gs.state["day"] = int(_gs.state["day"]) + 1
	if Lombard.has_haggled(_gs, "medal"):
		return _fail("haggle survived into the next day")
	l.close()
	if paused:
		return _fail("closing the pawnshop left the game paused")
	# Garage: with no hook the vehicle garage screen opens (#434); with a hook the hook runs.
	var g = phone.call_number("garage")
	if g == null or g == phone.screen or not g.is_inside_tree():
		return _fail("garage call did not open the garage screen")
	g.close()
	PhoneCalls.garage_handler = func(): _garage_hits += 1
	phone.call_number("garage")
	PhoneCalls.garage_handler = Callable()
	if _garage_hits != 1 or paused:
		return _fail("garage hook ran %d times (paused=%s)" % [_garage_hits, paused])
	var why := _feldsher(phone)
	if why != "":
		return _fail(why)
	# No scrapyard pin on the map any more.
	var f := FileAccess.get_file_as_string("res://data/travel_places.json")
	if (JSON.parse_string(f) as Dictionary)["places"].any(func(p): return p["id"] == "scrapyard"):
		return _fail("the travel list still has the scrapyard pin")
	print("PHONE OK")
	quit(0)
	return true

# #788: the price per missing HP with its floor and ceilings, refusal, "nothing to treat", the clock.
func _feldsher(phone: Node) -> String:
	var health := _place.get_node("Player/Health")
	var say: Dictionary = health._cfg["FELDSHER"]["lines"]
	var minutes: float = float(_gs.state["minutes"])
	# [name, legs, arms, extra health keys, money, price (0 = no offer), line]
	var cases := [
		["70 missing", 20, 10, {"splint": true, "hangover": 60}, 500, 140, String(say["both"]) % 140],
		["5 missing", 55, 40, {}, 500, 30, String(say["legs"]) % 30],
		["100 missing after a knock-out", 0, 0, {"knockedOut": true}, 500, 150, String(say["both"]) % 150],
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
		var offer: int = phone.screen.offer
		if not phone.screen.is_open or offer != c[5] or phone.screen.line != c[6]:
			return "feldsher %s: offered %d, said %s" % [c[0], offer, phone.screen.line]
		if int(_gs.state["money"]) != c[4] or _gs.state["health"] != before:
			return "feldsher %s: asking alone changed money or HP" % c[0]
		phone.screen.agreed.emit()  # the "Niech przyjdzie" button
		phone.screen.close()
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
