# The look sample of the seedy station bar (#1123): the scene loads, its parts and colliders are there, no part is one flat colour, one shadow lamp,
# the baked pictures keep to the palette and to 512 px / 24 colours, and the player can walk round the tables, behind the counter and back;
# every seat kept for the coming guests is on a chair or the stool, inside the room.
#   godot --headless --path godot -s res://test/bar_sample_test.gd        prints "BAR SAMPLE OK"
extends SceneTree

const Pal := preload("res://scripts/palette.gd")
const PARTS := ["Look/North", "Look/East", "Look/South", "Look/West", "Look/FloorWest", "Look/FloorEast", "Look/CeilingWest", "Look/CeilingEast", "Look/Top", "Look/Counter", "Look/Bottles", "Look/Glass", "Look/Things", "Look/Lamp", "Look/Stool", "Look/Phone", "Look/Papers",
	"Look/PapersCut", "Look/PanelNorth", "Look/PanelEast", "Look/PanelSouth", "Look/PanelWest", "Look/Window", "Look/Panes", "Look/Night", "Look/Curtain", "Look/Radiator", "Look/Neon", "Look/NeonLit", "Look/NeonDead", "Look/NeonTiredLit", "Neon/Light", "Bulb/Glass", "Lamp/Glass", "RetroPass",
	"Look/Door", "Look/Mat", "Look/Tables", "Look/Chairs", "Look/Litter", "Look/Fridge", "Look/Partition", "Look/Coats", "Look/Shade", "Look/ShadeLit"]
const BODIES := ["FloorBody", "CeilingBody", "WallNorth", "WallSouth", "WallWest", "WallEast", "Counter", "Stool", "Radiator", "Fridge", "Partition",
	"Table1", "Table2", "Table3", "Table4", "Table5", "Chair1", "Chair2", "Chair3", "Chair4", "Chair5", "Chair6", "Chair7", "Chair8"]
const SHEETS := ["north", "east", "south", "west", "floor_west", "floor_east", "ceiling_west", "ceiling_east", "top", "counter", "bottles", "glass", "things", "phone", "papers",
	"panel_north", "panel_east", "panel_south", "panel_west", "window", "panes", "night", "curtain", "radiator", "neon", "door", "tables", "chairs", "litter", "hall"]
const MAX_TRIANGLES := 38000
const GAP := 0.8  # every way meant for walking is at least this wide

var _bad := 0

func _initialize() -> void:
	_run()

func _check(ok: bool, what: String) -> void:
	if not ok:
		_bad += 1
		print("FAIL: ", what)

func _run() -> void:
	root.get_node("Places").set("autostart", false)
	var place := (load("res://scenes/places/bar_sample.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(place)
	await process_frame
	for p: String in PARTS:
		_check(place.has_node(p), "missing part " + p)
	for b: String in BODIES:
		var body := place.get_node_or_null(b) as StaticBody3D
		_check(body != null and (body.get_child(0) as CollisionShape3D).shape != null, "missing collider " + b)
	var shadows := 0
	for l in place.find_children("*", "Light3D", true, false):
		if (l is SpotLight3D or l is OmniLight3D) and (l as Light3D).shadow_enabled and not place.get_node("Player").is_ancestor_of(l):
			shadows += 1
	_check(shadows == 1, "%d shadow lamps, exactly 1" % shadows)
	var tris := 0
	for n in place.find_children("*", "MeshInstance3D", true, false):
		var mi := n as MeshInstance3D
		if place.get_node("Player").is_ancestor_of(mi):
			continue
		tris += mi.mesh.get_faces().size() / 3
		var mat := mi.material_override
		if mi.name == &"Glass":  # the glowing glass of the lamp
			continue
		_check(mat is StandardMaterial3D and (mat as StandardMaterial3D).albedo_texture != null, "one flat colour on " + str(mi.get_path()))
	_check(tris > 3000 and tris < MAX_TRIANGLES, "%d triangles" % tris)
	_neon(place)
	_pictures()
	_seats()
	await _walk(place)
	print("bar sample: %d triangles, %d shadow lamp" % [tris, shadows])
	print("BAR SAMPLE OK" if _bad == 0 else "BAR SAMPLE FAILED: %d" % _bad)
	quit(0 if _bad == 0 else 1)

# The sign says ПРОМИЛЬЧИК; two letters are dead, one is tired, the rest glow; its light has no shadow; the flicker is slow.
func _neon(place: Node3D) -> void:
	var cfg := (preload("res://scripts/game_data.gd").load_data("bar/sample") as Dictionary)["neon"] as Dictionary
	var word := String(cfg["word"])
	_check(word == "ПРОМИЛЬЧИК", "the bar is called " + word)
	var lefts := cfg["letters"] as Array
	_check(lefts.size() == word.length(), "%d places for %d letters" % [lefts.size(), word.length()])
	var letters := {}
	for part: String in ["NeonLit", "NeonDead", "NeonTiredLit"]:
		var seen := {}
		for v in (place.get_node("Look/" + part) as MeshInstance3D).mesh.get_faces():
			var n := lefts.filter(func(l: float) -> bool: return l - 0.05 < v.x).size()
			seen[n] = int(seen.get(n, 0)) + 1
		letters[part] = seen.values().filter(func(n: int) -> bool: return n >= 100).size()  # the tip of a crooked letter leans over its neighbour's place
	_check(letters == {"NeonLit": 7, "NeonDead": 2, "NeonTiredLit": 1}, "letters lit, dead, tired: %s" % letters)
	var sign_ := place.get_node("Neon")
	var light := place.get_node("Neon/Light") as OmniLight3D
	_check(not light.shadow_enabled and light.light_energy > 0.0 and light.light_energy <= float(cfg["light"]["energy"]), "the sign's light: shadow %s, energy %.2f" % [light.shadow_enabled, light.light_energy])
	var was := float(sign_.get("tired"))
	var low := was
	var turns := 0
	var way := 0.0
	for i in 60 * 60:  # a minute of it
		sign_.call("_process", 1.0 / 60.0)
		var now := float(sign_.get("tired"))
		if now != was:
			_check(absf(now - was) < 0.1, "the tired letter jumps by %.2f in one frame" % absf(now - was))
			turns += 1 if signf(now - was) != way else 0
			way = signf(now - was)
		low = minf(low, now)
		was = now
	_check(low < 0.65 and turns >= 6 and turns <= 120, "in a minute the tired letter turned %d times, down to %.2f" % [turns, low])
	print("neon: %s, letters %s, %d changes in a minute" % [word, letters, turns])

func _pictures() -> void:
	var allowed := {}
	var consts := (Pal.new().get_script() as GDScript).get_script_constant_map()
	for k: String in consts:
		if consts[k] is Color:
			allowed[(consts[k] as Color).to_rgba32() >> 8] = true
	for f: String in SHEETS:
		var im := (load("res://materials/bar/%s.png" % f) as Texture2D).get_image()
		_check(im.get_width() <= 512 and im.get_height() <= 512, f + " is bigger than 512 px")
		_check(im.has_mipmaps(), f + " has no mipmaps: it would shimmer")
		var seen := {}
		var outside := 0
		for y in range(0, im.get_height(), 2):
			for x in range(0, im.get_width(), 2):
				var c := im.get_pixel(x, y)
				if c.a > 0.05:
					var key := c.to_rgba32() >> 8
					seen[key] = true
					outside += 0 if allowed.has(key) else 1
		_check(outside == 0, "%s: %d pixels outside the palette" % [f, outside])
		_check(seen.size() >= 8 and seen.size() <= 24, "%s: %d colours" % [f, seen.size()])

# The places kept for guests and barman: inside the room, each on its own chair or the stool, looking at its table or the counter.
func _seats() -> void:
	var cfg := preload("res://scripts/game_data.gd").load_data("bar/sample") as Dictionary
	var free := []
	for q: Dictionary in cfg["chairs"]:
		_check(absf(float(q["turn"])) <= 12.0, "a chair turned by %s degrees" % q["turn"])
		if q.has("x"):
			var t := cfg["tables"][int(q["table"])]["at"] as Array
			free.append([Vector2(q["x"], q["z"]), float(cfg["furniture"]["seat"]), Vector2(t[0], t[1])])
	var stool := cfg["stool"] as Dictionary
	free.append([Vector2(stool["at"][0], stool["at"][1]), float(stool["h"]), Vector2(stool["at"][0], cfg["counter"]["z"][0])])
	var barmen := 0
	for s: Dictionary in cfg["seats"]:
		var at := Vector3(s["at"][0], s["at"][1], s["at"][2])
		var here := Vector2(at.x, at.z)
		_check(at.x > cfg["room"]["x"][0] and at.x < cfg["room"]["x"][1] and at.z > cfg["room"]["z"][0] and at.z < cfg["room"]["z"][1] and at.y == 0.0, "a seat outside the room: %s" % at)
		var ry := deg_to_rad(float(s["ry"]))
		var looks := Vector2(-sin(ry), -cos(ry))
		if s.get("kind", "") == "barman":
			barmen += 1
			_check(at.is_equal_approx(Vector3(1.6, 0.0, 0.5)) and looks.dot(Vector2(0, 1)) > 0.99, "the barman stands at %s" % at)
			continue
		var on := free.filter(func(f: Array) -> bool: return (f[0] as Vector2).distance_to(here) < 0.01 and absf(float(f[1]) - float(s["h"])) < 0.01)
		_check(on.size() == 1, "nothing to sit on at %s" % at)
		if on.size() == 1:
			_check(looks.dot(((on[0][2] as Vector2) - here).normalized()) > 0.99, "the guest at %s looks away from his table" % at)
			free.erase(on[0])
	_check(free.is_empty() and barmen == 1, "%d chairs without a seat, %d barmen" % [free.size(), barmen])
	print("seats: %d and the barman" % ((cfg["seats"] as Array).size() - 1))

# With the real player: from the spawn to the counter, behind it and back, round T4, to T3, T1 and the window.
func _walk(place: Node3D) -> void:
	var bodies := place.find_children("*", "StaticBody3D", true, false).filter(func(b: Node) -> bool: return not place.get_node("Player").is_ancestor_of(b))
	_check(bodies.size() == BODIES.size(), "%d colliders, not %d: something else collides" % [bodies.size(), BODIES.size()])
	var at := (place.get_node("Spawn") as Node3D).position
	_check(at.is_equal_approx(Vector3(-2.55, 0.0, 5.6)), "spawn at %s" % at)
	var player := place.get_node("Player") as CharacterBody3D
	for i in 40:
		await physics_frame
	_check(absf(player.global_position.y) < 0.05, "the player stands at y %.3f, the floor is at 0" % player.global_position.y)
	var s := Vector3(at.x, 0.03, at.z)
	var ways := {
		"to the counter": [s, Vector3(-2.5, 0.03, 3.1), Vector3(0.45, 0.03, 3.1), Vector3(2.0, 0.03, 2.9), Vector3(2.0, 0.03, 1.95)],
		"behind the counter": [Vector3(2.0, 0.03, 1.95), Vector3(3.55, 0.03, 1.95), Vector3(3.55, 0.03, 0.45), Vector3(0.6, 0.03, 0.45)],
		"round T4": [s, Vector3(-2.4, 0.03, 3.1), Vector3(0.45, 0.03, 3.1), Vector3(0.45, 0.03, 5.4), s],
		"to T3": [s, Vector3(-3.3, 0.03, 5.2), Vector3(-3.3, 0.03, 3.9)],
		"to T1": [s, Vector3(-2.75, 0.03, 3.6), Vector3(-2.75, 0.03, 1.2), Vector3(-3.15, 0.03, 1.2)],
		"to the window": [s, Vector3(0.45, 0.03, 5.6), Vector3(3.3, 0.03, 5.6)],
		"round T5": [Vector3(0.45, 0.03, 5.6), Vector3(0.45, 0.03, 3.4), Vector3(3.38, 0.03, 3.4), Vector3(3.38, 0.03, 5.6)],
	}
	for k: String in ways:
		var way := ways[k] as Array
		for i in way.size() - 1:
			_check(not player.test_move(Transform3D(Basis.IDENTITY, way[i]), way[i + 1] - way[i]), "stopped on the way %s, leg %d" % [k, i])
			_check(not player.test_move(Transform3D(Basis.IDENTITY, way[i + 1]), way[i] - way[i + 1]), "stopped on the way back, %s, leg %d" % [k, i])
	for g: Array in [["spawn and T3", -2.55, 4.55, "x"], ["T3 and T4", -2.8, 4.2, "x"], ["T1 and T2", -2.75, 1.5, "x"], ["T2 and T4", -1.6, 3.1, "z"], ["T4 and T5", 0.45, 4.6, "x"], ["T5 and the east wall", 3.38, 4.6, "x"],
			["T5 and the radiator", 1.9, 5.6, "z"], ["T4 and the front wall", -1.0, 5.4, "z"], ["the stool and T5", 1.05, 3.2, "z"], ["the counter's end and the east wall", 3.55, 1.2, "x"], ["behind the counter", 2.0, 0.45, "z"], ["T1 and T3", -4.1, 2.3, "z"]]:
		var wide := _gap(place, Vector3(g[1], 0.6, g[2]), Vector3.RIGHT if g[3] == "x" else Vector3.BACK)
		print("gap between %s: %.2f m" % [g[0], wide] if String(g[0]).contains(" and ") else "gap %s: %.2f m" % [g[0], wide])
		_check(wide >= GAP, "too narrow, %s: %.2f m" % [g[0], wide])
	for t: Array in [["the counter", 2.0, 2.2, 0, -1], ["the counter from behind", 2.0, 0.45, 0, 1], ["the stool", 1.0, 3.0, 0, -1], ["the back wall", 3.55, 0.6, 0, -1], ["the east wall", 3.4, 2.4, 1, 0],
			["the west wall", -4.4, 2.4, -1, 0], ["the radiator under the window", 2.0, 5.8, 0, 1], ["the front door", -2.55, 5.9, 0, 1], ["the fridge", -0.1, 1.5, 0, -1], ["the partition", -0.4, 1.2, 1, 0],
			["the fridge from behind the counter", 0.6, 0.45, -1, 0], ["T4", -1.0, 3.2, 0, 1], ["the chairs on T1", -2.9, 1.2, -1, 0], ["a chair", 0.45, 4.2, -1, 0]]:
		_check(player.test_move(Transform3D(Basis.IDENTITY, Vector3(t[1], 0.03, t[2])), Vector3(t[3], 0, t[4])), "walked through " + str(t[0]))

# How far apart the things on both sides of this spot stand, measured 0.6 m up over a strip as deep as a man.
func _gap(place: Node3D, at: Vector3, along: Vector3) -> float:
	var space := place.get_world_3d().direct_space_state
	var skip := [(place.get_node("Player") as CharacterBody3D).get_rid()]
	var across := along.cross(Vector3.UP)
	var sides := [5.0, 5.0]
	for off: float in [-0.3, -0.15, 0.0, 0.15, 0.3]:
		for i in 2:
			var from := at + across * off
			var hit := space.intersect_ray(PhysicsRayQueryParameters3D.create(from, from + along * (5.0 if i else -5.0), 0xFFFFFFFF, skip))
			if not hit.is_empty():
				sides[i] = minf(sides[i], from.distance_to(hit["position"]))
	return float(sides[0]) + float(sides[1])
