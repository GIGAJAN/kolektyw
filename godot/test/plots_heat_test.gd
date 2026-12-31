# Heat on the allotments (#835, plots_heat.gd + police_raid.gd turned to the gate): at every threshold of heat_logic.gd the
# signs of that level and no others, all of them beyond the fence (but the note on it), nothing that can collide or catch; a
# forced raid takes what the same raid takes in the cellar and leaves a readable protocol on the hut's desk. A due raid comes
# to the allotments only once they are home (#826, moved by #836; set here by hand): until then they only show the signs.
# (Cable burnt in the plots' stove giving the cellar's Heat is checked by plots_sheds_test.gd.)
#   godot --headless --path godot --fixed-fps 60 -s res://test/plots_heat_test.gd        prints "PLOTS_HEAT OK"
extends SceneTree

const Data := preload("res://scripts/game_data.gd")
const NoteArt := preload("res://scripts/plots/plots_note_art.gd")
const Layers := preload("res://scripts/plots/plots_layers.gd")
const PlacesScript := preload("res://scripts/places.gd")
const WoodWall := preload("res://scripts/plots/plots_wood_wall.gd")
const CarScript := preload("res://scripts/plots/plots_militia_car.gd")

var _bad := 0
var _gs: Node
var _place: Node3D
var _cfg: Dictionary

func _initialize() -> void:
	_run()

func _check(ok: bool, what: String) -> void:
	if not ok:
		_bad += 1
		print("PLOTS_HEAT FAIL: " + what)

func _go(id: String) -> void:
	if _place != null:
		_place.free()
	root.get_node("Places").set("current", id)
	_gs.state["place"] = id
	_place = (load("res://scenes/places/%s.tscn" % id) as PackedScene).instantiate() as Node3D
	root.add_child(_place)
	current_scene = _place
	for i in 20:
		await physics_frame

func _run() -> void:
	DirAccess.remove_absolute("user://save.json")
	root.get_node("Places").set("autostart", false)
	root.get_node("WorldClock").set_process(false)
	_gs = root.get_node("GameState")
	_gs.reset_state()
	_cfg = Data.load_data("heat_signs")["PLOTS"]
	await process_frame
	_gs.state["minutes"] = 23.0 * 60.0
	await _go("plots")
	var signs: Node3D = _place.get_node("HeatSigns")
	_nothing_solid(signs)
	_paper(signs)
	_levels(signs, true)
	_gs.state["minutes"] = 13.0 * 60.0
	await create_timer(0.6).timeout  # the daylight looks at the clock
	_levels(signs, false)
	_day_figure(signs)
	_dog(signs)
	_beyond(signs)
	await _car_in_the_dark(signs)
	_gs.state["minutes"] = 23.0 * 60.0
	await create_timer(0.6).timeout
	await _raid()
	DirAccess.remove_absolute("user://save.json")
	print("PLOTS_HEAT %s" % ("OK" if _bad == 0 else "FAIL"))
	quit(0 if _bad == 0 else 1)

# #1010: the sheet says what the line at the bottom of the screen says, its picture is a fresh bake, and it is one small mesh.
func _paper(signs: Node3D) -> void:
	var said := ""
	for l: Array in NoteArt.config()["lines"]:
		said += String(l[0])
	var plain := func(t: String) -> String:
		for c: String in [" ", ".", "!", "„", "”"]:
			t = t.replace(c, "")
		return t.to_upper()
	_check(plain.call(said) == plain.call(String(_cfg["note"]["say"])), "the sheet says %s, the caption %s" % [said, _cfg["note"]["say"]])
	var fresh := NoteArt.paint()
	var baked := Image.load_from_file(ProjectSettings.globalize_path(NoteArt.FILE))
	_check(maxi(baked.get_width(), baked.get_height()) <= 256 and baked.get_data() == fresh.get_data(), "gate_note.png is not a fresh bake (tools/bake_plots_note.gd)")
	_check((load(NoteArt.FILE) as Texture2D).get_image().has_mipmaps(), "gate_note.png has no mipmaps")
	var paper := signs.note.get_node("Paper") as MeshInstance3D
	var tris := paper.mesh.get_faces().size() / 3
	_check(paper.mesh.get_surface_count() == 1 and tris < 600, "the note has %d triangles in %d pieces" % [tris, paper.mesh.get_surface_count()])
	print("PLOTS_HEAT: the note has %d triangles, picture %s" % [tris, baked.get_size()])

func _shown(list: Array) -> int:
	return list.filter(func(n: Node3D) -> bool: return n.visible).size()

# The eye in the middle of the garden, so that nothing is "too near".
func _stand(at: Vector3) -> void:
	(_place.get_node("Player") as Node3D).global_position = at
	(_place.get_node("Player") as Node3D).reset_physics_interpolation()

func _levels(signs: Node3D, night: bool) -> void:
	_stand(Vector3(2, 0.05, 0))
	for q: Array in [[0, 0], [24, 0], [25, 1], [49, 1], [50, 2], [74, 2], [75, 3], [100, 3], [10, 0]]:
		_gs.state["heat"] = float(q[0])
		signs.hold(3.0)
		var l: Dictionary = _cfg["levels"][int(q[1])]
		var got := [signs.level, _shown(signs.torches), _shown(signs.figures), signs.note.visible, signs.note.get_node("Read").enabled, signs.car.visible, signs.far.visible]
		var want := [int(q[1]), int(l["torches"]) if night else 0, (l["figures"] as Array).size() if night else 0,
			l["note"], l["note"], l["car"] and night, l["day"] and not night]
		_check(str(got) == str(want), "%s, Heat %d: %s, expected %s (level, torches, figures, note, readable, car, day figure)" % ["night" if night else "day", q[0], got, want])
		if q[0] in [0, 25, 50, 75]:
			print("PLOTS_HEAT: %s, Heat %d: level %d, torches %d, figures %d, note %s, car %s, day figure %s" % ["night" if night else "day", q[0], got[0], got[1], got[2], got[3], got[5], got[6]])
	_check((signs.note.get_node("Read") as Object).get_signal_connection_list("used").size() == 1, "the note says nothing")

# There for a while, gone for a while, then somewhere else; and never seen from close by.
func _day_figure(signs: Node3D) -> void:
	_gs.state["heat"] = 60.0
	var d: Dictionary = _cfg["day"]
	_stand(Vector3(2, 0.05, 10))
	signs.hold(1.0)
	var first: Vector3 = signs.far.position
	_check(signs.far.visible, "no day figure from the middle")
	signs.hold(float(d["stay"]) + 1.0)
	_check(not signs.far.visible, "the day figure does not leave")
	signs.hold(float(d["stay"]) + float(d["away"]) + 1.0)
	_check(signs.far.position.distance_to(first) > 5.0, "the day figure comes back to the same spot")
	signs.hold(1.0)
	_stand(first + Vector3(0, 0.05, float(d["far_m"]) - 5.0))
	await_eye(signs)
	_check(not signs.far.visible, "the day figure is seen from %s m" % (float(d["far_m"]) - 5.0))

func await_eye(signs: Node3D) -> void:
	(_place.get_node("Player") as Node3D).force_update_transform()
	signs.hold(1.0)

func _dog(signs: Node3D) -> void:
	for q: Array in [[0.0, false], [30.0, true]]:
		_gs.state["heat"] = float(q[0])
		signs.set("_held", false)
		var before: int = signs.barks
		for i in 40:
			signs._process(1.0)
		_check((signs.barks > before) == q[1], "Heat %s: %d barks in 40 s" % [q[0], signs.barks - before])

# Every place of the data beyond the wire; the note on the inside of the gate.
func _beyond(signs: Node3D) -> void:
	var f: Dictionary = Data.load_data("plots/site")["fence"]
	var half := Vector2(f["half"][0], f["half"][1])
	var spots: Array = []
	for t: Dictionary in _cfg["torches"]:
		spots += [t["a"], t["b"]]
	for l: Dictionary in _cfg["levels"]:
		spots += l["figures"]
	spots += _cfg["day"]["spots"]
	spots += _cfg["dog"]["from"]
	spots.append(_cfg["car"]["at"])
	var least := INF
	for p: Array in spots:
		var out := maxf(absf(p[0]) - half.x, absf(p[1]) - half.y)
		least = minf(least, out)
		_check(out > 0.5, "%s is inside the fence" % [p])
	print("PLOTS_HEAT: %d places, the nearest %.1f m beyond the wire" % [spots.size(), least])
	_car(signs)
	_out_of_reach()
	var n: Vector3 = signs.note.position
	_check(absf(n.z - half.y) < 0.2 and n.z <= half.y and absf(n.x - float(f["gate"][0])) < float(f["gate"][1]) * 0.5 + 0.6, "the note is not by the gate: %s" % n)

# The militia's car (#1189): all of it at least 1.5 m outside the wall you cannot pass, so it needs no collider; one mesh, a 512 px picture of at most
# 24 colours with mipmaps, lit by the scene; from afar the stars of its lamps are bigger than close by.
func _car(signs: Node3D) -> void:
	var site := Data.load_data("plots/site")
	var loop := WoodWall.loop(site["edge"]["line"], float(site["woodWall"]["inside"]))
	var body := signs.car.get_node("Body") as MeshInstance3D
	var least := INF
	for v in body.mesh.get_faces():
		var p := body.global_transform * v
		var q := Vector2(p.x, p.z)
		_check(not Geometry2D.is_point_in_polygon(q, loop), "a piece of the car is inside the wall at %s" % q)
		for i in loop.size():
			least = minf(least, q.distance_to(Geometry2D.get_closest_point_to_segment(q, loop[i], loop[(i + 1) % loop.size()])))
	_check(least >= 1.5, "the car is within reach: %.2f m outside the wall" % least)
	var tris := body.mesh.get_faces().size() / 3
	_check(body.mesh.get_surface_count() == 1 and tris <= 1700, "the car has %d triangles" % tris)
	var paint := body.material_override as StandardMaterial3D
	_check(paint.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED and not paint.emission_enabled, "the car's body shines by itself")
	var img := paint.albedo_texture.get_image()
	_check(img.has_mipmaps() and maxi(img.get_width(), img.get_height()) <= 512, "the car's picture: %s, mipmaps %s" % [img.get_size(), img.has_mipmaps()])
	var raw := Image.load_from_file(ProjectSettings.globalize_path("res://materials/plots/militia_car.png"))
	var colours := {}
	for y in raw.get_height():
		for x in raw.get_width():
			colours[raw.get_pixel(x, y).to_rgba32()] = true
	_check(colours.size() <= 24, "the car's picture has %d colours" % colours.size())
	var lamp := signs.car.get_node("Lamps/Lamp0") as Node3D
	CarScript.look(signs.car, _cfg["car"]["lamps"], signs.car.position + Vector3(0, 1.7, 5.0))
	var close := lamp.scale.x
	_check(not (lamp.get_node("Star") as Node3D).visible, "from 5 m the star is still bigger than the glass")
	CarScript.look(signs.car, _cfg["car"]["lamps"], signs.car.position + Vector3(0, 1.7, 37.0))
	_check(is_equal_approx(close, 1.0) and lamp.scale.x > 1.5, "the lamps' stars: %.2f close by, %.2f from the gate" % [close, lamp.scale.x])
	print("PLOTS_HEAT: the car %d triangles, %d colours, %.2f m outside the wood wall at its nearest" % [tris, colours.size(), least])

# It keeps to real darkness, not to the lamps that burn at dusk already, and never comes or goes on the screen (#1189): whoever stands before it at dawn
# sees only its lamps go out, and it is gone when they have been back in the garden.
func _car_in_the_dark(signs: Node3D) -> void:
	var player := _place.get_node("Player") as Node3D
	_gs.state["heat"] = 100.0
	var look := func(at: Vector3, yaw: float) -> void:
		player.rotation.y = yaw
		_stand(at)
		player.force_update_transform()
		signs.hold(3.0)
	var clock := func(hour: float) -> void:
		_gs.state["minutes"] = hour * 60.0
		_place.get_node("Daylight").call("_look_at_the_clock")
	var garden := Vector3(2, 0.05, 0)
	var before := Vector3(9.6, 0.05, 51.0)
	for q: Array in [[23.0, true], [2.0, true], [5.75, false], [6.417, false], [13.0, false], [18.333, false], [20.0, false], [21.0, true]]:
		clock.call(q[0])
		look.call(garden, 0.0)
		_check(signs.car.visible == q[1], "at %.2f the car %s" % [q[0], "is missing" if q[1] else "stands in the light"])
	clock.call(6.417)
	look.call(before, PI)
	_check(signs.car.visible and not signs.car.get_node("Lamps").visible, "the car goes out before your eyes, or its lamps burn by day")
	look.call(before, 0.0)
	_check(signs.car.visible, "the car goes the moment you turn round, 8 m from it")
	look.call(garden, PI)
	_check(signs.car.visible, "the car goes while you look through the gateway")
	look.call(garden, 0.0)
	_check(not signs.car.visible, "the car still stands there when you are back in the garden")
	clock.call(23.0)
	look.call(before, PI)
	_check(not signs.car.visible, "the car comes before your eyes")
	look.call(garden, 0.0)
	_check(signs.car.visible, "the car does not come back at night")
	await process_frame

# The gate stands open: everybody (and the whole of each torch's walk) is beyond the wall you cannot pass (#1189).
func _out_of_reach() -> void:
	var site := Data.load_data("plots/site")
	var loop := WoodWall.loop(site["edge"]["line"], float(site["woodWall"]["inside"]))
	var places: Array = []
	for t: Dictionary in _cfg["torches"]:
		for i in 101:
			places.append(Vector2(t["a"][0], t["a"][1]).lerp(Vector2(t["b"][0], t["b"][1]), i / 100.0))
	for l: Array in (_cfg["levels"] as Array).map(func(v: Dictionary) -> Array: return v["figures"]) + [_cfg["day"]["spots"]]:
		places += l.map(func(p: Array) -> Vector2: return Vector2(p[0], p[1]))
	var least := INF
	for q: Vector2 in places:
		var d := INF
		for i in loop.size():
			d = minf(d, q.distance_to(Geometry2D.get_closest_point_to_segment(q, loop[i], loop[(i + 1) % loop.size()])))
		d = -d if Geometry2D.is_point_in_polygon(q, loop) else d
		least = minf(least, d)
		_check(d >= 1.5, "%s is within reach: %.2f m outside the wall" % [q, d])
	print("PLOTS_HEAT: the nearest of them %.2f m outside the wood wall" % least)

func _nothing_solid(signs: Node3D) -> void:
	var bodies := signs.find_children("*", "PhysicsBody3D", true, false)
	_check(bodies.is_empty(), "solid things among the signs: %s" % [bodies])
	for a: Area3D in signs.find_children("*", "Area3D", true, false):
		_check(a.collision_mask == 0 and not a.monitoring, "an area that could catch: %s" % a.get_path())
	var raid := _place.get_node("PoliceRaid")
	for b: Node in raid.find_children("*", "PhysicsBody3D", true, false):
		_check(false, "the raid has a body: %s" % b.get_path())
	_check(get_nodes_in_group("guard").is_empty() and get_nodes_in_group("dog").is_empty(), "a guard or a dog on the plots")

# The same pockets and stash for both raids.
func _loot() -> void:
	_gs.state["heat"] = 75.0
	_gs.state["inventory"] = [{"item": "extension_cord", "count": 8}]
	_gs.state["metals"] = {"copper_burnt": 4.0, "gold": 0.5}
	_gs.state.erase("raidProtocol")

func _taken(raid: Node) -> String:
	raid.begin()
	for i in 400:
		raid.tick(0.05)
	return str([raid.report, _gs.state["metals"], _gs.state["inventory"], _gs.state["heat"], _gs.state["policeDue"]])

func _raid() -> void:
	PlacesScript.home_id = "cellar"  # the cellar's raid, to compare with; nobody lives there since #836
	await _go("cellar")
	_loot()
	var there := _place.get_node("PoliceRaid")
	var cellar := _taken(there)
	there.close()
	await _go("plots")
	_loot()
	var raid := _place.get_node("PoliceRaid")
	_stand(Vector3(-20, 0.05, -10))
	_gs.state["place"] = "plots"
	_gs.state["policeDue"] = true
	for i in 5:
		await process_frame
	_check(not raid.running and bool(_gs.state["policeDue"]), "home is the cellar, yet the militia come to the plots")
	var signs: Node3D = _place.get_node("HeatSigns")
	signs.refresh(false)
	_check(signs.level == 3 and signs.note.visible and signs.car.visible, "home is the cellar: the signs on the plots are missing")
	PlacesScript.home_id = "plots"
	_gs.state["place"] = "cellar"
	await process_frame
	_check(not raid.running, "the raid starts on the plots while you are elsewhere")
	_gs.state["place"] = "plots"
	await process_frame
	_check(raid.running and paused, "a due raid does not start on the plots")
	var player := _place.get_node("Player") as Node3D
	_check(player.global_position.distance_to(Vector3(2, 0.05, 15.5)) < 1.5, "you are not put where the gate is seen: %s" % player.global_position)
	for i in 110:  # past the burst
		raid.tick(0.05)
	var officers: Array = raid.get("_officers")
	for o: Node3D in officers:
		_check(o.find_children("*", "GeometryInstance3D", true, false).all(func(g: GeometryInstance3D) -> bool: return g.layers & Layers.GATE_LAMP != 0), "an officer throws no shadow under the gate lamp (#1010)")
		_check(o.visible and o.global_position.z < 22.2 and absf(o.global_position.x - 2.0) < 1.6, "an officer is not inside the gate: %s" % o.global_position)
	var plots := _taken(raid)
	_check(plots == cellar, "a raid differs: cellar %s, plots %s" % [cellar, plots])
	print("PLOTS_HEAT: raid takes %s" % [plots])
	for i in 60:
		raid.tick(0.05)
	_check(not raid.running and not paused and not raid.protocol.reading, "the scene does not end by itself")
	var paper: MeshInstance3D = raid.protocol.get("_paper")
	var at: Vector3 = paper.global_position
	var want: Array = _cfg["raid"]["protocol"]["at"]
	_check(raid.protocol.visible and Vector2(at.x - want[0], at.z - want[1]).length() < 0.05 and at.y > 0.7 and at.y < 0.9, "the protocol is not on the desk: %s" % at)
	_check(_place.get_node("Guardhouse").call("inside", at), "the protocol is not in the hut")
	print("PLOTS_HEAT: protocol at %s" % at)
	_check(_place.get_node("HeatSigns").level == 0, "somebody still stands there after the raid")
	raid.protocol.again.used.emit()
	_check(raid.protocol.reading and paused, "the protocol cannot be read")
	raid.protocol.leave(true)
	_check(not paused, "the game stands still after reading")
	await _go("cellar")
	_check(not _place.get_node("PoliceRaid").protocol.visible, "the cellar shows the paper left on the plots")
	await _go("plots")
	_check(_place.get_node("PoliceRaid").protocol.visible, "the paper is gone when you come back")
	PlacesScript.home_id = "plots"
