# The militia car that waits in the wood at the end of the allotments' old road at the top Heat (#1189). The project's invented 1970s
# saloon in an invented livery (dull yellow, dark blue band, one blue lamp on the roof), no make, badge or plate: shape and paint come from
# tools/bake_plots_militia_car.py, one mesh and one picture. It is lit like everything else; only the two lamp glasses shine by themselves,
# and a short painted light lies on the grass before them.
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
	(car.get_node("Lamps") as Node3D).add_child(_pool(c["pool"]))
	return car

# What both lamps together throw on the grass before the bumper. Painted and not a light: the plants of the wood are flat cards that take light only from the
# side you look from, so a real lamp behind them lit nothing you could see. Dead grass in hard texels, thinning out in an ordered dither; no draw call when the car is gone.
static func _pool(n: Dictionary) -> MeshInstance3D:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1189
	var wide := float(n["size"][0])
	var long := float(n["size"][1])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var card := func(a: Vector3, right: Vector3, down: Vector3, uv: Rect2) -> void:
		for c: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
			st.set_uv(uv.position + uv.size * c)
			st.add_vertex(a + right * c.x + down * c.y)
	var first := -2.0 - float(n["from"])
	card.call(Vector3(-wide * 0.5, n["y"], first - long), Vector3(wide, 0, 0), Vector3(0, 0, long), Rect2(0, 0, 0.5, 1))
	for i in int(n["grass"]):
		var away := (i + rng.randf()) / float(n["grass"])  # the nearer to the lamps, the brighter its part of the picture
		var w := rng.randf_range(0.45, 0.7)
		var h := rng.randf_range(0.28, 0.5)
		var way := Vector3(w, 0, 0).rotated(Vector3.UP, rng.randf_range(-0.6, 0.6))
		var at := Vector3(rng.randf_range(-0.42, 0.42) * wide, float(n["y"]) - 0.05, first - away * long * 0.75)
		card.call(at - way * 0.5 + Vector3(0, h, 0), way, Vector3(0, -h, 0), Rect2(0.5, 0.0 if away < 0.4 else 0.5, 0.5, 0.5))
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_texture = ImageTexture.create_from_image(_grass(rng))
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.disable_fog = true  # in the night's fog its browns turn pink
	var mi := MeshInstance3D.new()
	mi.name = "Pool"
	mi.mesh = st.commit()
	mi.material_override = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return mi

# Left half: the ground seen from above, lamps at its lower edge. Right half: a tuft close to them, and under it one further off.
static func _grass(rng: RandomNumberGenerator) -> Image:
	var bayer := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
	var tones := [Pal.MUD, Pal.LOCUST_POD, Pal.WOOD, Pal.VARNISH]
	var img := Image.create(96, 72, false, Image.FORMAT_RGBA8)
	var lit := func(x: int, y: int) -> float:
		return 1.35 - (72.0 - y) / 58.0 - pow(absf(x - 23.5) / 24.0, 2.0) * 1.2
	for y in 72:
		for x in 48:  # the ground itself, or only loose blades would hang in the black
			if lit.call(x, y) > 0.1 + 0.4 * (bayer[(y % 4) * 4 + x % 4] + 0.5) / 16.0:
				img.set_pixel(x, y, tones[0 if lit.call(x, y) < 0.75 else 1])
	for i in 700:  # blades and leaves lying about, each a short stroke of one tone
		var x := rng.randi() % 48
		var y := rng.randi() % 72
		var slant := rng.randi_range(-1, 1)
		var tone: Color = tones[clampi(int(lit.call(x, y) * 2.2 + rng.randf_range(-0.6, 0.6)), 0, 3)]
		for k in rng.randi_range(2, 5):
			var q := Vector2i(x + k * slant, y + (k if slant == 0 else 0))
			if q.x >= 0 and q.x < 48 and q.y < 72 and lit.call(q.x, q.y) > 0.35:
				img.set_pixelv(q, tone)
	for far in 2:
		for i in 26:
			var x := rng.randf_range(12, 36)
			var lean := (x - 24.0) / 24.0 + rng.randf_range(-0.25, 0.25)
			var tall := rng.randi_range(14, 34)
			var tone := rng.randi_range(1, 3) - far
			for k in tall:
				var px := int(x + lean * k * k / 40.0)
				if px >= 0 and px < 48:
					img.set_pixel(48 + px, far * 36 + 35 - k, tones[maxi(tone - (1 if k < 6 else 0), 0)])
	return img

# The lit glasses: dim old bulbs, the second one weaker still; behind each its star, a picture of its own (see look()).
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
		var one := Node3D.new()
		one.name = "Lamp%d" % i
		one.position = Vector3(l["at"][i][0], l["at"][i][1], l["at"][i][2])
		lamps.add_child(one)
		for star in 2:
			var half := float(l["size"]) * (0.5 if star == 1 else 0.25)  # the glass is the middle half of the picture
			var st := SurfaceTool.new()
			st.begin(Mesh.PRIMITIVE_TRIANGLES)
			for v: Vector2 in [Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1), Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1)]:
				var on := v if star == 1 else v * 0.5
				st.set_uv(Vector2((on.x * 0.5 + 0.5 + i) * 0.5, (0.5 - on.y * 0.5 + star) * 0.5))
				st.add_vertex(Vector3(v.x * half, v.y * half, 0.01 * star))
			var part := MeshInstance3D.new()
			part.name = "Star" if star == 1 else "Glass"
			part.mesh = st.commit()
			part.material_override = glow
			part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			one.add_child(part)
	return lamps

# In the fog a far lamp looks bigger than its glass: it grows with the distance, or from the gate it would be one lost pixel. From close by there is only
# the glass: the star has drawn in behind it.
static func look(car: Node3D, l: Dictionary, eye: Vector3) -> void:
	var f: Array = l["far"]  # [metres where it starts, metres where it is biggest, times]
	var d := eye.distance_to(car.position)
	var grown := lerpf(1.0, float(f[2]), clampf(inverse_lerp(float(f[0]), float(f[1]), d), 0.0, 1.0))
	var out := clampf(inverse_lerp(float(l["star"][0]), float(l["star"][1]), d), 0.0, 1.0)
	for i in 2:
		var one := car.get_node("Lamps/Lamp%d" % i) as Node3D
		one.scale = Vector3.ONE * grown
		var star := one.get_node("Star") as Node3D
		star.visible = out > 0.0
		star.scale = Vector3(lerpf(0.5, 1.0, out), lerpf(0.5, 1.0, out), 1.0)

# Is any of it on the screen? With a margin of its own size; walls and trees do not count.
static func on_screen(car: Node3D, cam: Camera3D) -> bool:
	for x: float in [-1.3, 1.3]:
		for z: float in [-2.6, 0.0, 2.6]:
			for y: float in [0.0, 1.8]:
				if cam.is_position_in_frustum(car.transform * Vector3(x, y, z)):
					return true
	return false

# Two lamps side by side, 24 px each. Upper row: the glass, a hot spot and ribs round it. Lower row: outside the glass (half the picture wide) the hard
# little star the garden's torches have, broken up in an ordered dither: no bloom, but the eye finds it from the gate.
static func _picture(weak: float) -> Image:
	var bayer := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
	var img := Image.create(48, 48, false, Image.FORMAT_RGBA8)
	for y in 24:
		for x in 48:
			var q := Vector2(x % 24 - 11.5, y - 11.5) / 6.0  # 1 = the rim of the glass
			var dim: float = weak if x >= 24 else 0.0
			var step: float = (bayer[(y % 4) * 4 + x % 4] + 0.5) / 16.0
			var v := 1.5 - q.length() - dim - 0.3 * maxf(q.y - 0.3, 0.0)
			if q.length() < 1.0:
				img.set_pixel(x, y, Pal.FLASHLIGHT if v > 1.0 else (Pal.TORCH_BULB if v > 0.4 + 0.3 * step and x % 3 > 0 else Pal.VARNISH_LIGHT))
			elif (2.0 - q.length()) * 0.42 + (0.3 if minf(absf(q.x), absf(q.y)) < 0.1 else 0.0) - dim * 0.5 > step:
				img.set_pixel(x, y + 24, Pal.VARNISH_LIGHT if q.length() > 1.3 else Pal.TORCH_BULB)
	return img
