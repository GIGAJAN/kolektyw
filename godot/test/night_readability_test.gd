# The night readability sample (#1083, data/night.json): switched off nothing of it exists; switched on the torch throws a little light
# beside its beam and the moonlight in the halls is colder; and what gives you away is the same number
# with it on and off, on eight spots of two places, torch on and off. The torch under each of the six cars is lit either way: a plain cone, because
# through a beam picture it often stayed black (a bug, fixed for everyone).
#   godot --headless --path godot --fixed-fps 60 -s res://test/night_readability_test.gd        prints "NIGHT READABILITY OK"
# What it looks like needs a window: python godot/tools/quiet.py ... -s res://tools/night_views.gd -- out=<folder> readability=on check
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const DEPOT := {"moon patch": Vector3(-75.5, 0.1, 38.6), "beside the patch": Vector3(-75.5, 0.1, 39.6), "lamp at the hall gate": Vector3(-35.2, 0.1, 49.0),
	"open yard": Vector3(10.0, 0.0, 52.0)}
const CARPARK := {"between the rows": Vector3(16.6, 0.0, -17.6), "under a lamp": Vector3(4.5, 0.0, -9.5)}
const MOST_SPILL := 0.05   # of the beam's energy: the cone stays the bright thing

var _bad := 0
var _player: CharacterBody3D

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	root.get_node("WorldClock").set_process(false)
	root.get_node("GameState").state["minutes"] = 1380.0
	root.get_node("GameState").state["tools"] = ["hacksaw"]
	_run()

func _check(ok: bool, what: String) -> void:
	if not ok:
		_bad += 1
		print("FAIL: ", what)

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _run() -> void:
	# Maciej switched it on on 2026-12-24 (with the spill at half strength): it stays on unless a person decides otherwise
	_check(Night.on(), "the night readability is off in data/night.json: a person switched it on (2026-12-24)")
	var seen := {}
	for on: bool in [false, true]:
		GameData.load_data("night")["readability"] = "on" if on else "off"
		seen[on] = {}
		for id: String in ["depot6", "carpark"]:
			var place := (load("res://scenes/places/%s.tscn" % id) as PackedScene).instantiate() as Node3D
			root.add_child(place)
			current_scene = place
			await _frames(20)
			for n: String in ["Guards", "RaidRun"]:   # nobody may walk by with a torch of his own
				if place.has_node(n):
					place.get_node(n).free()
			for n in place.find_children("*", "Node", true, false):
				if n.has_method("_set_lit"):
					n.set_process(false)
					n.call("_set_lit", true)
			_player = place.get_node("Player")
			_player.set_physics_process(false)
			await _torch(on)
			await _spots(DEPOT if id == "depot6" else CARPARK, seen[on])
			if id == "depot6":
				_moon(place, on)
			else:
				await _under(place, seen[on])
			place.free()
			await _frames(2)
	GameData.load_data("night")["readability"] = "off"
	_check(seen[false].size() == 24, "%d spots measured" % seen[false].size())
	for spot: String in seen[false]:
		print("%-34s off %s | on %s" % [spot, seen[false][spot], seen[true][spot]])
		_check(seen[false][spot] == seen[true][spot], "%s: stealth sees the sample" % spot)
	print("NIGHT READABILITY OK" if _bad == 0 else "NIGHT READABILITY FAILED: %d" % _bad)
	quit(0 if _bad == 0 else 1)

func _switch(on: bool) -> void:
	(_player.get("_flashlight") as Node3D).visible = on
	(_player.get("_hands") as Node).call("set_torch", on)

func _torch(on: bool) -> void:
	_switch(true)
	await _frames(3)
	var spill := _player.find_child("Spill", true, false) as OmniLight3D
	_check((spill != null) == on, "spill %s with the sample %s" % [spill, on])
	if spill == null:
		return
	var beam: SpotLight3D = _player.get("_flashlight")
	_check(spill.is_visible_in_tree() and not spill.shadow_enabled, "the spill is dark, or throws a shadow")
	_check(spill.light_energy <= beam.light_energy * MOST_SPILL, "the spill is %.3f of the beam" % (spill.light_energy / beam.light_energy))
	_check(spill.light_cull_mask & (1 << 19) == 0, "the spill lights the hand that holds the torch")
	_check(not (_player.get("stealth").get("_lights") as Array).has(spill), "stealth counts the spill as a lamp")
	_check(spill.global_position.distance_to((_player.get("_camera") as Node3D).global_position) < 1.0, "the spill is not at the hand")
	_switch(false)
	_check(not spill.is_visible_in_tree(), "the spill burns with the torch off")
	_switch(true)
	_player.call("show_arms", false)
	_check(not spill.is_visible_in_tree(), "the spill burns while the hands are put away (map, protocol, under a car)")
	_player.call("show_arms", true)

func _spots(list: Dictionary, into: Dictionary) -> void:
	for spot: String in list:
		_player.global_position = list[spot]
		_player.reset_physics_interpolation()
		for torch: bool in [false, true]:
			_switch(torch)
			await _frames(60)
			into["%s, torch %s" % [spot, "on" if torch else "off"]] = _numbers()

func _numbers() -> String:
	var st: Node = _player.get("stealth")
	return "visibility %.4f light %.4f ambient %.4f lamps %d" % [st.visibility, st.light, st.ambient, st.lamps_near]

# The colder moonlight reaches every surface that has any, and only with the sample on.
func _moon(place: Node, on: bool) -> void:
	var n := 0
	for mi: MeshInstance3D in place.find_children("Moonlit*", "MeshInstance3D", true, false):
		for s in mi.mesh.get_surface_count():
			var cold: Variant = (mi.mesh.surface_get_material(s) as ShaderMaterial).get_shader_parameter("moon_cold")
			_check((cold == float(Night.part("moon")["cold"])) if on else cold == null, "%s: moon_cold %s with the sample %s" % [mi.name, cold, on])
			n += 1
	_check(n > 0, "no moonlit surface found")

func _under(place: Node, into: Dictionary) -> void:
	for i in 12:   # every workable car, your own torch off and on as you slide in
		var id: String = ["estate_3", "lot_f", "lot_g", "lot_i", "lot_l", "lot_n"][i % 6]
		var car := place.get_node("Cat_" + id) as Node3D
		_player.global_position = car.to_global(Vector3(2.0, 0.0, 0.6))
		_switch(i >= 6)
		await _frames(5)
		car.call("slide_in")
		for k in 200:
			if car.get("state") != "under":
				await process_frame
		await _frames(60)
		_check(car.get("state") == "under", "%s: not under it" % id)
		var beam := (car.get("view") as Node).get("_torch") as SpotLight3D
		_check(beam.light_projector == null, "%s: the torch shines through a picture again: it often stays black (#1083)" % id)
		_check(beam.is_visible_in_tree() and beam.light_energy > 1.0, "%s: the torch under the car is off" % id)
		var to_cat: Vector3 = car.to_global(car.get("_cat")) - beam.global_position
		_check(to_cat.length() < beam.spot_range * 0.5 and rad_to_deg(to_cat.angle_to(-beam.global_basis.z)) < beam.spot_angle * 0.5, "%s: the torch misses the converter" % id)
		into["under %s, torch %s before" % [id, "on" if i >= 6 else "off"]] = _numbers()
		car.call("_release")
		await _frames(5)
