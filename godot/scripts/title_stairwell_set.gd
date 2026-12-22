# The set of the title stairwell (#655): walls, stairs, the six things that are the menu, and its lamps. Only for looking at
# from the title camera (nobody walks here): no collisions. The camera looks down -z; x is right, the floor is y 0.
extends Node3D

const DIR := "res://materials/title/"

var _cfg: Dictionary
var _mats := {}
var _bulb: OmniLight3D
var _bulb_arm: Node3D
var _glass: StandardMaterial3D
var _stove: OmniLight3D
var _rng := RandomNumberGenerator.new()
var _drop_at := 4.0

func build(cfg: Dictionary, saved: bool) -> void:
	_cfg = cfg
	_rng.seed = 655
	_shell()
	_stairs_up()
	_entrance()
	_mailboxes()
	_notices()
	_fuse_cabinet()
	_keys()
	_cellar(saved)
	_bulb_lamp()

# ---- building blocks ----

func _mat(tex: String, lit := true) -> StandardMaterial3D:
	var key := tex + ("" if lit else "!")
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_texture = load(DIR + tex + ".png")
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		m.roughness = 1.0
		m.metallic_specular = 0.0
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		if tex in ["key", "padlock", "rag"]:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
		if not lit:
			m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_mats[key] = m
	return _mats[key]

func _glow(c: Color) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	return m

func _mesh(st: SurfaceTool, m: Material, parent: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_DOUBLE_SIDED
	(parent if parent != null else self).add_child(mi)
	return mi

# A flat piece: `o` = its top-left corner as seen, `u` along the picture, `v` down the picture, `r` = part of the picture.
func _face(st: SurfaceTool, o: Vector3, u: Vector3, v: Vector3, r := Rect2(0, 0, 1, 1)) -> void:
	st.set_normal(v.cross(u).normalized())
	for k: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
		st.set_uv(r.position + r.size * k)
		st.add_vertex(o + u * k.x + v * k.y)

func _st() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

func _quad(tex: String, o: Vector3, u: Vector3, v: Vector3, parent: Node3D = null, r := Rect2(0, 0, 1, 1), lit := true) -> MeshInstance3D:
	var st := _st()
	_face(st, o, u, v, r)
	return _mesh(st, _mat(tex, lit), parent)

# A box centred at `c`: the +z face shows part `r` of the picture; the other faces take slices of it that follow their size.
func _box(tex: String, c: Vector3, s: Vector3, parent: Node3D = null, r := Rect2(0, 0, 1, 1)) -> MeshInstance3D:
	var st := _st()
	var a := c - s * 0.5
	var b := c + s * 0.5
	var kx := minf(1.0, s.z / maxf(s.x, 0.001)) * r.size.x
	var ky := minf(1.0, s.z / maxf(s.y, 0.001)) * r.size.y
	_face(st, Vector3(a.x, b.y, b.z), Vector3(s.x, 0, 0), Vector3(0, -s.y, 0), r)
	_face(st, Vector3(b.x, b.y, a.z), Vector3(-s.x, 0, 0), Vector3(0, -s.y, 0), r)
	_face(st, Vector3(b.x, b.y, b.z), Vector3(0, 0, -s.z), Vector3(0, -s.y, 0), Rect2(r.position, Vector2(kx, r.size.y)))
	_face(st, Vector3(a.x, b.y, a.z), Vector3(0, 0, s.z), Vector3(0, -s.y, 0), Rect2(r.position, Vector2(kx, r.size.y)))
	_face(st, Vector3(a.x, b.y, a.z), Vector3(s.x, 0, 0), Vector3(0, 0, s.z), Rect2(r.position, Vector2(r.size.x, ky)))
	_face(st, Vector3(a.x, a.y, b.z), Vector3(s.x, 0, 0), Vector3(0, 0, -s.z), Rect2(r.position, Vector2(r.size.x, ky)))
	return _mesh(st, _mat(tex), parent)

# A flat bar or pipe between two points.
func _bar(tex: String, a: Vector3, b: Vector3, w: float, t: float, parent: Node3D = null) -> void:
	var n := Node3D.new()
	(parent if parent != null else self).add_child(n)
	n.position = (a + b) * 0.5
	var d := (b - a).normalized()
	n.basis = Basis.looking_at(d, Vector3.UP if absf(d.y) < 0.95 else Vector3.RIGHT)
	_box(tex, Vector3.ZERO, Vector3(t, w, a.distance_to(b)), n)

func _group(pos: Vector3, yaw := 0.0, roll := 0.0) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	n.rotation_degrees = Vector3(0.0, yaw, roll)
	add_child(n)
	return n

# ---- the room ----

func _shell() -> void:
	var down := Vector3(0, -2.6, 0)
	# Left wall, then its strip past the stair opening (z -3.25 .. -4.4), then the bit of wall over the flight
	_quad("wall_right", Vector3(-1.3, 2.6, 0.9), Vector3(0, 0, -0.9), down, null, Rect2(0.5, 0, 0.4, 1))
	_quad("wall_left", Vector3(-1.3, 2.6, 0.0), Vector3(0, 0, -3.25), down, null, Rect2(0, 0, 3.25 / 4.5, 1))
	_quad("wall_right", Vector3(-1.3, 2.6, -3.25), Vector3(-1.6, 0, 0), down, null, Rect2(0, 0, 0.8, 1))
	# The far wall leaves the doorway open (x -0.75 .. 0.65), or it would keep the moonlight out
	for w: Array in [[-2.9, 2.15, 2.6], [-0.75, 1.4, 0.55], [0.65, 0.65, 2.6]]:
		_quad("wall_far", Vector3(w[0], 2.6, -4.5), Vector3(w[1], 0, 0), Vector3(0, -w[2], 0), null, Rect2((w[0] + 2.9) / 4.2, 0, w[1] / 4.2, w[2] / 2.6))
	# Right: the front pit wall, the lintel wall with the cellar door, the corridor wall, the pier with the cabinet
	_quad("wall_pit", Vector3(2.3, 2.6, -2.5), Vector3(0, 0, 3.4), Vector3(0, -3.08, 0))
	_bar("cab_side", Vector3(2.26, -0.48, -1.95), Vector3(2.26, 2.6, -1.95), 0.05, 0.05)  # the heating pipe that ruined it
	_quad("wall_side", Vector3(1.3, 2.6, -2.5), Vector3(1.0, 0, 0), Vector3(0, -3.08, 0))
	_quad("wall_right", Vector3(1.3, 2.6, -3.0), Vector3(0, 0, 0.5), down, null, Rect2(0.75, 0, 0.25, 1))
	_quad("pier", Vector3(0.7, 2.6, -3.0), Vector3(0.6, 0, 0), down)
	_quad("wall_right", Vector3(0.7, 2.6, -4.5), Vector3(0, 0, 1.5), down, null, Rect2(0, 0, 0.75, 1))
	# The lintel with the name: front face and its underside
	_quad("beam", Vector3(-1.3, 2.6, -2.5), Vector3(2.6, 0, 0), Vector3(0, -0.45, 0))
	_quad("ceiling", Vector3(-1.3, 2.15, -2.7), Vector3(2.6, 0, 0), Vector3(0, 0, 0.2), null, Rect2(0, 0.4, 1, 0.05))
	_quad("ceiling", Vector3(-1.3, 2.6, -2.7), Vector3(2.6, 0, 0), Vector3(0, -0.45, 0), null, Rect2(0, 0.5, 1, 0.1))
	_quad("floor", Vector3(-1.3, 0, -4.5), Vector3(2.6, 0, 0), Vector3(0, 0, 4.5))
	_quad("ceiling", Vector3(-1.3, 2.6, -4.5), Vector3(2.6, 0, 0), Vector3(0, 0, 5.4))
	_quad("ceiling", Vector3(1.3, 2.6, -2.5), Vector3(1.0, 0, 0), Vector3(0, 0, 3.4), null, Rect2(0.5, 0, 0.4, 0.6))
	_quad("ceiling", Vector3(-2.9, 2.6, -4.5), Vector3(1.6, 0, 0), Vector3(0, 0, 1.25), null, Rect2(0, 0, 0.6, 0.3))
	_quad("wall_right", Vector3(-1.3, 2.6, 0.9), Vector3(3.6, 0, 0), Vector3(0, -3.08, 0))  # behind the camera: keeps the light in
	# Conduit from the cabinet up into the beam, and the bulb's cable stapled along the beam
	_bar("steel", Vector3(0.82, 1.82, -2.97), Vector3(0.82, 2.6, -2.97), 0.035, 0.035)
	_quad("rag", Vector3(-0.55, 0.012, -4.4), Vector3(0.95, 0, 0.06), Vector3(-0.04, 0, 0.55))

func _stairs_up() -> void:
	for i in 7:
		var x := -0.86 - i * 0.28
		var top := (i + 1) * 0.17
		var u := i * 0.14
		_quad("step_front", Vector3(x - 0.28, top, -3.28), Vector3(0.28, 0, 0), Vector3(0, -top, 0), null, Rect2(u, 1.0 - top, 0.14 * 1.6, top))
		_quad("step_front", Vector3(x, top, -3.28), Vector3(0, 0, -1.12), Vector3(0, -0.17, 0), null, Rect2(0, fposmod(i * 0.21, 0.8), 0.9, 0.17))
		_quad("step_top", Vector3(x - 0.28, top, -4.4), Vector3(0.28, 0, 0), Vector3(0, 0, 1.12))
	# Flat-steel handrail: bent once, one baluster missing
	var a := Vector3(-0.92, 1.02, -3.34)
	var slope := Vector3(-0.28, 0.17, 0)
	_bar("steel", a, a + slope * 6.5, 0.05, 0.018)
	_bar("steel", a + Vector3(0.0, 0.0, 0.0), a + Vector3(0.13, -0.06, 0.0), 0.05, 0.018)
	_bar("steel", a + slope * 0.1 + Vector3(0, -0.45, 0), a + slope * 6.5 + Vector3(0, -0.45, 0), 0.03, 0.012)
	for i: float in [0.1, 2.0, 5.0]:
		_bar("steel", a + slope * i + Vector3(0.0, -0.86, 0), a + slope * i, 0.035, 0.018)
	# A jam-jar of cigarette ends on the second step
	var jar := _cyl(0.035, 0.09, _mat("mail_in"), Vector3(-1.22, 0.385, -3.42))
	jar.name = "Jar"

func _cyl(r: float, h: float, m: Material, pos: Vector3, parent: Node3D = null) -> MeshInstance3D:
	var c := CylinderMesh.new()
	c.top_radius = r
	c.bottom_radius = r
	c.height = h
	c.radial_segments = 8
	c.rings = 1
	var mi := MeshInstance3D.new()
	mi.mesh = c
	mi.material_override = m
	mi.position = pos
	(parent if parent != null else self).add_child(mi)
	return mi

# ---- the six things ----

func _entrance() -> void:  # "quit": x -0.7 .. 0.6, the wide leaf has a real hole for the pane
	var o := Vector3(-0.7, 2.05, -4.44)
	var hole := Rect2(0.22, 0.34, 0.34, 0.44)
	var size := Vector2(1.3, 2.05)
	var st := _st()
	for r: Rect2 in [Rect2(0, 0, size.x, hole.position.y), Rect2(0, hole.end.y, size.x, size.y - hole.end.y),
			Rect2(0, hole.position.y, hole.position.x, hole.size.y), Rect2(hole.end.x, hole.position.y, size.x - hole.end.x, hole.size.y)]:
		_face(st, o + Vector3(r.position.x, -r.position.y, 0), Vector3(r.size.x, 0, 0), Vector3(0, -r.size.y, 0), Rect2(r.position / size, r.size / size))
	_mesh(st, _mat("door_leaf"), null)
	var pane := _quad("pane", o + Vector3(hole.position.x, -hole.position.y, -0.03), Vector3(hole.size.x, 0, 0), Vector3(0, -hole.size.y, 0), null, Rect2(0, 0, 1, 1), false)
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	# Cross bars, so the light on the floor has them too
	_box("steel", Vector3(-0.31, 1.49, -4.43), Vector3(0.018, 0.46, 0.02))
	_box("steel", Vector3(-0.31, 1.52, -4.43), Vector3(0.36, 0.018, 0.02))
	# Frame
	_box("cellar", Vector3(-0.75, 1.05, -4.43), Vector3(0.1, 2.1, 0.14), null, Rect2(0, 0, 0.12, 1))
	_box("cellar", Vector3(0.65, 1.05, -4.43), Vector3(0.1, 2.1, 0.14), null, Rect2(0.2, 0, 0.12, 1))
	_box("board_frame", Vector3(-0.05, 2.1, -4.43), Vector3(1.5, 0.1, 0.14))
	var m: Dictionary = _cfg["moon"]
	var moon := SpotLight3D.new()
	moon.light_color = Palette.DAYLIGHT_COLD
	moon.light_energy = float(m["energy"])
	moon.spot_range = 7.0
	moon.spot_angle = float(m["angle"])
	moon.spot_attenuation = 0.4
	moon.light_specular = 0.0
	moon.shadow_enabled = true
	moon.shadow_blur = 0.3
	var f := Vector3(m["from"][0], m["from"][1], m["from"][2])
	var to := Vector3(m["to"][0], m["to"][1], m["to"][2])
	moon.position = f
	moon.basis = Basis.looking_at((to - f).normalized())
	add_child(moon)

func _mailboxes() -> void:  # "friends": a tin block, one bracket gone, so it hangs off the wall and sags
	var g := _group(Vector3(-1.13, 1.35, -2.62), 66.0, -1.6)
	for i in 8:
		var c := i % 4
		var r := i / 4
		var d := 0.2 + _rng.randf_range(-0.004, 0.012)
		var part := Rect2(c * 0.25, r * 0.5, 0.25, 0.5)
		var at := Vector3(-0.33 + c * 0.22, 0.14 - r * 0.28, 0.0)
		if i == 2:  # number 3 hangs open: dark inside, a letter nobody took
			_box("mail_side", at, Vector3(0.216, 0.276, d - 0.03), g)
			_quad("mail_in", at + Vector3(-0.1, 0.13, d * 0.5 - 0.01), Vector3(0.2, 0, 0), Vector3(0, -0.26, 0), g)
			var h := Node3D.new()
			h.position = at + Vector3(0.108, 0.0, d * 0.5)
			h.rotation_degrees = Vector3(0, 74, -3.0)
			g.add_child(h)
			_box("mail", Vector3(-0.108, 0, 0), Vector3(0.216, 0.27, 0.008), h, part)
		else:
			_box("mail", at, Vector3(0.217, 0.277, d), g, part)
	_box("mail_side", Vector3(0, 0.29, 0.0), Vector3(0.92, 0.02, 0.24), g, Rect2(0, 0, 1, 0.1))
	_box("mail_side", Vector3(0.448, 0.0, 0.0), Vector3(0.014, 0.57, 0.22), g)
	_box("mail_side", Vector3(-0.448, 0.0, 0.0), Vector3(0.014, 0.57, 0.22), g)
	# A newspaper stuck in number 6
	var p := _quad("tag", Vector3(-0.19, -0.045, 0.08), Vector3(0.12, 0.01, 0.0), Vector3(0.01, -0.09, 0.12), g, Rect2(0.1, 0.75, 0.8, 0.2))
	p.name = "Newspaper"

func _notices() -> void:  # "credits"
	var g := _group(Vector3(-1.2, 1.5, -1.42), 80.0, 1.8)
	g.scale = Vector3.ONE * 1.12
	_quad("board", Vector3(-0.35, 0.25, 0.012), Vector3(0.7, 0, 0), Vector3(0, -0.5, 0), g)
	for y: float in [0.26, -0.26]:
		_box("board_frame", Vector3(0.0, y, 0.015), Vector3(0.76, 0.035, 0.035), g)
	for x: float in [-0.362, 0.362]:
		_box("board_frame", Vector3(x, 0.0, 0.015), Vector3(0.035, 0.5, 0.033), g, Rect2(0, 0, 0.1, 1))

func _fuse_cabinet() -> void:  # "settings": on the pier, door ajar, the meter inside
	var g := _group(Vector3(1.0, 1.45, -3.0), 0.0, 0.7)
	_quad("cab_in", Vector3(-0.25, 0.35, 0.02), Vector3(0.5, 0, 0), Vector3(0, -0.7, 0), g)
	for x: float in [-0.25, 0.25]:
		_box("cab_side", Vector3(x, 0.0, 0.08), Vector3(0.012, 0.71, 0.16), g)
	for y: float in [-0.35, 0.35]:
		_box("cab_side", Vector3(0.0, y, 0.08), Vector3(0.51, 0.012, 0.16), g, Rect2(0, 0, 1, 0.2))
	_box("meter", Vector3(-0.045, 0.175, 0.075), Vector3(0.22, 0.27, 0.11), g)
	var h := Node3D.new()
	h.position = Vector3(0.25, 0.0, 0.165)
	h.rotation_degrees = Vector3(0, 48, -1.6)
	g.add_child(h)
	_box("cab_door", Vector3(-0.25, 0.0, 0.0), Vector3(0.5, 0.7, 0.014), h)

func _keys() -> void:  # "newGame": one key left on the plank
	var g := _group(Vector3(1.64, 1.55, -2.485), -6.0, -2.6)
	g.scale = Vector3.ONE * 1.35
	_box("keyboard", Vector3.ZERO, Vector3(0.42, 0.3, 0.024), g)
	var k := Node3D.new()
	k.position = Vector3(-0.051, 0.008, 0.05)
	k.rotation_degrees = Vector3(0, -8, 5)
	g.add_child(k)
	_quad("key", Vector3(-0.03, 0.02, 0.0), Vector3(0.07, 0, 0), Vector3(0, -0.17, 0), k)
	_bar("tag", Vector3(0.0, 0.0, 0.004), Vector3(0.105, -0.035, 0.014), 0.004, 0.004, k)
	_quad("tag", Vector3(0.068, -0.03, 0.014), Vector3(0.074, 0.012, 0.004), Vector3(-0.014, -0.1, 0.012), k)

func _cellar(saved: bool) -> void:  # "continue": three steps down in the floor on the right, the door at their end
	const EDGE := -1.5   # where the floor ends
	const RUN := 0.3
	const RISE := 0.16
	# The floor beside the camera, up to the first step
	_quad("floor", Vector3(1.3, 0.0, EDGE), Vector3(1.0, 0, 0), Vector3(0, 0, 0.9 - EDGE), null, Rect2(0, 0.35, 0.38, 0.55))
	_quad("floor", Vector3(-1.3, 0.0, 0.0), Vector3(2.6, 0, 0), Vector3(0, 0, 0.9), null, Rect2(0, 0.75, 1, 0.2))
	for i in 4:  # the painted edge of the floor, then the treads
		var z := EDGE - i * RUN
		var y := -i * RISE
		if i < 3:
			_quad("step_front", Vector3(1.3, y, z), Vector3(1.0, 0, 0), Vector3(0, -RISE, 0), null, Rect2(0, 0.1 * i, 0.9, 0.16))
		if i == 0:
			_quad("step_down", Vector3(2.3, 0.004, z + 0.3), Vector3(-1.0, 0, 0), Vector3(0, 0, -0.3))
		elif i < 3:
			_quad("step_down", Vector3(2.3, y, z + RUN), Vector3(-1.0, 0, 0), Vector3(0, 0, -RUN))
		else:
			_quad("step_top", Vector3(1.3, y, -2.5), Vector3(1.0, 0, 0), Vector3(0, 0, z + RUN + 2.5))
	# Cut side of the floor slab, a worn concrete kerb on its edge, the sawn-off post of a rail
	_quad("step_front", Vector3(1.3, 0.0, EDGE), Vector3(0, 0, -2.5 - EDGE), Vector3(0, -3 * RISE, 0), null, Rect2(0, 0.2, 0.8, 0.57))
	_box("step_down", Vector3(1.26, 0.035, -2.0), Vector3(0.1, 0.07, 1.0), null, Rect2(0, 0.0, 0.1, 0.7))
	_bar("steel", Vector3(1.26, 0.07, -1.54), Vector3(1.275, 0.36, -1.52), 0.035, 0.018)  # the rail itself went for scrap
	var c := Vector3(1.83, 0.42, -2.49)
	# Frame, black doorway behind the planks
	for x: float in [-0.47, 0.47]:
		_box("cellar", c + Vector3(x, 0.03, 0.03), Vector3(0.09, 1.86, 0.1), null, Rect2(0.02, 0, 0.1, 1))
	_box("board_frame", c + Vector3(0.0, 0.95, 0.03), Vector3(1.03, 0.09, 0.1))
	var s: Dictionary = _cfg["stove"]
	var o := c + Vector3(-0.43, 0.91, 0.004)
	var back := _quad("stove" if saved else "mail_in", o, Vector3(0.86, 0, 0), Vector3(0, -1.81, 0), null, Rect2(0, 0, 1, 1 if saved else 0), not saved)
	back.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var h := Node3D.new()
	h.position = c + Vector3(0.415, 0.0, 0.06)
	h.rotation_degrees = Vector3(0, float(s["ajar"]) if saved else 0.0, 0.8)
	add_child(h)
	_box("cellar", Vector3(-0.415, 0.0, 0.0), Vector3(0.83, 1.78, 0.035), h, Rect2(1, 0, -1, 1))
	if saved:
		_stove = OmniLight3D.new()
		_stove.light_color = Palette.FIRE
		_stove.omni_range = float(s["range"])
		_stove.light_specular = 0.0
		_stove.shadow_enabled = true  # or it would shine through the wall onto the pier
		_stove.shadow_bias = 0.03
		_stove.position = c + Vector3(-0.33, -0.35, 0.34)
		add_child(_stove)
	else:
		_quad("padlock", c + Vector3(-0.42, 0.05, 0.11), Vector3(0.12, 0.004, 0), Vector3(-0.004, -0.17, 0))

func _bulb_lamp() -> void:
	var b: Dictionary = _cfg["bulb"]
	var p := Vector3(b["pos"][0], b["pos"][1], b["pos"][2])
	_bulb_arm = _group(Vector3(p.x, 2.6, p.z))
	var len := 2.6 - p.y
	var wire := _glow(Palette.NEAR_BLACK)
	_cyl(0.006, len, wire, Vector3(0, -len * 0.5, 0), _bulb_arm).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_cyl(0.02, 0.05, wire, Vector3(0, -len + 0.055, 0), _bulb_arm).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var s := SphereMesh.new()
	s.radius = 0.034
	s.height = 0.085
	s.radial_segments = 8
	s.rings = 5
	_glass = _glow(Palette.GUARD_LENS)
	var glass := MeshInstance3D.new()
	glass.mesh = s
	glass.material_override = _glass
	glass.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	glass.position = Vector3(0, -len, 0)
	_bulb_arm.add_child(glass)
	_bulb = OmniLight3D.new()
	_bulb.light_color = Palette.FLASHLIGHT
	_bulb.omni_range = float(b["range"])
	_bulb.omni_attenuation = float(b["attenuation"])
	_bulb.light_specular = 0.0
	_bulb.shadow_enabled = true
	_bulb.shadow_bias = 0.03
	_bulb.shadow_blur = 0.4
	_bulb.position = Vector3(0, -len, 0)
	_bulb_arm.add_child(_bulb)

# Bad contact: a nervous shiver all the time, now and then a short drop. The bulb hangs in a draught.
func animate(t: float) -> void:
	var b: Dictionary = _cfg["bulb"]
	_bulb_arm.rotation = Vector3(sin(t * 0.9) * 0.6, 0.0, sin(t * 1.23 + 0.7)) * float(b["swing"])
	var k := 1.0 - float(b["flicker"]) * (0.5 + 0.5 * sin(t * 21.0) * sin(t * 7.3 + sin(t * 2.1) * 3.0))
	if t > _drop_at:
		k *= 1.0 - float(b["drop"]) * (1.0 if fmod(t * 11.0, 1.0) > 0.35 else 0.3)
		if t > _drop_at + 0.28:
			_drop_at = t + _rng.randf_range(b["dropEvery"][0], b["dropEvery"][1])
	_bulb.light_energy = float(b["energy"]) * k
	_glass.albedo_color = Palette.GUARD_LENS.lerp(Palette.FIRE, clampf((1.0 - k) * 1.2, 0.0, 0.7))
	if _stove != null:
		var s: Dictionary = _cfg["stove"]
		_stove.light_energy = float(s["energy"]) * (1.0 + float(s["flicker"]) * sin(t * 5.1) * sin(t * 3.3 + 1.0))
