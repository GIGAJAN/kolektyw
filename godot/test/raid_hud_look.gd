# Headless test of the look of what stays on the screen in a raid (#677; scripts/hud_pixel.gd and the HUD pieces on it), in depot 6:
# only the game's own font, no system font, no tape or paper; the bars are filled to the same share for the same input as before the
# redraw (level / 100) and go red at the same level; every text fits the screen at three window sizes, with and without "Styl retro".
#   godot --headless --path godot -s res://test/raid_hud_look.gd
# Prints "RAID HUD LOOK OK" (exit 0) or "RAID HUD LOOK FAIL: <reason>" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const PixelFont := preload("res://scripts/pixel_font.gd")
const HudPixel := preload("res://scripts/hud_pixel.gd")
const BarPaint := preload("res://scripts/bar_paint.gd")
const FILES := ["interact_hud", "exit_markers", "bag_hud", "noise_bar", "visibility_bar", "bar_paint", "hud_pixel", "travel", "places"]
# What goes in (0..1) -> the level the bars showed for it before the redraw, 1..100 (their fill was level / 100).
const SAMPLES := {0.0: 1, 0.25: 25, 0.5: 50, 0.8: 80, 1.0: 100}
const LONG_NOTE := "Czas minął. Zgubiłeś po drodze: 2× medal za pracę, gruby kabel zasilający (aluminium), 3× kabel w ołowianym płaszczu"

class Src extends Node:
	var noise := 0.0
	var visibility := 0.0
	var stance := "stand"

var _failed := false
var _texts := 0

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	root.get_node("Places").autostart = false
	_run()

func _check(ok: bool, why: String) -> void:
	if not ok:
		print("RAID HUD LOOK FAIL: ", why)
		_failed = true

func _run() -> void:
	await process_frame
	for f: String in FILES:
		var code := FileAccess.get_file_as_string("res://scripts/%s.gd" % f)
		for bad: String in ["SystemFont", "hud_tape", "menu_art", "ragged_ui"]:
			_check(not code.contains(bad), "%s.gd still uses %s" % [f, bad])
	var scene := (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate()
	root.add_child(scene)
	current_scene = scene
	await physics_frame
	var player := scene.get_node("Player")
	var places := root.get_node("Places")
	places.show_note(LONG_NOTE, 60.0)
	_check(places.last_note == LONG_NOTE, "the note's text changed: " + places.last_note)
	var huds := {"note": places.get("_words"), "exits": scene.get_node("ExitMarkers")}
	for n: String in ["InteractHud", "BagHud", "NoiseBar", "VisibilityBar"]:
		huds[n] = player.get_node(n)
	for id: String in huds:
		_check(huds[id] is HudPixel, "%s does not stand on a hud_pixel layer" % id)
		for n: Node in huds[id].find_children("*", "", true, false):
			_check(not n is TextureRect and not n is Panel, "%s has a sheet under its words: %s" % [id, n])
			if n is Label:
				_check(n.get_theme_font("font") in [PixelFont.body(), PixelFont.heading()], "%s: a text in a foreign font" % id)
	_bars(player)
	_fits(huds)
	places.show_note("", 0.0)
	scene.queue_free()
	await process_frame
	DirAccess.remove_absolute("user://save.json")
	if not _failed:
		print("RAID HUD LOOK OK (%d bar samples, %d texts fit)" % [SAMPLES.size() * 2, _texts])
	quit(1 if _failed else 0)

func _bars(player: Node) -> void:
	var src := Src.new()
	root.add_child(src)
	var noise: Node = player.get_node("NoiseBar")
	var vis: Node = player.get_node("VisibilityBar")
	var eye: Node = player.get_node("StealthEye")
	eye.set("alarm_noise", 0.0)
	eye.set("tick", {"noise": 50.0, "vis": 50.0})
	for bar in [noise, vis]:
		bar.call("setup", src)
	for value: float in SAMPLES:
		src.noise = value
		src.visibility = value
		var want: int = SAMPLES[value]
		for bar in [noise, vis]:
			for i in 200:   # stepped by hand until the fill has settled
				bar.call("_process", 0.05)
			var share: float = bar.call("fill_fraction")
			_check(int(bar.get("level")) == want, "%s: level %d for %.2f, was %d" % [bar.name, bar.get("level"), value, want])
			_check(absf(share - want / 100.0) < 0.002, "%s: filled to %.3f for %.2f, was %.2f" % [bar.name, share, value, want / 100.0])
			var red: bool = bar.call("over_a_tick" if bar == noise else "over_the_tick")
			_check(red == (want >= 50), "%s: red is %s at level %d with a tick at 50" % [bar.name, red, want])
			print("  %s %.2f -> level %d, filled %.3f, %d of 94 px" % [bar.name, value, bar.get("level"), share, BarPaint.fill_pixels(94.0, share)])

func _fits(huds: Dictionary) -> void:
	var prompts: Array[String] = []
	for it: Node in current_scene.find_children("*", "Area3D", true, false):
		if it is Interactable and not it.prompt_text in prompts:
			prompts.append(it.prompt_text)
	var trips: Array[String] = []
	for p: Dictionary in _dicts(GameData.load_data("travel_places")):
		if p.has("name") and p.has("km"):
			trips.append("Droga: %s · 120 min" % p["name"])
	_check(prompts.size() > 3 and trips.size() > 3, "too few texts to try: %d prompts, %d trips" % [prompts.size(), trips.size()])
	var data: Dictionary = GameData.load_data("stealth")
	for win: Vector2 in [Vector2(1280, 720), Vector2(1920, 1080), Vector2(1024, 768)]:
		for retro: bool in [true, false]:
			var where := "%d x %d%s" % [win.x, win.y, "" if retro else ", retro off"]
			for h: HudPixel in huds.values():
				h.fit(win, retro)
			var hud: HudPixel = huds["InteractHud"]
			for text in prompts:
				hud.call("_write", "[E] " + text)
				_inside(hud, hud.get("_label"), where)
			var bag: HudPixel = huds["BagHud"]
			bag.set("_bag_text", "119.5 / 120 kg")
			bag.call("_lay_out")
			_inside(bag, bag.get("_label"), where)
			_inside(bag, bag.get("_msg"), where)
			root.get_node("Places").show_note(LONG_NOTE, 60.0)
			_inside(huds["note"], root.get_node("Places").get("_note"), where)
			var trip: Label = hud.words(Palette.TEXT_PAPER, true)
			for text in trips:
				hud.put(trip, text, hud.pic.x * 0.5, hud.pic.y * 0.5 - 17.0, 0, true)
				_inside(hud, trip, where)
			trip.free()
			# the bar, the number, the name and the dog stay in the left half
			for key: String in ["NOISE_BAR", "VIS_BAR"]:
				var end: float = hud.units(Vector2(data["NOISE_BAR"]["corner"][0], 0)).x + data[key]["size"][0] + 11.0 \
					+ (3 + String(data[key]["label"]).length()) * PixelFont.ADVANCE + (38.0 if key == "NOISE_BAR" else 0.0)
				_check(end < hud.pic.x * 0.5, "%s ends at %d of %d (%s)" % [key, end, hud.pic.x, where])

func _inside(hud: HudPixel, l: Label, where: String) -> void:
	_texts += 1
	var need := l.get_minimum_size()
	_check(Rect2(Vector2.ZERO, hud.pic).encloses(Rect2(l.position, l.size)), "off the screen (%s): %s" % [where, l.text])
	_check(need.x <= l.size.x and need.y <= l.size.y, "bigger than its box (%s): %s, %s > %s" % [where, l.text, need, l.size])
	_check(l.position == l.position.round(), "not on whole pixels (%s): %s" % [where, l.text])

func _dicts(v: Variant) -> Array:
	var out := []
	if v is Dictionary:
		out.append(v)
		for x in v.values():
			out.append_array(_dicts(x))
	elif v is Array:
		for x in v:
			out.append_array(_dicts(x))
	return out
