# Travelling between places: fade to dark, show the trip card ("Droga do ... · 35 min"), load the place.
# Shared by the cellar wall map (location_map.gd). The scene change frees everything, the new place starts clear.
# Trip minutes come from data/travel_places.json (on foot, no vehicles yet) and are added to the world clock (WorldClock).
extends RefCounted

const PaletteScript := preload("res://scripts/palette.gd")
const HudPixel := preload("res://scripts/hud_pixel.gd")
const GameData := preload("res://scripts/game_data.gd")
const NightGate := preload("res://scripts/night_gate.gd")
const Entries := preload("res://scripts/depot6/depot6_entries.gd")

static func minutes_for(place: Dictionary) -> int:
	var d := GameData.load_data("travel_places")
	return roundi(float(place["km"]) / float(d["footKmh"]) * 60.0 + float(d["loadingMinutes"]))

static func go(owner: Node, place: Dictionary, fade_seconds := 0.3, card_seconds := 1.2) -> void:
	# Where in depot 6 this trip starts (#1157). In a joint raid the host's draw is already there (net_raid.gd _go).
	if String(place["id"]) != "depot":
		Entries.next = ""
	elif Entries.next == "":
		Entries.next = Entries.pick()
	var top := CanvasLayer.new()
	top.layer = 100  # above the retro pass and the map panel
	owner.add_child(top)
	var fade := ColorRect.new()
	fade.color = PaletteScript.PANEL_DARK
	fade.modulate.a = 0.0
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	top.add_child(fade)  # also blocks clicks while we leave
	var words := HudPixel.new()   # the game's font in fat pixels, on the dark
	words.layer = 101
	owner.add_child(words)
	var card := words.words(PaletteScript.TEXT_PAPER, true)
	words.put(card, "Droga: %s · %d min" % [String(place["name"]), minutes_for(place)], words.pic.x * 0.5, words.pic.y * 0.5 - 17.0, 0, true)
	card.modulate.a = 0.0
	var tween := owner.create_tween()
	tween.tween_property(fade, "modulate:a", 1.0, fade_seconds)
	tween.tween_property(card, "modulate:a", 1.0, 0.2)
	tween.tween_interval(card_seconds)
	tween.tween_callback(func() -> void:
		var wc := owner.get_node_or_null("/root/WorldClock")
		if wc != null:
			# A night place visited too early: wait for dusk first (#816). Plain passing time, no rest.
			var gs := owner.get_node_or_null("/root/GameState")
			var wait := NightGate.wait_minutes(String(place["id"]), NightGate.abs_now(gs), minutes_for(place)) if gs != null else 0.0
			wc.add_minutes(wait + minutes_for(place))  # may cross midnight: new day, new prices
		var places := owner.get_node_or_null("/root/Places")
		if places != null:
			places.arrived(String(place["scene"]))  # before the swap: the new scene's _ready may read it
		owner.get_tree().change_scene_to_file("res://scenes/places/%s.tscn" % String(place["scene"])))
