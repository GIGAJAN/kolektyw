# Screenshots of the hits of tools/overlap_audit.gd (#653). Needs a real window, NOT --headless.
#   godot --path godot -s res://tools/overlap_shots.gd -- <map> <overlap_<map>.json> <out_dir> [top=15]
# Two pictures per hit (NN_<depth>cm.png and ..._near.png). Red ball and lines = the deepest point, drawn through walls;
# yellow edges = object A, orange-red/lamp edges = object B. Markers and the brighter light exist only while this runs.
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const Audit := preload("res://scripts/overlap_audit_lib.gd")
const Palette := preload("res://scripts/palette.gd")

var _scene: Node
var _map := ""
var _hits: Array = []
var _dir_out := ""
var _cam: Camera3D
var _marks: Node3D
var _audit: Audit
var _by_label := {}
var _frames := 0
var _hit := 0
var _near := false
var _wait := 0
var _dist := 0.0
var _way := Vector3.BACK

func _initialize() -> void:
	var a := Array(OS.get_cmdline_user_args())
	if a.size() < 3:
		print("usage: overlap_shots.gd -- <map> <json> <out_dir> [top]")
		quit(1)
		return
	_map = a[0]
	var data: Dictionary = JSON.parse_string(FileAccess.get_file_as_string(a[1]))
	var top := int(a[3]) if a.size() > 3 else 15
	_hits = (data["hits"] as Array).slice(0, top)
	_dir_out = a[2]
	DirAccess.make_dir_recursive_absolute(_dir_out)
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	_scene = (load("res://scenes/places/%s.tscn" % _map) as PackedScene).instantiate()
	root.add_child(_scene)

func _setup() -> void:
	var force := []
	if "cells" in _scene:
		for c in _scene.get("cells").cells:
			force.append(c["interior"])
			(c["interior"] as Node3D).visible = true
		_scene.set_process(false)  # or the streaming hides the halls again
	_audit = Audit.new(GameData.load_data("overlap_audit"), _map)
	_audit.collect(_scene, force)
	for o in _audit.objects:
		_by_label[o["label"]] = o
	for n in root.find_children("*", "CanvasLayer", true, false):  # HUD, clock, retro pass
		(n as CanvasLayer).visible = false
	for n in _scene.find_children("*", "WorldEnvironment", true, false):
		var env := (n as WorldEnvironment).environment
		env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
		env.ambient_light_color = Palette.WHITEWASH_LIGHT
		env.ambient_light_energy = 1.0
		env.fog_enabled = false
		env.volumetric_fog_enabled = false
	var player := _scene.get_node_or_null("Player")
	if player != null:
		player.process_mode = Node.PROCESS_MODE_DISABLED
		(player as Node3D).visible = false
	_cam = Camera3D.new()
	_cam.near = 0.05
	_cam.fov = 60.0
	root.add_child(_cam)

func _process(_d: float) -> bool:
	_frames += 1
	if _frames < 20 or _scene == null:
		return false
	if _cam == null:
		_setup()
		if _hits.is_empty():
			quit(0)
		else:
			_aim()
		return false
	_cam.current = true
	_wait -= 1
	if _wait > 0:
		return false
	var h: Dictionary = _hits[_hit]
	var file := "%s/%02d_%dcm%s.png" % [_dir_out, _hit + 1, roundi(h["depth_cm"]), "_near" if _near else ""]
	root.get_texture().get_image().save_png(file)
	print("SHOT %s dist=%.1f" % [file, _dist * (0.5 if _near else 1.0)])
	if _near:
		_near = false
		_hit += 1
		if _hit >= _hits.size():
			quit(0)
			return false
		_aim()
	else:
		_near = true
		_place_camera(_v(h["point"]), _dist * 0.5)
	return false

func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

# Picks the distance from the smaller object's size and the direction (of 12, slightly from above) with the least in the way.
func _aim() -> void:
	var h: Dictionary = _hits[_hit]
	var p := _v(h["point"])
	var small := minf(_v(h["a_size"]).length(), _v(h["b_size"]).length())
	_dist = clampf(small * 1.6, 2.5, 6.0)
	var best := INF
	for el in [25.0, 55.0]:
		for i in 6 if el > 40.0 else 8:
			var az := TAU * i / (6.0 if el > 40.0 else 8.0) + (0.3 if el > 40.0 else 0.0)
			var dir := Vector3(cos(az) * cos(deg_to_rad(el)), sin(deg_to_rad(el)), sin(az) * cos(deg_to_rad(el)))
			var score := _score(p, dir, _dist, h) + _score(p, dir, _dist * 0.5, h) * 0.5 + (0.1 if el > 40.0 else 0.0)
			if score < best:
				best = score
				_way = dir
	_mark(h, p)
	_place_camera(p, _dist)

# Lower is better: other things between camera and point, or the camera inside a solid.
func _score(p: Vector3, dir: Vector3, dist: float, h: Dictionary) -> float:
	var eye := p + dir * dist
	var score := 0.0
	for o in _audit.objects:
		var box := AABB(o["lo"], o["hi"] - o["lo"]).grow(0.05)
		var holds := box.has_point(eye)
		if not holds and box.intersects_segment(eye, p) == null:
			continue
		var tm := _audit.triangle_mesh(o)
		if holds and o["closed"] and _audit.inside(o, eye):
			score += 100.0
		var hit: Dictionary = tm.intersect_segment(eye, p.lerp(eye, 0.08))
		if not hit.is_empty():
			var own: bool = o["label"] == h["a"] or o["label"] == h["b"]
			var size: Vector3 = o["hi"] - o["lo"]
			var wall := maxf(size.x, maxf(size.y, size.z)) > 3.0  # a wall or floor in the way hides everything
			score += 0.3 if own else (4.0 if wall else 1.0) + (hit["position"] as Vector3).distance_to(p) * 0.2
	if eye.y < 0.15:
		score += 50.0
	return score

func _place_camera(p: Vector3, dist: float) -> void:
	_cam.look_at_from_position(p + _way * dist, p, Vector3.UP)
	_cam.current = true
	_wait = 6

func _mark(h: Dictionary, p: Vector3) -> void:
	if _marks != null:
		_marks.queue_free()
	_marks = Node3D.new()
	root.add_child(_marks)
	var red := _flat(Palette.WARNING_RED, true)
	var ball := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.015
	sphere.height = 0.03
	ball.mesh = sphere
	ball.material_override = red
	ball.position = p
	_marks.add_child(ball)
	_lines([p + Vector3(0, 0.05, 0), p + Vector3(0, 0.6, 0), p + Vector3(0.05, 0, 0), p + Vector3(0.4, 0, 0)], red)
	for side in [["a", Palette.SAFETY_YELLOW_FADED], ["b", Palette.CORD_ORANGE]]:
		var o: Variant = _by_label.get(h[side[0]])
		if o == null:
			print("  (no outline, label not found: %s)" % h[side[0]])
			continue
		var f: PackedVector3Array = o["faces"]
		if f.size() > 6000:
			continue  # outlines of a huge solid would cover the picture
		var pts := []
		for t in range(0, f.size(), 3):
			pts.append_array([f[t], f[t + 1], f[t + 1], f[t + 2], f[t + 2], f[t]])
		_lines(pts, _flat(side[1], false))

func _flat(c: Color, on_top: bool) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.no_depth_test = on_top
	m.render_priority = 100 if on_top else 0
	if on_top:
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA  # drawn after everything opaque
	return m

func _lines(pts: Array, mat: Material) -> void:
	var im := ImmediateMesh.new()
	im.surface_begin(Mesh.PRIMITIVE_LINES, mat)
	for p in pts:
		im.surface_add_vertex(p)
	im.surface_end()
	var mi := MeshInstance3D.new()
	mi.mesh = im
	_marks.add_child(mi)
