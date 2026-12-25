# The look sample of the seedy station bar (#1123): the scene loads, its parts and colliders are there, no part is one flat colour, one shadow lamp,
# the baked pictures keep to the palette and to 512 px / 24 colours, and the player can walk behind the counter and back.
#   godot --headless --path godot -s res://test/bar_sample_test.gd        prints "BAR SAMPLE OK"
extends SceneTree

const Pal := preload("res://scripts/palette.gd")
const PARTS := ["Look/North", "Look/East", "Look/Plain", "Look/Floor", "Look/Ceiling", "Look/Top", "Look/Counter", "Look/Bottles", "Look/Glass", "Look/Things", "Look/Lamp", "Look/Stool", "Look/Phone", "Look/Papers",
	"Look/PapersCut", "Look/PanelNorth", "Look/PanelEast", "Look/PanelSouth", "Look/PanelWest", "Look/Window", "Look/Panes", "Look/Night", "Look/Curtain", "Look/Radiator", "Look/Neon", "Look/NeonLit", "Look/NeonDead", "Look/NeonTiredLit", "Neon/Light", "Bulb/Glass", "RetroPass"]
const BODIES := ["FloorBody", "CeilingBody", "WallNorth", "WallSouth", "WallWest", "WallEast", "Counter", "Stool", "Radiator"]
const SHEETS := ["north", "east", "plain", "floor", "ceiling", "top", "counter", "bottles", "glass", "things", "phone", "papers",
	"panel_north", "panel_east", "panel_south", "panel_west", "window", "panes", "night", "curtain", "radiator", "neon"]
const MAX_TRIANGLES := 22000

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
			seen[lefts.filter(func(l: float) -> bool: return l - 0.05 < v.x).size()] = true  # 5 cm: a crooked letter leans over its own edge
		letters[part] = seen.size()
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

# From the spawn round the end of the counter to the far end behind it, and back; the counter, the walls and the stool stop him.
func _walk(place: Node3D) -> void:
	var bodies := place.find_children("*", "StaticBody3D", true, false).filter(func(b: Node) -> bool: return not place.get_node("Player").is_ancestor_of(b))
	_check(bodies.size() == BODIES.size(), "%d colliders, not %d: something else collides" % [bodies.size(), BODIES.size()])
	var at := (place.get_node("Spawn") as Node3D).position
	_check(at.is_equal_approx(Vector3(2.0, 0.0, 3.3)), "spawn at %s" % at)
	var player := place.get_node("Player") as CharacterBody3D
	for i in 40:
		await physics_frame
	_check(absf(player.global_position.y) < 0.05, "the player stands at y %.3f, the floor is at 0" % player.global_position.y)
	var way := [Vector3(at.x, 0.03, at.z), Vector3(3.55, 0.03, 2.4), Vector3(3.55, 0.03, 0.45), Vector3(0.5, 0.03, 0.45)]
	for i in way.size() - 1:
		_check(not player.test_move(Transform3D(Basis.IDENTITY, way[i]), way[i + 1] - way[i]), "stopped on the way in, leg %d" % i)
		_check(not player.test_move(Transform3D(Basis.IDENTITY, way[i + 1]), way[i] - way[i + 1]), "stopped on the way back, leg %d" % i)
	for t: Array in [["the counter", 2.0, 2.2, 0, -1], ["the counter from behind", 2.0, 0.45, 0, 1], ["the stool", 1.0, 3.0, 0, -1], ["the back wall", 3.55, 0.6, 0, -1], ["the east wall", 3.4, 2.4, 1, 0],
			["the west wall", 0.6, 3.0, -1, 0], ["the radiator under the window", 2.0, 3.3, 0, 1]]:
		_check(player.test_move(Transform3D(Basis.IDENTITY, Vector3(t[1], 0.03, t[2])), Vector3(t[3], 0, t[4])), "walked through " + str(t[0]))
