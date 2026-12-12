# Travelling between places: fade to dark, show the trip card ("Droga do ... · 35 min"), load the place.
# Shared by the cellar wall map (location_map.gd). The scene change frees everything, the new place starts clear.
# Trip minutes come from data/travel_places.json (no clock or vehicles in Godot yet, so nothing is advanced).
extends RefCounted

const PaletteScript := preload("res://scripts/palette.gd")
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
	var card := Label.new()
	card.text = "Droga: %s · %d min" % [String(place["name"]), minutes_for(place)]
	card.add_theme_color_override("font_color", PaletteScript.TEXT_PAPER)
	card.add_theme_font_size_override("font_size", 24)
	card.set_anchors_preset(Control.PRESET_CENTER)
	card.grow_horizontal = Control.GROW_DIRECTION_BOTH
	card.grow_vertical = Control.GROW_DIRECTION_BOTH
	card.modulate.a = 0.0
	top.add_child(card)
	var tween := owner.create_tween()
	tween.tween_property(fade, "modulate:a", 1.0, fade_seconds)
	tween.tween_property(card, "modulate:a", 1.0, 0.2)
	tween.tween_interval(card_seconds)
	tween.tween_callback(func() -> void:
		owner.get_tree().change_scene_to_file("res://scenes/places/%s.tscn" % String(place["scene"])))
