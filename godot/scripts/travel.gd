# Travelling between places: fade to dark, show the trip card ("Droga do ... · 35 min"), load the place.
# Shared by the cellar wall map (location_map.gd). The scene change frees everything, the new place starts clear.
# Trip minutes come from data/travel_places.json (on foot, no vehicles yet) and are added to the world clock (WorldClock).
extends RefCounted

const PaletteScript := preload("res://scripts/palette.gd")
const HudTape := preload("res://scripts/hud_tape.gd")
const GameData := preload("res://scripts/game_data.gd")

static func minutes_for(place: Dictionary) -> int:
	var d := GameData.load_data("travel_places")
	return roundi(float(place["km"]) / float(d["footKmh"]) * 60.0 + float(d["loadingMinutes"]))

static func go(owner: Node, place: Dictionary, fade_seconds := 0.3, card_seconds := 1.2) -> void:
	var top := CanvasLayer.new()
	top.layer = 100  # above the retro pass and the map panel
	owner.add_child(top)
	var fade := ColorRect.new()
	fade.color = PaletteScript.PANEL_DARK
	fade.modulate.a = 0.0
	fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	top.add_child(fade)  # also blocks clicks while we leave
	var card := HudTape.make(24, 5, null, "center", -0.025)  # a strip of tape with marker, not a clean label
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.offset_top = -20.0
	card.offset_bottom = -20.0
	HudTape.set_text(card, "Droga: %s · %d min" % [String(place["name"]), minutes_for(place)], PaletteScript.FOG_CELLAR)
	card.modulate.a = 0.0
	top.add_child(card)
	var tween := owner.create_tween()
	tween.tween_property(fade, "modulate:a", 1.0, fade_seconds)
	tween.tween_property(card, "modulate:a", 1.0, 0.2)
	tween.tween_interval(card_seconds)
	tween.tween_callback(func() -> void:
		var wc := owner.get_node_or_null("/root/WorldClock")
		if wc != null:
			wc.add_minutes(minutes_for(place))  # the trip takes time (may cross midnight: new day, new prices)
		owner.get_tree().change_scene_to_file("res://scenes/places/%s.tscn" % String(place["scene"])))
