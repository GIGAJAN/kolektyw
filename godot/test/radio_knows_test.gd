# Headless test of the radio's one true line (#1134, radio_knows.gd, radio_static.gd): when it may come, what it says, that it
# names what really came home, said once on the real radio on the allotments, never in one night with the telephone, and it
# still fits under the set at 1280x720.
#   godot --headless --path godot -s res://test/radio_knows_test.gd --fixed-fps 60
# Prints "RADIO KNOWS OK" (exit 0) or "RADIO KNOWS FAIL: <reason>" (exit 1).
extends SceneTree

const Knows := preload("res://scripts/radio_knows.gd")
const Static := preload("res://scripts/radio_static.gd")
const NightCall := preload("res://scripts/night_call.gd")
const RaidRunScript := preload("res://scripts/raid_run.gd")
const GameData := preload("res://scripts/game_data.gd")
const News := preload("res://scripts/news_logic.gd")

var _gs: Node
var _frames := 0
var _failed := false

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	root.get_node("Places").autostart = false
	_gs = root.get_node("GameState")

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 3:
		_run()
	return false

func _check(ok: bool, reason: String) -> bool:
	if not ok and not _failed:
		print("RADIO KNOWS FAIL: ", reason)
		_failed = true
		quit(1)
	return ok

func _run() -> void:
	_gs.reset_state()
	root.size = Vector2i(1280, 720)
	_rules()
	await _raid()
	await _radio()
	_save()
	if not _failed:
		print("RADIO KNOWS OK")
		quit(0)

# A haul that ended on day 5 at 10:00, asked about on `day` at `minutes`.
func _line(items: Array, day: int, minutes: float, extra := {}, call_mem := {}, seed_ := 1, place := "depot") -> Dictionary:
	var dice := RandomNumberGenerator.new()
	dice.seed = seed_
	var mem := {"haul": {"place": place, "day": 5, "minutes": 600.0, "items": items}}
	mem.merge(extra, true)
	return Knows.line(mem, call_mem, day, minutes, Knows.config(), dice)

func _rules() -> void:
	var one := ["medal"]
	_check(Knows.line({}, {}, 5, 900.0, Knows.config(), RandomNumberGenerator.new()) == {}, "a line without a haul")
	_check(_line([], 5, 900.0) == {}, "a line about an empty bag")
	_check(_line(one, 5, 839.0) == {}, "a line after 3 h 59")
	_check(_line(one, 5, 840.0) != {}, "no line after 4 h")
	_check(_line(one, 6, 1.0) != {}, "no line the next day")
	_check(_line(one, 7, 900.0) == {}, "a line about an old haul")
	_check(_line(one, 4, 900.0) == {}, "a line about a haul from the future")
	var early := {"haul": {"place": "depot", "day": 1, "minutes": 0.0, "items": one}}
	_check(Knows.line(early, {}, 2, 900.0, Knows.config(), RandomNumberGenerator.new()) == {}, "a line before day 3")
	_check(_line(one, 6, 900.0, {"next": 7}) == {}, "a line inside the gap")
	for rang: int in [5, 4]:
		_check(_line(one, 5, 900.0, {}, {"rang": rang}) == {}, "a line after the telephone of night %d" % rang)
	_check(_line(one, 5, 900.0, {}, {"rang": 3}) != {}, "an old call still blocks")
	# the words
	var cfg: Dictionary = Knows.config()
	var all: Array = cfg["templates"]
	cfg["templates"] = ["W torbie było: {items}."]
	var name_of := func(id: String) -> String: return String(GameData.load_data("items")["ITEMS"][id]["name"])
	var ids: Array = GameData.load_data("items")["ITEMS"].keys()
	var a: String = ids[0]
	var b: String = ids[1]
	var c: String = ids[2]
	var d: String = ids[3]
	for t: Array in [
			[[a], name_of.call(a)],
			[[a, b, a], "2× %s, %s" % [name_of.call(a).to_lower(), name_of.call(b)]],
			[[a, b, c, d, a], "2× %s, %s, %s i inne" % [name_of.call(a).to_lower(), name_of.call(b), name_of.call(c)]]]:
		var got := String(_line(t[0], 5, 900.0).get("text", ""))
		print("  ", got)
		_check(got == "W torbie było: %s." % t[1], "wrong words: %s" % got)
	cfg["templates"] = all
	var seen := {}
	for s in 300:
		var here := _line(one, 5, 900.0, {"last": s % 6}, {}, s)
		var away := _line(one, 5, 900.0, {}, {}, s, "kolkhoz")
		_check(int(here["template"]) != s % 6, "the same template twice running")
		_check(int(away["template"]) != 0 and not "{" in String(away["text"]), "the depot's template elsewhere: %s" % away["text"])
		seen[int(here["template"])] = true
	_check(seen.size() == 6, "templates never drawn: %s" % [seen.keys()])
	# the gap, over many seeds
	var dice := RandomNumberGenerator.new()
	var gaps := {}
	_gs.state["day"] = 20
	for s in 500:
		dice.seed = s
		Knows.say(_gs, {"template": 1}, dice)
		gaps[int(_gs.state["radioKnows"]["next"]) - 20] = true
	var got: Array = gaps.keys()
	got.sort()
	print("gaps over 500 seeds: ", got)
	_check(got == [6, 7, 8, 9, 10], "gaps %s" % [got])

# Endings of a real RaidRun: what is recorded is what is left in the bag after the losses.
func _raid() -> void:
	_gs.reset_state()
	_gs.state["day"] = 5
	_gs.state["minutes"] = 100.0
	var places := root.get_node("Places")
	places.current = "depot"
	_gs.state["bag"] = ["medal", "medal", "extension_cord", "extension_cord", "medal", "medal"]
	var run := RaidRunScript.new()
	run.place_id = "depot"
	root.add_child(run)
	run.leave_clean()
	_check(_gs.state["radioKnows"]["haul"]["items"] == _gs.state["bag"] and _gs.state["bag"].size() == 6, "clean exit: %s" % [_gs.state["radioKnows"]])
	RaidRunScript.cart_note(places, ["medal"], true)
	_check(_gs.state["radioKnows"]["haul"]["items"].size() == 7, "the cart of a joint raid is not counted")
	places.pending_note = ""
	run.queue_free()
	run = RaidRunScript.new()
	run.place_id = "depot"
	root.add_child(run)
	run.time_up()  # takes its share, then goes home to the allotments
	var haul: Dictionary = _gs.state["radioKnows"]["haul"]
	print("time up: %d of 6 pieces came home" % _gs.state["bag"].size())
	_check(_gs.state["bag"].size() < 6 and haul["items"] == _gs.state["bag"] and haul["place"] == "depot", "time_up: haul %s, bag %s" % [haul, _gs.state["bag"]])
	var t0 := Time.get_ticks_msec()
	while (current_scene == null or places.fading or current_scene.find_child("Radio", true, false) == null) and Time.get_ticks_msec() - t0 < 60000:
		await process_frame
	run.queue_free()

func _until(done: Callable) -> bool:
	for i in 3000:
		if done.call():
			return true
		await process_frame
	return false

func _ready_to_hear(day: int) -> void:
	_gs.state["day"] = day
	_gs.state["minutes"] = 900.0
	_gs.state["radioKnows"] = {"haul": {"place": "depot", "day": day, "minutes": 60.0, "items": ["medal"]}}
	_gs.state["nightCall"] = {}

func _radio() -> void:
	if _failed or not _check(current_scene != null and current_scene.find_child("Radio", true, false) != null, "no radio at home"):
		return
	var r: Node = current_scene.find_child("Radio", true, false)
	var l := func() -> Label: return r.get("_view").caption.lines[1]
	var typed_out := func() -> bool: return r.get("_view").caption != null and r.get("_view").caption.visible and l.call().visible_characters < 0
	var said := func() -> bool: return int(_gs.state["radioKnows"].get("said", -1)) == int(_gs.state["day"])
	var plain := func() -> bool: return String(l.call().text).replace("\n", " ") == String(r.heard()).replace("\n", " ")
	# an ordinary day
	_gs.state["day"] = 8
	_gs.state["radioKnows"] = {}
	r.open(true)
	await _until(typed_out)
	for i in 200:
		await process_frame
	_check(plain.call() and r.get("_extra") == "" and not said.call(), "an ordinary day is not the plain bulletin: %s" % l.call().text)
	var bed: AudioStreamPlayer3D = r.get("_bed")
	var wav := bed.stream as AudioStreamWAV
	var peak := 0.0
	var sum := 0.0
	for i in wav.data.size() / 2:
		var v := absf(wav.data.decode_s16(i * 2) / 32768.0)
		peak = maxf(peak, v)
		sum += v * v
	var rms := sqrt(sum / (wav.data.size() / 2))
	print("static: peak %.2f, RMS %.3f, player %.1f dB, bus %s" % [peak, rms, bed.volume_db, bed.bus])
	_check(bed.playing and peak > 0.1 and peak < 0.99 and rms > 0.05 and r.get("_voice") == null, "no static, or a voice without a recording")
	r.call("_tune", 4)
	_check(bed.playing, "no hiss on an empty mark")
	r.close(true)
	_check(not bed.playing, "the static plays on after you left")
	# left before it began: not said
	_ready_to_hear(8)
	r.open(true)
	await _until(typed_out)
	r.close(true)
	_check(not said.call(), "said without being typed")
	# the needle turned during the silence: still not said, and back on the first mark it may come
	r.open(true)
	await _until(typed_out)
	r.call("_tune", 1)
	r.call("_tune", 0)
	_check(not said.call(), "said after turning away")
	await _until(typed_out)
	var before: int = l.call().text.length()
	var low := [1.0]
	_check(await _until(func() -> bool: return r.get("_extra") != ""), "the line never came")
	var extra: String = r.get("_extra")
	_check(said.call() and l.call().visible_characters >= before - 1 and l.call().visible_characters >= 0, "not typed after the item (%d of %d)" % [l.call().visible_characters, before])
	_check(String(l.call().text).replace("\n", " ") == (String(r.heard()) + "\n" + extra).replace("\n", " "), "not below the item: %s" % l.call().text)
	await _until(func() -> bool:
		low[0] = minf(low[0], r.get("_duck"))
		return l.call().visible_characters < 0)
	_check(absf(low[0] - 0.33) < 0.01, "the static dipped to %.2f" % low[0])
	_check(await _until(func() -> bool: return r.get("_duck") == 1.0), "the static does not come back")
	_check(FileAccess.get_file_as_string("user://save.json").contains("\"said\""), "not saved when it began")
	await _fits(r)
	r.call("_tune", 1)
	r.call("_tune", 0)
	await _until(typed_out)
	for i in 200:
		await process_frame
	_check(plain.call(), "it came back after turning the needle")
	r.close(true)
	r.open(true)
	await _until(typed_out)
	for i in 200:
		await process_frame
	_check(plain.call(), "it came back after reopening")
	r.close(true)
	# a recording, when there is one: only on a mark with news
	var voice: AudioStreamPlayer3D = r.call("_extra_player", Static.stream(4.0))
	r.set("_voice", voice)
	r.open(true)
	_check(voice.playing and absf(voice.volume_db - linear_to_db(0.45)) < 0.1, "a recording is not played at voiceMurmur")
	r.call("_tune", 4)
	_check(not voice.playing, "the announcer on an empty mark")
	r.close(true)
	r.set("_voice", null)
	voice.free()
	# no telephone that night
	var night: Node = current_scene.find_child("Phone", true, false).night
	night.cfg["waitSeconds"] = [0.05, 0.05]
	night.cfg["chance"] = 1.0
	_gs.state["minutes"] = 1390.0
	for i in 120:
		await process_frame
	_check(not night.ringing and not _gs.state["nightCall"].has("rolled"), "the telephone in the night of the line: %s" % [_gs.state["nightCall"]])
	_check(Knows.quiet_night(_gs, 8) and Knows.quiet_night(_gs, 7) and not Knows.quiet_night(_gs, 9) and not Knows.quiet_night(_gs, 6), "quiet_night")
	_gs.state["day"] = 9
	_check(await _until(func() -> bool: return night.ringing), "no telephone the next night")
	night.stop_ring()
	# and no line after a night with the telephone
	_ready_to_hear(20)
	_gs.state["nightCall"] = {"rang": 19}
	r.open(true)
	_check((r.get("_knows") as Dictionary).is_empty(), "the line on the morning after a call")
	r.close(true)

# Longest item names and template under a long bulletin item: the words stay under the set.
func _fits(r: Node) -> void:
	var items: Dictionary = GameData.load_data("items")["ITEMS"]
	var ids: Array = items.keys()
	ids.sort_custom(func(a: String, b: String) -> bool: return String(items[a]["name"]).length() > String(items[b]["name"]).length())
	var cfg: Dictionary = Knows.config()
	var longest := ""
	for t: String in cfg["templates"]:
		if t.length() > longest.length():
			longest = t
	var words := longest.format({"place": "zajezdni", "items": Knows.items_text([ids[0], ids[0], ids[1], ids[1], ids[2], ids[2], ids[3]], cfg)})
	var news: Dictionary = GameData.load_data("news")
	var items_now: Array = r.get("_items")
	var first: Dictionary = {}  # the tallest real first item of the scale
	for e: Dictionary in news["EVENTS"]:
		_gs.state["news"] = {"active": [{"id": e["id"], "left": 3, "days": 3, "real": true}], "today": {"kind": "event", "id": e["id"]}}
		var it: Dictionary = News.todays_bulletin(_gs)[0]
		if first.is_empty() or r.item_text(it).length() > r.item_text(first).length():
			first = it
	_gs.state["news"] = {"active": [], "today": null}
	r.set("_items", [first])
	var head: Label = r.get("_view").caption.lines[0]
	var small: Vector2 = r.get("_view").caption.get("_vp").size
	var scale := root.size.y / small.y
	var tops: Array = []
	for line: String in ["", "Stan na dziś rano: Medal. Dziękujemy za uwagę.", words]:
		r.set("_extra", line)
		r.call("_say")
		tops.append(roundi(head.position.y * scale))
	print("1280x720, heading top without the line / a short one / the longest: ", tops, "; knobs at y=", roundi(r.get("_view").screen.on_picture("knob").y))
	_check(tops[2] >= 420, "the longest line climbs over the knobs: %s" % [tops])
	r.set("_items", items_now)
	r.set("_extra", "")

func _save() -> void:
	if _failed:
		return
	_gs.state["radioKnows"] = {"said": 8, "next": 15, "haul": {"place": "depot", "day": 8, "minutes": 60.0, "items": ["medal"]}}
	_gs.save_game()
	var file := FileAccess.get_file_as_string("user://save.json")
	_gs.net_guest = true
	var dice := RandomNumberGenerator.new()
	Knows.record(_gs, "depot", ["extension_cord"])
	Knows.say(_gs, {"template": 2}, dice)
	_check(_gs.state["radioKnows"]["haul"]["items"] == ["medal"] and FileAccess.get_file_as_string("user://save.json") == file, "a guest touched the save")
	_check(Knows.memory(_gs)["haul"]["items"] == ["extension_cord"] and int(Knows.memory(_gs)["last"]) == 2, "a guest forgets")
	_gs.net_guest = false
	_gs.reset_state()
	_check(_gs.load_game() and int(_gs.state["radioKnows"]["next"]) == 15, "the save lost the memory")
	var old: Dictionary = _gs.state.duplicate(true)
	old.erase("radioKnows")
	_gs.write_save(old)
	_check(_gs.load_game() and _gs.state["radioKnows"] == {}, "an old save did not load clean")
