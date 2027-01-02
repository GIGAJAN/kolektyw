# Travelling between places: fade to dark, then the loading screen with the trip time (Places.enter_trip), load the place.
# Shared by the cellar wall map (location_map.gd). The scene change frees everything, the new place starts clear.
# Trip minutes = the way (data/travel_places.json) at the speed of the vehicle you ride now (data/vehicles.json speedKmh, #1210),
# added to the world clock (WorldClock). In a room the vehicle is the cellar's (net_state.gd), so one answer for everybody.
# The way home from a raid takes the same (#1304, raid_run.gd and net_raid.gd).
extends RefCounted

const PaletteScript := preload("res://scripts/palette.gd")
const GameData := preload("res://scripts/game_data.gd")
const NightGate := preload("res://scripts/night_gate.gd")
const VehicleLogic := preload("res://scripts/vehicle_logic.gd")
const Entries := preload("res://scripts/depot6/depot6_entries.gd")

# The one answer for the map, the night rule, the clock and the loading screen. `gs` = the GameState (null: the first vehicle).
# `vehicle_id`: how long it would take with that one instead of the one in use.
static func minutes_for(place: Dictionary, gs: Node, vehicle_id := "") -> int:
	var d := GameData.load_data("travel_places")
	return roundi(float(place["km"]) / VehicleLogic.speed_kmh(gs, vehicle_id) * 60.0 + float(d["loadingMinutes"]))

# `_card_seconds` is from the old trip card; callers still pass it.
static func go(owner: Node, place: Dictionary, fade_seconds := 0.3, _card_seconds := 1.2) -> void:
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
	var tween := owner.create_tween()
	tween.tween_property(fade, "modulate:a", 1.0, fade_seconds)
	tween.tween_callback(func() -> void:
		var trip := minutes_for(place, owner.get_node_or_null("/root/GameState"))
		var wc := owner.get_node_or_null("/root/WorldClock")
		if wc != null:
			# A night place visited too early: wait for dusk first (#816). Plain passing time, no rest.
			var gs := owner.get_node_or_null("/root/GameState")
			var wait := NightGate.wait_minutes(String(place["id"]), NightGate.abs_now(gs), trip) if gs != null else 0.0
			wc.add_minutes(wait + trip)  # may cross midnight: new day, new prices
		var places := owner.get_node_or_null("/root/Places")
		if places != null:
			places.arrived(String(place["scene"]))  # before the swap: the new scene's _ready may read it
		var path := "res://scenes/places/%s.tscn" % String(place["scene"])
		if places != null:
			places.enter_trip(path, trip)  # the loading screen (#1172); not awaited, we are freed
		else:
			owner.get_tree().change_scene_to_file(path))
