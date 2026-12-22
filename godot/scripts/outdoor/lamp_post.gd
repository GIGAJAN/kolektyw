# A lamp on a concrete post for any outdoor place (#854; first used by the farm sample, meant for the night car park #860 too):
#   var lamp := LampPost.build(parent, cfg)      # adds the node "LampPost": mesh, one shadow light, collider; returns it
# cfg: at [x, z], h (m, up to 8), foot / top (thickness), ry, lean, arm (the way the lamp looks: degrees, 0 = +x, 90 = -z), out (reach),
# rise, color (a name in palette.gd), dead (true: no light, dark glass), light (same numbers as data/depot6/lamps.json "light").
# The picture (materials/pgr/lamp_post.png, tools/pgr_lamp_sheet.py) fits a post of any height. Everything is one mesh, one material + the glass.
class_name LampPost
extends RefCounted

const Pal := preload("res://scripts/palette.gd")
const MATERIAL := "res://materials/pgr/lamp_post.tres"
const PPM := 64.0              # texels per metre of the post
const SHEET := Vector2(128, 512)
const STEEL := Rect2(97, 1, 30, 254)
const LID := Rect2(97, 257, 30, 126)
const GLASS := Rect2(97, 385, 30, 126)

static func build(parent: Node3D, cfg: Dictionary) -> Node3D:
	var node := Node3D.new()
	node.name = "LampPost"
	node.position = Vector3(cfg["at"][0], 0, cfg["at"][1])
	node.rotation_degrees = Vector3(0, float(cfg.get("ry", 0.0)), float(cfg.get("lean", 0.0)))
	parent.add_child(node)
	var h := float(cfg["h"])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_post(st, h, float(cfg["foot"]) * 0.5, float(cfg["top"]) * 0.5)
	# the arm turns with the lamp, whatever way the post itself stands
	var dir := Vector3.RIGHT.rotated(Vector3.UP, deg_to_rad(float(cfg["arm"]) - float(cfg.get("ry", 0.0))))
	var side := dir.cross(Vector3.UP)
	var out := float(cfg["out"])
	var rise := float(cfg["rise"])
	var r := float(cfg["top"]) * 0.5
	for y: float in [h - 0.18, h - 0.62]:  # two clamps round the post
		_box(st, Transform3D(Basis(), Vector3(0, y, 0)), Vector3(r * 2.0 + 0.05, 0.05, r * 2.0 + 0.05), STEEL)
	var foot := dir * (r + 0.04)
	_bar(st, foot + Vector3(0, h - 0.75, 0), foot + Vector3(0, h + rise * 0.45, 0), side, 0.055)
	_bar(st, foot + Vector3(0, h + rise * 0.42, 0), dir * (out * 0.5) + Vector3(0, h + rise * 0.92, 0), side, 0.055)
	_bar(st, dir * (out * 0.48) + Vector3(0, h + rise * 0.91, 0), dir * out + Vector3(0, h + rise, 0), side, 0.055)
	_bar(st, dir * -(r + 0.01) + Vector3(0, h * 0.42, 0), dir * -(r + 0.01) + Vector3(0, h - 0.2, 0), side, 0.022)  # the feed cable down the back
	# the cobra head: a tapered housing nodding a little, the glass under it
	var b := Basis(dir, Vector3.UP, side) * Basis(Vector3.BACK, deg_to_rad(4.0))
	var c := dir * (out + 0.24) + Vector3(0, h + rise - 0.01, 0)
	_box(st, Transform3D(b, c), Vector3(0.62, 0.11, 0.26), LID, Vector2(0.72, 0.62))
	_box(st, Transform3D(b, c - dir * 0.32), Vector3(0.10, 0.09, 0.12), STEEL)
	st.generate_normals()
	var mesh := st.commit()
	var mi := MeshInstance3D.new()
	mi.name = "Post"
	mi.mesh = mesh
	mi.material_override = load(MATERIAL) as Material
	node.add_child(mi)
	var dead := bool(cfg.get("dead", false))
	var colour := (Pal.new().get_script() as GDScript).get_script_constant_map()[String(cfg["color"])] as Color
	node.add_child(_glass(Transform3D(b, c - b.y * 0.075), colour, dead))
	if not dead:
		var n: Dictionary = (cfg["light"] as Dictionary).duplicate()
		n["color"] = colour
		var lean := dir  # it leans the way the arm reaches
		n["wall"] = Vector2(lean.x, lean.z)
		var light := Depot6CobraLamps.make_light(n)  # the lamps of depot 6 (#693): one kind of lamp light in the whole game
		light.name = "Light"
		light.position = c - b.y * 0.12
		node.add_child(light)
	var shape := BoxShape3D.new()
	shape.size = Vector3(float(cfg["foot"]), h, float(cfg["foot"]))
	var body := StaticBody3D.new()
	body.name = "PostBody"
	var cs := CollisionShape3D.new()
	cs.shape = shape
	cs.position.y = h * 0.5
	body.add_child(cs)
	node.add_child(body)
	return node

# Four tapering sides from below the ground to the top, each with its own strip of the picture, and a top.
static func _post(st: SurfaceTool, h: float, a: float, b: float) -> void:
	var c := [Vector2(-1, 1), Vector2(1, 1), Vector2(1, -1), Vector2(-1, -1)]
	for i in 4:
		var p: Vector2 = c[i]
		var q: Vector2 = c[(i + 1) % 4]
		var lo0 := Vector3(p.x * a, -0.05, p.y * a)
		var lo1 := Vector3(q.x * a, -0.05, q.y * a)
		var hi0 := Vector3(p.x * b, h, p.y * b)
		var hi1 := Vector3(q.x * b, h, q.y * b)
		_quad(st, hi0, hi1, lo1, lo0, Rect2(i * 24.0 + 0.5, SHEET.y - h * PPM, 23.0, h * PPM))
	_quad(st, Vector3(-b, h, -b), Vector3(b, h, -b), Vector3(b, h, b), Vector3(-b, h, b), Rect2(4, 4, 16, 16))

static func _bar(st: SurfaceTool, a: Vector3, b: Vector3, side: Vector3, w: float) -> void:
	var x := (b - a).normalized()
	_box(st, Transform3D(Basis(x, side.cross(x), side), (a + b) * 0.5), Vector3(a.distance_to(b), w, w), STEEL)

# taper: how much narrower (y, z share) the far end (+x) is.
static func _box(st: SurfaceTool, at: Transform3D, size: Vector3, px: Rect2, taper := Vector2.ONE) -> void:
	var p := func(x: float, y: float, z: float) -> Vector3:
		var k := taper if x > 0.0 else Vector2.ONE
		return at * (Vector3(x * size.x, y * size.y * k.x, z * size.z * k.y) * 0.5)
	var long := Rect2(px.position, Vector2(minf(px.size.x, maxf(size.z, size.y) * PPM + 2.0), minf(px.size.y, size.x * PPM)))
	_quad(st, p.call(1, 1, 1), p.call(1, 1, -1), p.call(-1, 1, -1), p.call(-1, 1, 1), long)
	_quad(st, p.call(1, -1, -1), p.call(1, -1, 1), p.call(-1, -1, 1), p.call(-1, -1, -1), long)
	_quad(st, p.call(1, -1, 1), p.call(1, 1, 1), p.call(-1, 1, 1), p.call(-1, -1, 1), long)
	_quad(st, p.call(1, 1, -1), p.call(1, -1, -1), p.call(-1, -1, -1), p.call(-1, 1, -1), long)
	_quad(st, p.call(1, 1, 1), p.call(1, -1, 1), p.call(1, -1, -1), p.call(1, 1, -1), Rect2(px.position, Vector2(8, 8)))
	_quad(st, p.call(-1, 1, -1), p.call(-1, -1, -1), p.call(-1, -1, 1), p.call(-1, 1, 1), Rect2(px.position, Vector2(8, 8)))

# tl, tr, br, bl as seen from outside, laid on the pixels px.
static func _quad(st: SurfaceTool, tl: Vector3, tr: Vector3, br: Vector3, bl: Vector3, px: Rect2) -> void:
	var u := [px.position, Vector2(px.end.x, px.position.y), px.end, Vector2(px.position.x, px.end.y)]
	var v := [tl, tr, br, bl]
	for i: int in [0, 1, 2, 0, 2, 3]:
		st.set_smooth_group(-1)
		st.set_uv((u[i] as Vector2) / SHEET)
		st.add_vertex(v[i])

static func _glass(at: Transform3D, colour: Color, dead: bool) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_box(st, at, Vector3(0.46, 0.05, 0.20), GLASS, Vector2(0.8, 0.7))
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.name = "Glass"
	mi.mesh = st.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var m := (load(MATERIAL) as StandardMaterial3D).duplicate() as StandardMaterial3D
	if dead:
		m.albedo_color = Pal.CAB_GLASS
	else:
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = colour
	mi.material_override = m
	return mi
