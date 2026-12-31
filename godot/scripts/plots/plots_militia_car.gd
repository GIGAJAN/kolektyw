# The militia car that waits in the wood at the end of the allotments' old road at the top Heat (#1189). The project's invented 1970s
# saloon in an invented livery (dull yellow, dark blue band, one blue lamp on the roof), no make, badge or plate: shape and paint come from
# tools/bake_plots_militia_car.py, one mesh and one picture. It is lit like everything else; only the two lamp glasses shine by themselves.
# Where it stands: data/heat_signs.json PLOTS.car, always out of reach behind the wall of the wood, so it has no collider.
extends RefCounted

const Pal := preload("res://scripts/palette.gd")
const MESH := "res://places/plots/militia_car.res"
const PAINT := "res://materials/plots/militia_car.tres"

# The nose points at -z.
static func build(c: Dictionary) -> Node3D:
	var car := Node3D.new()
	car.name = "Car"
	car.position = Vector3(c["at"][0], float(c["sink"]), c["at"][1])
	car.rotation_degrees = Vector3(float(c["tilt"][0]), float(c["yaw"]), float(c["tilt"][1]))
	var body := MeshInstance3D.new()
	body.name = "Body"
	body.mesh = load(MESH) as Mesh
	body.material_override = load(PAINT) as Material
	car.add_child(body)
	car.add_child(_lamps(c["lamps"]))
	return car

# The lit glasses: dim old bulbs, the second one weaker still. They light nothing.
static func _lamps(l: Dictionary) -> Node3D:
	var lamps := Node3D.new()
	lamps.name = "Lamps"
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_texture = ImageTexture.create_from_image(_picture(l["weak"]))
	glow.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	glow.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	glow.disable_fog = true  # dim as they are, they must carry the 37 m to the gate
	glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	for i in 2:
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		for v: Vector2 in [Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1)]:
			st.set_uv(Vector2((v.x * 0.5 + 0.5 + i) * 0.5, 0.5 - v.y * 0.5))
			st.add_vertex(Vector3(v.x, v.y, 0.0) * float(l["size"]) * 0.5)
		var one := MeshInstance3D.new()
		one.name = "Lamp%d" % i
		one.mesh = st.commit()
		one.material_override = glow
		one.position = Vector3(l["at"][i][0], l["at"][i][1], l["at"][i][2])
		one.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		lamps.add_child(one)
	return lamps

# In the fog a far lamp looks bigger than its glass: the star grows with the distance, or from the gate it would be one lost pixel.
static func look(car: Node3D, l: Dictionary, eye: Vector3) -> void:
	var f: Array = l["far"]  # [metres where it starts, metres where it is biggest, times]
	var grown := lerpf(1.0, float(f[2]), clampf(inverse_lerp(float(f[0]), float(f[1]), eye.distance_to(car.position)), 0.0, 1.0))
	for i in 2:
		(car.get_node("Lamps/Lamp%d" % i) as Node3D).scale = Vector3.ONE * grown

# Two glasses side by side, 24 px each: a hot spot, ribbed glass round it, and outside the glass (half the picture wide) the hard little
# star the garden's torches have, broken up in an ordered dither: no bloom, but the eye finds it from the gate.
static func _picture(weak: float) -> Image:
	var bayer := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
	var img := Image.create(48, 24, false, Image.FORMAT_RGBA8)
	for y in 24:
		for x in 48:
			var q := Vector2(x % 24 - 11.5, y - 11.5) / 6.0  # 1 = the rim of the glass
			var dim: float = weak if x >= 24 else 0.0
			var step: float = (bayer[(y % 4) * 4 + x % 4] + 0.5) / 16.0
			var v := 1.5 - q.length() - dim - 0.3 * maxf(q.y - 0.3, 0.0)
			if q.length() < 1.0:
				if v > step * 0.6:
					img.set_pixel(x, y, Pal.FLASHLIGHT if v > 1.0 else (Pal.TORCH_BULB if v > 0.4 + 0.3 * step and x % 3 > 0 else Pal.VARNISH_LIGHT))
			elif (2.0 - q.length()) * 0.42 + (0.3 if minf(absf(q.x), absf(q.y)) < 0.1 else 0.0) - dim * 0.5 > step:
				img.set_pixel(x, y, Pal.VARNISH_LIGHT if q.length() > 1.3 else Pal.TORCH_BULB)
	return img
