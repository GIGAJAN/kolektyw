# The station platform look (#648): the photo materials of the station and its platform, and the cold light from the lit window.
# Pictures: tools/bake_photo_station.py, shader: shaders/station_photo.gdshader, numbers: data/depot6/lamps.json "platform".
class_name StationPhoto
extends RefCounted

const Pal := preload("res://scripts/palette.gd")
const PHOTO := preload("res://shaders/station_photo.gdshader")
const TEX := "res://textures/photo/"
const BRICK := 0
const OLD_PLATFORM := 1
const DEPOT6_PLATFORM := 2
const HOUSE_LAYER := 1 << 18  # the station's own mesh: it must not block the light that stands behind its window
const COOKIE := 128
const RIM := 0.3  # metres of light left round the glass in the light's picture; the frame cuts them off sharply
const SASH := 0.08  # darker than this in the window picture = wood, not glass

static var _materials := {}

# offset = where the object stands, measured from its place in the old depot (the pictures are drawn in those metres).
static func material(kind: int, offset := Vector3.ZERO) -> ShaderMaterial:
	var key := [kind, offset]
	if not _materials.has(key):
		var m := ShaderMaterial.new()
		m.shader = PHOTO
		m.set_shader_parameter("kind", kind)
		m.set_shader_parameter("origin", offset)
		if kind == BRICK:
			m.set_shader_parameter("gable", [load(TEX + "station_gable.png"), load(TEX + "station_gable_w.png")])
			m.set_shader_parameter("front", _series("station_front_%d.png", 4))
			m.set_shader_parameter("back", _series("station_back_%d.png", 4))
			m.set_shader_parameter("wing", _series("station_wing_%d.png", 4))
		else:
			m.set_shader_parameter("top", _series("platform_%d.png", 5))
			if kind == OLD_PLATFORM:
				m.set_shader_parameter("steps", load(TEX + "platform_steps.png"))
			else:
				m.set_shader_parameter("east", _series("platform_east_%d.png", 2))
				m.set_shader_parameter("east_ends", load(TEX + "platform_east_ends.png"))
		_materials[key] = m
	return _materials[key]

static func _series(pattern: String, n: int) -> Array:
	var out := []
	for i in n:
		out.append(load(TEX + pattern % i))
	return out

# The lit window: a glowing pane in front of the dark one, and one spot light far behind it that throws its
# patch on the platform: the frame, bench, posts and people as hard real shadows, the dirt of the glass as the light's picture.
# (The frame as part of that picture was blurred at a low angle: Godot filters projector pictures.) The platform slab must
# cast shadows too, or the light runs past its edge and lands in rags on the ballast.
# house = the station's merged mesh; cfg = lamps.json platform.window. Returns {"light", "pane"}.
static func window(parent: Node3D, house: MeshInstance3D, cfg: Dictionary, offset := Vector3.ZERO) -> Dictionary:
	var r: Array = cfg["rect"]  # x0, y0, x1, y1 of the glass
	var z := float(cfg["glassZ"]) + offset.z
	var lo := Vector3(float(r[0]) + offset.x, float(r[1]), z)
	var hi := Vector3(float(r[2]) + offset.x, float(r[3]), z)
	var tex := load(TEX + "station_window.png") as Texture2D
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_texture = tex
	glow.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	var quad := QuadMesh.new()
	quad.size = Vector2(hi.x - lo.x, hi.y - lo.y)
	quad.material = glow
	var pane := MeshInstance3D.new()
	pane.name = "StationWindowPane"
	pane.mesh = quad
	pane.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(pane)
	pane.global_position = (lo + hi) * 0.5
	pane.visibility_range_end = house.visibility_range_end

	var l := SpotLight3D.new()
	l.name = "StationWindowLight"
	l.set_meta("station_window", true)
	l.light_color = Pal.DAYLIGHT_COLD
	l.light_energy = float(cfg["energy"])
	l.spot_range = float(cfg["range"])
	l.spot_attenuation = float(cfg["attenuation"])
	l.spot_angle_attenuation = float(cfg["angleAttenuation"])
	l.shadow_enabled = true
	l.shadow_blur = 0.0
	l.light_size = 0.0
	l.shadow_caster_mask = ~HOUSE_LAYER & 0xFFFFFFFF
	l.distance_fade_enabled = true
	l.distance_fade_begin = float(cfg["fadeBegin"])
	l.distance_fade_length = float(cfg["fadeLength"])
	parent.add_child(l)
	var from: Array = cfg["light"]
	var pos := Vector3(from[0], from[1], from[2]) + offset
	l.look_at_from_position(pos, (lo + hi) * 0.5)
	var widest := 0.0
	for c in [lo, hi, Vector3(lo.x, hi.y, z), Vector3(hi.x, lo.y, z)]:
		widest = maxf(widest, (-l.global_basis.z).angle_to(c - pos))
	l.spot_angle = rad_to_deg(widest) + float(cfg["margin"])  # the soft rim of the cone stays outside the window
	var pic := tex.get_image()
	if pic != null:
		l.light_projector = ImageTexture.create_from_image(cookie(pic, l.global_transform, l.spot_angle, lo, hi))
	_frame(parent, lo, hi, z - 0.115, cfg)
	_split_house(house, z)
	return {"light": l, "pane": pane}

# The dirt of the window picture as seen from the light: black outside the glass (plus a rim that the frame covers).
# Smoothed, because its dither dots would land on the platform as a polka-dot pattern. No sashes: see _frame().
static func cookie(pic: Image, light: Transform3D, angle: float, lo: Vector3, hi: Vector3) -> Image:
	pic = pic.duplicate()
	pic.clear_mipmaps()
	pic.convert(Image.FORMAT_RGB8)
	var w := pic.get_width()
	var h := pic.get_height()
	const CELL := 8
	var dirt := Image.create_empty(w / CELL, h / CELL, false, Image.FORMAT_RGB8)
	var bright := 0.0
	for y in dirt.get_height():
		for x in dirt.get_width():
			var sum := 0.0
			var n := 0
			for i in CELL * CELL:
				var v := pic.get_pixel(x * CELL + i % CELL, y * CELL + i / CELL).v
				if v >= SASH:
					sum += v
					n += 1
			var k := sum / n if n > 0 else 0.5
			bright = maxf(bright, k)
			dirt.set_pixel(x, y, Color(k, k, k))
	var out := Image.create_empty(COOKIE, COOKIE, false, Image.FORMAT_RGB8)
	var t := tan(deg_to_rad(angle))
	for y in COOKIE:
		for x in COOKIE:
			var d := light.basis * Vector3(((x + 0.5) / COOKIE * 2.0 - 1.0) * t, (1.0 - (y + 0.5) / COOKIE * 2.0) * t, -1.0)
			if d.z < 0.001:
				continue
			var p := light.origin + d * ((lo.z - light.origin.z) / d.z)
			if p.x < lo.x - RIM or p.x > hi.x + RIM or p.y < lo.y - RIM or p.y > hi.y + RIM:
				continue
			var u := clampi(int((p.x - lo.x) / (hi.x - lo.x) * dirt.get_width()), 0, dirt.get_width() - 1)
			var v := clampi(int((hi.y - p.y) / (hi.y - lo.y) * dirt.get_height()), 0, dirt.get_height() - 1)
			var k := dirt.get_pixel(u, v).v / bright
			out.set_pixel(x, y, Color(k, k, k))
	return out

# Window frame that only throws shadows: a wall with a hole, and the sashes painted on the pane (quarters + one cross bar).
# It sits inside the real wall, so no other light notices it.
static func _frame(parent: Node3D, lo: Vector3, hi: Vector3, wall_z: float, cfg: Dictionary) -> void:
	var half := float(cfg["sashHalf"])
	var o := RIM * 2.5
	var rects := [
		Rect2(lo.x - o, lo.y - o, o, hi.y - lo.y + 2.0 * o), Rect2(hi.x, lo.y - o, o, hi.y - lo.y + 2.0 * o),
		Rect2(lo.x, lo.y - o, hi.x - lo.x, o), Rect2(lo.x, hi.y, hi.x - lo.x, o),
		Rect2(lo.x, (lo.y + hi.y) * 0.5 - half, hi.x - lo.x, half * 2.0),
	]
	for i in range(1, 4):
		rects.append(Rect2(lerpf(lo.x, hi.x, i / 4.0) - half, lo.y, half * 2.0, hi.y - lo.y))
	var st := SurfaceTool.new()
	for r: Rect2 in rects:
		var box := BoxMesh.new()
		box.size = Vector3(r.size.x, r.size.y, 0.03)
		st.append_from(box, 0, Transform3D(Basis.IDENTITY, Vector3(r.get_center().x, r.get_center().y, wall_z)))
	var m := MeshInstance3D.new()
	m.name = "StationWindowFrame"
	m.mesh = st.commit()
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	parent.add_child(m)
	m.global_transform = Transform3D.IDENTITY

# The station is one mesh. It leaves the window light's shadows as a whole, and what stands in front of the wall (canopy
# posts) comes back as a mesh that only throws shadows.
static func _split_house(house: MeshInstance3D, wall_z: float) -> void:
	house.layers = HOUSE_LAYER
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var any := false
	var f := house.mesh.get_faces()
	for i in range(0, f.size(), 3):
		if minf(f[i].z, minf(f[i + 1].z, f[i + 2].z)) + house.global_position.z > wall_z + 0.15:
			any = true
			for k in 3:
				st.add_vertex(f[i + k])
	if not any:
		return
	var m := MeshInstance3D.new()
	m.name = "StationWindowPosts"
	m.mesh = st.commit()
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	house.get_parent().add_child(m)
	m.global_transform = house.global_transform
