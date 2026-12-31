# The whole allotment garden (#828): the scene builds, the player spawns inside the gate, walks the main path to the far end without
# bumping into anything, the fence stops him on all four sides, the elevator's plot is clear, and no picture breaks the rules (512 px, 24 colours).
#   godot --headless --path godot -s res://test/plots_site_test.gd        prints "PLOTS_SITE OK"
extends SceneTree

const MAX_TRIANGLES := 200000
const SHAPES := ["SiteTinshed", "SiteRuin", "SiteStead", "SiteTrees", "SiteGate", "SiteMesh", "SiteGreen", "SiteWrecks", "SiteHeaps", "SiteGrown", "Shed", "Roof", "Yard", "Fence"]

var _bad := 0
var _cfg: Dictionary
var _scene: Node3D
var _player: CharacterBody3D

func _initialize() -> void:
	_run()

func _check(ok: bool, what: String) -> void:
	if not ok:
		_bad += 1
		print("PLOTS_SITE FAIL: " + what)

func _run() -> void:
	root.get_node("Places").set("autostart", false)
	root.get_node("GameState").state["minutes"] = 23.0 * 60.0  # the light follows the clock (#979); _night looks at the night
	_cfg = JSON.parse_string(FileAccess.get_file_as_string("res://data/plots/site.json"))
	_scene = (load("res://scenes/places/plots.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(_scene)
	for i in 60:
		await physics_frame
	_player = _scene.get_node("Player") as CharacterBody3D
	var half := Vector2(_cfg["fence"]["half"][0], _cfg["fence"]["half"][1])
	var at := _player.position
	_check(absf(at.x) < half.x and absf(at.z) < half.y and absf(at.y) < 0.1, "the player does not stand inside: %s" % at)
	_look()
	await _undergrowth()
	_walk()
	_clear()
	await _footings()
	await _fence(half)
	_night()
	print("PLOTS_SITE %s" % ("OK" if _bad == 0 else "FAIL"))
	quit(0 if _bad == 0 else 1)

func _look() -> void:
	var tris := 0
	var mats := {}
	var names := ""
	for c in _scene.get_node("Look").get_children():
		var mi := c as MeshInstance3D
		tris += mi.mesh.get_faces().size() / 3
		mats[mi.material_override] = String(mi.name)
		names += "," + String(mi.name)
	for s: String in SHAPES:
		_check(names.contains("," + s), "nothing of the set " + s)
	_check(tris > 0 and tris < MAX_TRIANGLES, "%d triangles" % tris)
	for m: Material in mats:
		var tex: Texture2D = (m as ShaderMaterial).get_shader_parameter("tex") if m is ShaderMaterial else (m as StandardMaterial3D).albedo_texture
		_check(tex != null, mats[m] + " has no picture")
		if tex == null:
			continue
		var img := tex.get_image()
		_check(maxi(img.get_width(), img.get_height()) <= 512 and img.has_mipmaps(), "%s: %d x %d px, mipmaps %s" % [mats[m], img.get_width(), img.get_height(), img.has_mipmaps()])
		var colours := {}
		for y in img.get_height():
			for x in img.get_width():
				var c := img.get_pixel(x, y)
				if c.a > 0.5:
					colours[c.to_rgba32()] = true
		_check(colours.size() >= 8 and colours.size() <= 24, "%s: %d colours" % [mats[m], colours.size()])
	var wood := _scene.get_node("DarkEdge/Wood") as MeshInstance3D
	print("PLOTS_SITE: %d meshes, %d triangles, wood %d, %d pictures" % [_scene.get_node("Look").get_child_count(), tris, wood.mesh.get_faces().size() / 3, mats.size()])
	var lights := 0
	for l: Light3D in _scene.find_children("*", "OmniLight3D", true, false) + _scene.find_children("*", "SpotLight3D", true, false):
		if not _player.is_ancestor_of(l) and not ["Shelter", "Bed", "Stash", "ElevatorSite", "Sheds", "Stove", "ScrapStation", "StripBench", "Guardhouse", "Phone", "MapBoard", "Radio", "HeatSigns", "PoliceRaid"].has(String(_scene.get_path_to(l)).get_slice("/", 0)):
			lights += 1
	_check(lights == 1, "%d lamps, only the one by the gate should burn outside the lean-to (#830), the two sheds (#832), the anvil (#1049), the watchman's hut (#833), the elevator (#831) and the torches beyond the fence (#835)" % lights)

# By day the closed brush of the wood edge gives way to ragged plants (#996; since #1189 they stand there at night too, with the brush behind them), and at
# night the wood of the night is back, triangle for triangle.
func _undergrowth() -> void:
	var wood := _scene.get_node("DarkEdge/Wood") as MeshInstance3D
	var night := wood.mesh.get_faces()
	var state: Dictionary = root.get_node("GameState").state
	var light := _scene.get_node("Daylight")
	state["minutes"] = 13.0 * 60.0
	light.call("_look_at_the_clock")
	var uv: PackedVector2Array = wood.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]
	var plants := 0
	for i in range(0, uv.size(), 6):
		var c := (uv[i] + uv[i + 2]) * 256.0  # the middle of the card in the picture
		plants += int(c.x > 256.0 and c.x < 448.0 and c.y > 448.0)
	_check(wood.mesh.get_faces() != night and plants > 300, "no daylight undergrowth at 13:00: %d plants" % plants)
	print("PLOTS_SITE: wood by day %d triangles, %d plants of undergrowth; by night %d triangles" % [uv.size() / 3, plants, night.size() / 3])
	state["minutes"] = 23.0 * 60.0
	light.call("_look_at_the_clock")
	_check(wood.mesh.get_faces() == night and ((wood.material_override as ShaderMaterial).get_shader_parameter("sheet") as Texture2D).resource_path.ends_with("forest_sheet_day.png"), "the wood at night is not the same after a day")
	await process_frame

# The player's own body pushed along every path, first of all the main one; nothing may stand in the way.
func _walk() -> void:
	for i in (_cfg["paths"] as Array).size():
		if i == 1:
			continue  # the road outside the gate
		var pts: Array = _cfg["paths"][i]["pts"]
		for k in pts.size() - 1:
			var a := Vector3(pts[k][0], 0.05, minf(pts[k][1], 21.0))
			var b := Vector3(pts[k + 1][0], 0.05, pts[k + 1][1])
			var hit := KinematicCollision3D.new()
			var from := Transform3D(Basis.IDENTITY, a)
			if _player.test_move(from, b - a, hit):
				var left := (b - a - hit.get_travel()).length()
				_check(left < 0.9 and k == pts.size() - 2 and float(_cfg["paths"][i]["w"]) < 1.0 and not _cfg["paths"][i].has("fade"), "path %d is blocked by %s at %s" % [i, (hit.get_collider() as Node).name, hit.get_position()])  # small trails end at a door

func _clear() -> void:
	var r: Array = _cfg["flat"]["rect"]
	_check(is_equal_approx(r[2] - r[0], 8.0) and is_equal_approx(r[3] - r[1], 8.0), "the elevator's plot is not 8 x 8 m")
	var s := BoxShape3D.new()
	s.size = Vector3(r[2] - r[0], 20.0, r[3] - r[1])
	var q := PhysicsShapeQueryParameters3D.new()
	q.shape = s
	q.transform.origin = Vector3((r[0] + r[2]) * 0.5, 10.05, (r[1] + r[3]) * 0.5)
	q.exclude = [_player.get_rid()]
	for h in _player.get_world_3d().direct_space_state.intersect_shape(q):
		if String((h["collider"] as Node).name).contains("block") or _scene.get_node("ElevatorSite").is_ancestor_of(h["collider"]):
			continue  # the four footings of the mast belong there, and the elevator itself (#831)
		_check(false, "%s stands on the elevator's plot" % (h["collider"] as Node).name)

# Feet do not sink into the concrete footings: over each of the four the body comes to rest on it, a few cm up.
func _footings() -> void:
	await physics_frame
	var n := 0
	for t: Dictionary in _cfg["things"]:
		if not String(t.get("piece", "")).begins_with("block"):
			continue
		n += 1
		var hit := KinematicCollision3D.new()
		var on := _player.test_move(Transform3D(Basis.IDENTITY, Vector3(t["at"][0], 0.6, t["at"][1])), Vector3.DOWN * 0.7, hit)
		_check(on and 0.6 + hit.get_travel().y > 0.05, "the footing at %s lets the feet through" % [t["at"]])
	_check(n == 4, "%d footings" % n)

# The cold light of this place (#949) stays weak: readable, never day; the glow beyond the wood is there and is no lamp.
func _night() -> void:
	var env := (_scene.get_node("WorldEnvironment") as WorldEnvironment).environment
	var sky := env.ambient_light_energy * env.ambient_light_color.srgb_to_linear().get_luminance()
	_check(sky > 0.02 and sky < 0.3, "light from the sky: %.3f" % sky)
	_check(_scene.has_node("FarGlow"), "no glow beyond the wood")

# From many spots along each side the body is pushed straight out, on the ground and from the height of a jump off a barrel.
func _fence(half: Vector2) -> void:
	await physics_frame
	for y: float in [0.05, 1.9]:
		for side: Vector3 in [Vector3.LEFT, Vector3.RIGHT, Vector3.FORWARD, Vector3.BACK]:
			var across := Vector3(absf(side.z), 0, absf(side.x))
			var out := half.x if side.x != 0.0 else half.y
			var long := half.y if side.x != 0.0 else half.x
			var t := -long + 0.8
			while t < long - 0.7:
				var gate: Array = _cfg["fence"]["gate"]
				if side == Vector3.BACK and absf(t - float(gate[0])) < float(gate[1]) * 0.5 + 0.4:  # the gate stands open (#1189, plots_road_test.gd)
					t += 0.5
					continue
				var from := side * (out - 1.2) + across * t + Vector3(0, y, 0)
				var hit := KinematicCollision3D.new()
				_check(_player.test_move(Transform3D(Basis.IDENTITY, from), side * 4.0, hit) and hit.get_travel().length() < 1.3, "a way out at %s" % (from + side * 1.2))
				t += 0.5
