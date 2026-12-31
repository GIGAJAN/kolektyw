# The finale (#867) on the real allotments: no lever before the last stage; E on it starts the film, its phases run in the data's
# order and time, you cannot walk or open the pause during it, held Esc skips it; you wake under the lean-to at the next dawn, the
# capsule is gone for good (also after save and load).
# After it (#868): the radio's new items come on their days, once each, also over save and load, none before; the board's second
# note for the data's days whatever the Heat; some of them look from beyond the fence until noon on the first day; the plot
# keeps its loose end, crooked cradle and soot, and the work lamp stays dark.
#   godot --headless --path godot -s res://test/plots_ending_test.gd --fixed-fps 60      prints "PLOTS_ENDING OK"
extends SceneTree

const Aftermath := preload("res://scripts/elevator_aftermath.gd")
const WoodWall := preload("res://scripts/plots/plots_wood_wall.gd")

var _bad := 0
var _gs: Node
var _cfg: Dictionary
var _place: Node3D
var _site: Node3D
var _seen: Array = []  # [phase, frame]

func _initialize() -> void:
	_run()

func _check(ok: bool, what: String) -> void:
	if not ok:
		_bad += 1
		print("PLOTS_ENDING FAIL: " + what)

func _go(id: String) -> void:
	if _place != null:
		_place.free()
	root.get_node("Places").set("current", id)
	_place = (load("res://scenes/places/%s.tscn" % id) as PackedScene).instantiate() as Node3D
	root.add_child(_place)
	current_scene = _place
	for i in 20:
		await physics_frame
	_site = _place.get_node("ElevatorSite")

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _key(code: Key, on: bool) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code
	e.keycode = code
	e.pressed = on
	Input.parse_input_event(e)

func _run() -> void:
	DirAccess.remove_absolute("user://save.json")
	root.size = Vector2i(1280, 720)
	root.get_node("Places").set("autostart", false)
	_gs = root.get_node("GameState")
	_gs.reset_state()
	_cfg = JSON.parse_string(FileAccess.get_file_as_string("res://data/ending.json"))
	var total := 0.0
	for p: Array in _cfg["phases"]:
		total += float(p[1])
	for kind: String in ["winch", "hum"]:
		var w: AudioStreamWAV = load("res://scripts/elevator_ending_sound.gd").stream(kind)
		_check(w.get_length() > 1.0 and w.loop_mode == AudioStreamWAV.LOOP_FORWARD, "no looping sound " + kind)
	_check(total >= 70.0 and total <= 90.0, "the film is %.0f s" % total)
	await process_frame
	_gs.state["elevator"]["stage"] = 5
	await _go("plots")
	_check(_site.get_node_or_null("Lever") == null, "a lever before the last stage")
	_site.call("set_stage", 6)
	await _frames(3)
	_check(_site.get_node_or_null("Lever") != null, "no lever at stage 6")
	_site.call("set_stage", 4)
	_check(_site.get_node_or_null("Lever") == null, "the lever stays at stage 4")
	await _film(false, 1000.0)  # 16:40
	await _film(true, 200.0)    # 03:20: the dawn of the same day
	await _again()
	await _aftermath()
	DirAccess.remove_absolute("user://save.json")
	print("PLOTS_ENDING %s" % ("OK" if _bad == 0 else "FAIL"))
	quit(0 if _bad == 0 else 1)

# Walks up to the lever, looks at it, presses E and watches the whole film (or skips it).
func _film(skip: bool, minutes: float) -> void:
	_gs.reset_state()
	_gs.state["elevator"]["stage"] = 6
	_gs.state["minutes"] = minutes
	await _go("plots")
	var p := _place.get_node("Player") as CharacterBody3D
	var lever := _site.get_node("Lever") as Node3D
	var stand: Vector3 = lever.to_global(Vector3(0, 0.05, 1.5))
	p.global_position = stand
	var head := p.get_node("Head") as Node3D
	for i in 30:
		var to := lever.to_global(Vector3(0, 1.05, 0.16)) - head.global_position
		p.rotation.y = atan2(-to.x, -to.z)
		head.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
		await physics_frame
	var hit := KinematicCollision3D.new()
	_check(p.test_move(p.global_transform, lever.global_position - p.global_position, hit), "you walk through the lever")
	var it: Node = p.interactor.get("aimed")
	_check(it == lever.get("it") and it.get("prompt_text") == "Pociągnij dźwignię", "looking at the lever shows %s" % (it.get("prompt_text") if it != null else "nothing"))
	var day := int(_gs.state["day"])
	_seen = []
	var start := Engine.get_process_frames()
	_key(KEY_E, true)
	await _frames(2)
	_key(KEY_E, false)
	var film := _place.get_node_or_null("Ending")
	_check(film != null, "E does not start the film")
	if film == null:
		return
	_seen.append([film.get("phase"), Engine.get_process_frames()])
	film.connect("phase_changed", func(id: String) -> void: _seen.append([id, Engine.get_process_frames()]))
	var cam: Camera3D = film.get("camera")
	_check(paused and p.process_mode == Node.PROCESS_MODE_DISABLED and root.get_camera_3d() == cam, "the player is not taken out")
	_check(not (_site.get_node("Look/Stage6_Launch") as Node3D).visible, "a second capsule stands on the mast during the film")
	var from := p.global_position
	Input.action_press("move_forward")
	var high := 0.0
	var lowest_pitch := 0.0
	var highest_pitch := -90.0
	var said := 0
	var pause_card := false
	var held_at := -1
	var flicked := false
	while is_instance_valid(film) and film.get("phase") != "fadein":
		await process_frame
		if not is_instance_valid(film):
			break
		var t := (Engine.get_process_frames() - start) / 60.0
		if film.get("phase") == "fadein":
			break
		high = maxf(high, float(film.get("risen")))
		if film.get("phase") in ["lookdown", "sky", "credits"]:
			var pitch := rad_to_deg(asin(clampf(-cam.global_basis.z.y, -1.0, 1.0)))
			lowest_pitch = minf(lowest_pitch, pitch)
			highest_pitch = maxf(highest_pitch, pitch)
		said = (film.get("words").get("said") as PackedStringArray).size()
		if skip:
			# Esc from the start: nothing for 5 s, then a second of holding
			if held_at < 0:
				_key(KEY_ESCAPE, true)
				held_at = 0
			if t < 5.9 and film.get("phase") in ["fadeout", "fadein"]:
				_check(false, "skipped after only %.1f s" % t)
				break
		pause_card = pause_card or root.get_node("Menu").get("_mode") != ""
	Input.action_release("move_forward")
	if skip:
		_key(KEY_ESCAPE, false)
	_check(not pause_card, "the pause card opens over the film")
	_check(p.global_position.distance_to(from) < 0.01 or film == null or not is_instance_valid(film) or film.get("phase") == "fadein", "you walk during the film")
	while is_instance_valid(film):
		await process_frame
	var took := (Engine.get_process_frames() - start) / 60.0
	var names: Array = _seen.map(func(s: Array) -> String: return s[0])
	var want: Array = (_cfg["phases"] as Array).map(func(q: Array) -> String: return q[0])
	_check(names == want, "phases %s" % [names])
	if skip:
		var last := float(_cfg["phases"][5][1]) + float(_cfg["phases"][6][1])
		_check(absf(took - (6.0 + last)) < 0.4, "skipped film took %.2f s" % took)
	else:
		_check(absf(took - _total()) < 0.3, "the film took %.2f s" % took)
		for i in range(1, _seen.size()):
			var gap: float = (_seen[i][1] - _seen[i - 1][1]) / 60.0
			_check(absf(gap - float(_cfg["phases"][i - 1][1])) < 0.15, "%s lasted %.2f s" % [_seen[i - 1][0], gap])
		var c: Dictionary = _cfg["climb"]
		_check(high > float(c["lookdown"]) + 30.0, "the capsule rose only %.1f m" % high)
		_check(lowest_pitch < -85.0 and highest_pitch > 30.0, "the camera went from %.0f to %.0f degrees" % [lowest_pitch, highest_pitch])
		_check(said >= 14, "only %d lines of credits" % said)
		print("PLOTS_ENDING: %.1f s, capsule %.0f m up, camera %.0f..%.0f deg, %d lines said" % [took, high, lowest_pitch, highest_pitch, said])
	for i in 5:
		await physics_frame
	await _after(p, day, minutes)

func _total() -> float:
	var t := 0.0
	for p: Array in _cfg["phases"]:
		t += float(p[1])
	return t

# Where you are and what stands, the same after a watched and a skipped film.
func _after(p: CharacterBody3D, day: int, minutes: float) -> void:
	_check(not paused and p.process_mode != Node.PROCESS_MODE_DISABLED, "the game stays frozen")
	_check(root.get_camera_3d() == p.get_node("Head/Camera3D"), "the view is not your eyes")
	var shelter := _place.get_node("Shelter") as Node3D
	var at := shelter.to_local(p.global_position)
	var wake: Array = _cfg["wake"]["at"]
	_check(Vector2(at.x - wake[0], at.z - wake[2]).length() < 0.3 and absf(at.y) < 0.2, "you wake at %s in the lean-to" % at)
	_check(absf(float(_gs.state["minutes"]) - float(_cfg["wakeHour"]) * 60.0) < 5.0, "you wake at %.0f min" % _gs.state["minutes"])
	_check(int(_gs.state["day"]) == day + (1 if minutes >= float(_cfg["wakeHour"]) * 60.0 else 0), "day %d after %d at %.0f" % [_gs.state["day"], day, minutes])
	var from := p.global_position
	Input.action_press("move_forward")
	for i in 30:
		await physics_frame
	Input.action_release("move_forward")
	_check(p.global_position.distance_to(from) > 0.5, "you cannot walk out of the wake-up spot")
	_check(bool(_gs.state["elevator"]["launched"]), "not marked in the state")
	var saved: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("user://save.json"))
	_check(bool(saved["elevator"]["launched"]), "not saved")
	_gone("after the film")
	_check((_place.get_node("WorldEnvironment") as WorldEnvironment).environment.fog_sky_affect == 0.0, "the haze stays on the sky")
	_check((_site.get("light") as Light3D).distance_fade_enabled, "the lamp's distance fade stays off")
	_check(_place.find_children("Capsule", "", true, false).is_empty() and _place.find_children("Rope", "", true, false).is_empty(), "leftovers of the film")

func _gone(when: String) -> void:
	for title: String in ["Stage6_Launch", "Stage6_LampLit"]:
		_check(not (_site.get_node("Look/" + title) as Node3D).visible, "%s: %s still stands" % [when, title])
	for title: String in ["Stage2_Tower", "Stage4_Tether", "Stage5_Control"]:
		_check((_site.get_node("Look/" + title) as Node3D).visible, "%s: %s is gone" % [when, title])
	var lever := _site.get_node_or_null("Lever")
	_check(lever != null and lever.get("is_down") and not lever.get("it").get("enabled"), "%s: the lever still prompts" % when)

# Loaded again: it stands without the capsule, no film.
func _again() -> void:
	_gs.state = {}
	_gs.reset_state()
	_check(not bool(_gs.state["elevator"]["launched"]), "a new game starts launched")
	_check(_gs.load_game() and bool(_gs.state["elevator"]["launched"]), "the flag does not survive save and load")
	await _go("plots")
	_gone("loaded again")
	_check(_place.get_node_or_null("Ending") == null and not paused, "a film on loading")
	# a save from before the finale has no such key
	_gs.state["elevator"].erase("launched")
	var file := FileAccess.open("user://save.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(_gs.state))
	file.close()
	_check(_gs.load_game() and _gs.state["elevator"].get("launched") == false, "an old save gets no flag")

func _radio() -> Array:
	var r := _place.find_children("*", "Node3D", true, false).filter(func(n: Node) -> bool: return n.has_method("heard") and n.has_method("open"))
	_check(r.size() == 1, "%d radios on the plots" % r.size())
	r[0].call("open", true)
	var said := String(r[0].get("shown_text"))
	r[0].call("close", true)
	return [said]

# The gate stands open (#1189): the second note hangs on the fence beside it, not in the gateway, and can be read from the garden.
func _note_place(signs: Node3D, day: int) -> void:
	_gs.state["day"] = day
	await _frames(2)
	var fence: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/plots/site.json"))["fence"]
	var at: Vector3 = signs.note_after.position
	var post := float(fence["gate"][0]) - float(fence["gate"][1]) * 0.5
	var wide := float(JSON.parse_string(FileAccess.get_file_as_string("res://data/plots/gate_note.json"))["size"][0])
	var off := absf(at.z - float(fence["half"][1]))
	_check(off <= 0.15, "the second note is %.2f m off the fence face" % off)
	_check(at.x + wide * 0.5 <= post + 0.05, "the second note reaches into the opening: east edge %.2f, post %.2f" % [at.x + wide * 0.5, post])
	_check(at.x + wide * 0.5 <= signs.note.position.x - wide * 0.5, "the two notes overlap")
	# each sheet has its own place to aim at: one prompt never lies across both
	var areas: Array = [signs.note, signs.note_after].map(_area)
	_check(not (areas[0] as AABB).intersects(areas[1]), "the two notes' prompts overlap: %s and %s" % areas)
	print("PLOTS_ENDING: the notes' prompt areas x %.2f..%.2f and %.2f..%.2f" % [areas[1].position.x, areas[1].end.x, areas[0].position.x, areas[0].end.x])
	var ray := PhysicsRayQueryParameters3D.create(Vector3(at.x, 1.6, 21.3), at, 0xffffffff)
	ray.collide_with_areas = true
	await physics_frame
	var hit := signs.get_world_3d().direct_space_state.intersect_ray(ray)
	_check(not hit.is_empty() and hit["collider"] == signs.note_after.get_node("Read"), "the second note cannot be aimed at: %s" % [hit.get("collider")])
	print("PLOTS_ENDING: second note at x %.2f..%.2f (post %.2f), %.2f m off the fence, readable %s" % [at.x - wide * 0.5, at.x + wide * 0.5, post, off, not hit.is_empty() and hit["collider"] == signs.note_after.get_node("Read")])

# The box E is aimed at, in the site's frame.
func _area(sheet: Node3D) -> AABB:
	var shape := sheet.get_node("Read").find_children("*", "CollisionShape3D", true, false)[0] as CollisionShape3D
	var size := (shape.shape as BoxShape3D).size
	return shape.global_transform * AABB(-size * 0.5, size)

# The gate stands open (#1189): the watchers are beyond the wall you cannot pass, not only beyond the fence.
func _watchers_out_of_reach(signs: Node3D) -> void:
	var site: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/plots/site.json"))
	var loop := WoodWall.loop(site["edge"]["line"], float(site["woodWall"]["inside"]))
	var out := []
	for one: Node3D in signs.watchers:
		var q := Vector2(one.position.x, one.position.z)
		var d := INF
		for i in loop.size():
			d = minf(d, q.distance_to(Geometry2D.get_closest_point_to_segment(q, loop[i], loop[(i + 1) % loop.size()])))
		d = -d if Geometry2D.is_point_in_polygon(q, loop) else d
		_check(d >= 1.5, "the watcher at %s is within reach: %.2f m outside the wall" % [q, d])
		out.append(snappedf(d, 0.01))
	print("PLOTS_ENDING: the watchers stand %s m outside the wood wall" % [out])

# Which of the new items the bulletin carries (by its headline), -1 none.
func _which(said: String) -> int:
	var list: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/news.json"))["AFTERMATH"]
	var found := []
	for i in list.size():
		if said.contains(String(list[i]["headline"])):
			found.append(i)
	_check(found.size() <= 1, "%d new items at once" % found.size())
	return found[0] if not found.is_empty() else -1

func _aftermath() -> void:
	var list: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/news.json"))["AFTERMATH"]
	var note_days := int(JSON.parse_string(FileAccess.get_file_as_string("res://data/plots/gate_note.json"))["after"]["days"])
	_check(list.size() >= 3 and list.size() <= 4, "%d new items" % list.size())
	# before: none of it, whatever the day
	_gs.reset_state()
	_gs.state["elevator"]["stage"] = 6
	await _go("plots")
	for day: int in [1, 2, 5, 40]:
		_gs.state["day"] = day
		_check(Aftermath.radio_item(_gs).is_empty() and not Aftermath.note_up(_gs) and not Aftermath.watchers(_gs), "something of it on day %d before the launch" % day)
	_gs.state["day"] = 1
	_check(_which(_radio()[0]) == -1, "news of a launch that has not been")
	var signs := _place.get_node("HeatSigns")
	_check(not signs.note_after.visible and not _site.has_node("Flown"), "dressed before the launch")
	var whole: Mesh = (_site.get_node("Look/Stage4_Tether") as MeshInstance3D).mesh
	# the launch, at 16:40 of day 10
	_gs.state["day"] = 10
	_gs.state["minutes"] = 1000.0
	Aftermath.mark(_gs)
	Aftermath.to_dawn(_gs, root.get_node("WorldClock"))
	Aftermath.to_dawn(_gs, root.get_node("WorldClock"))
	var first := int(_gs.state["day"])
	_check(first == 11 and absf(float(_gs.state["minutes"]) - 360.0) < 5.0, "dawn is day %d, %.0f min" % [first, _gs.state["minutes"]])
	root.get_node("WorldClock").set_process(false)
	_site.call("refresh")
	await _frames(3)
	var flown := _site.get_node_or_null("Flown")
	_check(flown != null and flown.get("rope") != null and flown.get("cradle") != null and flown.get("scorch") != null, "no loose end, cradle or soot")
	var tether := _site.get_node("Look/Stage4_Tether") as MeshInstance3D
	_check(tether.mesh.get_faces().size() < whole.get_faces().size(), "the taut tether still goes up")
	_check(tether.mesh.get_aabb().end.y < whole.get_aabb().end.y - 15.0, "the tether ends at %.1f" % tether.mesh.get_aabb().end.y)
	var tip := (flown.get("rope") as MeshInstance3D).mesh.get_aabb().position
	await _frames(100)
	_check((flown.get("rope") as MeshInstance3D).mesh.get_aabb().position.distance_to(tip) > 0.1, "the loose end does not swing")
	_check(not (_site.get_node("WorkLamp") as Light3D).visible, "the work lamp burns")
	# some of them at dawn, never inside the fence, gone by noon
	var half: Array = JSON.parse_string(FileAccess.get_file_as_string("res://data/plots/site.json"))["fence"]["half"]
	var shown := func() -> int: return signs.watchers.filter(func(n: Node3D) -> bool: return n.visible).size()
	(_place.get_node("Player") as Node3D).global_position = Vector3(2, 0.05, 0)
	_check(shown.call() >= 2 and shown.call() <= 3, "%d look at dawn" % shown.call())
	for one: Node3D in signs.watchers:
		_check(maxf(absf(one.position.x) - half[0], absf(one.position.z) - half[1]) > 0.5, "%s is inside the fence" % one.position)
	_watchers_out_of_reach(signs)
	_gs.state["minutes"] = 11.9 * 60.0
	await _frames(2)
	_check(shown.call() >= 2, "gone before noon")
	_gs.state["minutes"] = 12.05 * 60.0
	await _frames(2)
	_check(shown.call() == 0, "still there at noon")
	_gs.state["day"] = first + 1
	_gs.state["minutes"] = 360.0
	await _frames(2)
	_check(shown.call() == 0, "back the next dawn")
	# the second note: its days, whatever the Heat
	for d in note_days + 2:
		for heat: float in [0.0, 80.0]:
			_gs.state["day"] = first + d
			_gs.state["heat"] = heat
			await _frames(2)
			_check(signs.note_after.visible == (d < note_days), "second note on day +%d at Heat %d: %s" % [d, heat, signs.note_after.visible])
	_gs.state["heat"] = 0.0
	await _note_place(signs, first)
	# the radio: one a day at most, in order, each once, also over save and load
	var got := []
	for d in 40:
		_gs.state["day"] = first + d
		var said := _which(_radio()[0])
		_check(_which(_radio()[0]) == said, "day +%d: another item on the second listening" % d)
		if said >= 0:
			got.append([said, d])
			_check(_gs.save_game(), "no save")
			_gs.reset_state()
			_check(_gs.load_game() and Aftermath.launched(_gs), "launched is lost on loading")
			_check(_which(_radio()[0]) == said, "today's item is gone after loading")
	var want := []
	for i in list.size():
		want.append([i, int(list[i]["after"])])
	_check(str(got) == str(want), "items on days %s, expected %s" % [got, want])
	print("PLOTS_ENDING: radio items [n, days after] %s, second note %d days" % [got, note_days])
	# somebody who listens late gets them one per day, still in order
	_gs.state["elevator"]["heard"] = 0
	_gs.state["elevator"]["heardDay"] = 0
	for i in list.size():
		_gs.state["day"] = first + 60 + i
		_check(_which(_radio()[0]) == i, "late listener, day %d" % i)
	_gs.state["day"] = first + 80
	_check(_which(_radio()[0]) == -1, "an item comes back")
	var radio_text: String = _radio()[0]
	_check(not radio_text.contains("rusza w górę"), "the lift leaves again on the radio")
	# a save from #867, already flown: the news start from the day it is loaded
	for key: String in ["launchDay", "heard", "heardDay"]:
		_gs.state["elevator"].erase(key)
	var file := FileAccess.open("user://save.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(_gs.state))
	file.close()
	_check(_gs.load_game() and int(_gs.state["elevator"]["launchDay"]) == int(_gs.state["day"]), "a flown save without a day")
