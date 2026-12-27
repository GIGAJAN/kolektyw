# What stands between the new works buildings (#1163): four lorries in the machine park, the old boiler you can walk into and the slab path
# in the overgrown yard. Plain blocks; numbers in data/depot6/works.json.
class_name Depot6WorksYard
extends RefCounted

const SEG := 14

static func build(z: Depot6Zone) -> Dictionary:
	var d := Depot6Works.data()
	var l: Dictionary = d["LORRIES"]
	for i in (l["x"] as Array).size():
		_lorry(z, float(l["x"][i]), float(l["z0"]), String(l["colors"][i]), d["LORRY"])
	_boiler(z, d["BOILER"])
	return {"lorries": (l["x"] as Array).size(), "slabs": _path(z, d["YARD_PATH"])}

# A lorry standing with its front at z0, facing south (the road).
static func _lorry(z: Depot6Zone, x: float, z0: float, colour: String, d: Dictionary) -> void:
	var w := float(d["w"]) / 2.0
	var l := float(d["l"])
	z.box(x - 0.45, x + 0.45, 0.62, 0.86, z0 + 0.3, z0 + l, "steel", false)                   # frame
	z.box(x - w + 0.1, x + w - 0.1, 0.5, 0.72, z0, z0 + 0.14, "steel", false)                 # bumper
	z.box(x - 0.6, x + 0.6, 0.72, 1.55, z0 + 0.14, z0 + 1.0, colour)                         # bonnet
	z.box(x - w + 0.12, x + w - 0.12, 0.86, 1.6, z0 + 1.0, z0 + 2.45, colour)                # cab
	z.box(x - w + 0.2, x + w - 0.2, 1.6, 2.15, z0 + 1.1, z0 + 2.4, "cabGlass")
	z.box(x - w + 0.16, x + w - 0.16, 2.15, 2.25, z0 + 1.05, z0 + 2.45, colour)
	z.box(x - w, x + w, 1.05, 1.17, z0 + 2.6, z0 + l, "woodDark")                             # bed and its sides
	for sx: float in [x - w, x + w - 0.06]:
		z.box(sx, sx + 0.06, 1.17, 1.75, z0 + 2.6, z0 + l, "woodDark")
	for sz: float in [z0 + 2.6, z0 + l - 0.06]:
		z.box(x - w + 0.06, x + w - 0.06, 1.17, 1.75, sz, sz + 0.06, "woodDark")
	for sz: float in [z0 + 0.95, z0 + 4.75]:
		for sx: float in [x - w + 0.18, x + w - 0.18]:
			_wheel(z, sx, sz)
	z.collider(x - w, x + w, 0.0, 1.05, z0 + 2.6, z0 + l)   # nobody crawls under it
	z.collider(x - w + 0.1, x + w - 0.1, 0.0, 0.86, z0, z0 + 2.6)

static func _wheel(z: Depot6Zone, x: float, zz: float) -> void:
	var prof := PackedVector2Array()
	for i in 10:
		prof.append(Vector2(zz, 0.48) + Vector2.from_angle(TAU * i / 10) * 0.48)
	z.merge.extrude(prof, "x", x - 0.15, x + 0.15, z.palette_name("warnBlack"))

# The boiler nobody collected: a rusty drum lying along z, open at one end. Its lowest part is sunk into the ground.
static func _boiler(z: Depot6Zone, b: Dictionary) -> void:
	var c := Vector2(b["x"], b["y"])
	var z0 := float(b["z"][0])
	var z1 := float(b["z"][1])
	var r := float(b["r"])
	var ri := r - float(b["t"])
	var rust := z.palette_name("rust")
	for i in SEG:
		var p := Vector2.from_angle(TAU * i / SEG)
		var q := Vector2.from_angle(TAU * (i + 1) / SEG)
		z.merge.extrude(PackedVector2Array([c + p * ri, c + p * r, c + q * r, c + q * ri]), "z", z0, z1, rust)
	var disc := PackedVector2Array()
	for i in SEG:
		disc.append(c + Vector2.from_angle(TAU * i / SEG) * (ri + 0.02))
	z.merge.extrude(disc, "z", z0 + 0.1, z0 + 0.16, rust)
	for e: float in [z0 + 0.9, (z0 + z1) / 2.0, z1 - 0.16]:  # seams
		for i in SEG:
			var p := Vector2.from_angle(TAU * i / SEG)
			var q := Vector2.from_angle(TAU * (i + 1) / SEG)
			z.merge.extrude(PackedVector2Array([c + p * (r - 0.01), c + p * (r + 0.04), c + q * (r + 0.04), c + q * (r - 0.01)]), "z", e, e + 0.12, rust)
	Depot6WorksRoofs._drum(z, Vector2(c.x, z0 + 1.7), 0.4, c.y + r - 0.08, c.y + r + 0.4, "rust")
	# Upright boxes in steps along the round wall, from outside in: what you bump into is what you see.
	z.collider(c.x - r, c.x + r, 0.0, c.y + r, z0 + 0.1, z0 + 0.2)
	const N := 5
	for i in N:
		var y0 := (c.y + ri) * i / N
		var y1 := (c.y + ri) * (i + 1) / N
		var half := minf(_half(y0 - c.y, ri), _half(y1 - c.y, ri))
		if i == 0:
			half = _half(y1 - c.y, ri) - 0.1   # over the curved bottom you step, you do not trip
		for sg: float in [-1.0, 1.0]:
			z.collider(minf(c.x + sg * half, c.x + sg * r), maxf(c.x + sg * half, c.x + sg * r), y0, y1, z0, z1)
	z.collider(c.x - r * 0.7, c.x + r * 0.7, c.y + ri, c.y + r, z0, z1)

static func _half(dy: float, r: float) -> float:
	return sqrt(maxf(0.0, r * r - dy * dy))

# Concrete slabs along a bent line, each a little off; returns their centres.
static func _path(z: Depot6Zone, d: Dictionary) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = int(d["seed"])
	var out := []
	for line: Array in [d["pts"], d["branch"]]:
		var left := 0.4
		for i in line.size() - 1:
			var a := Vector2(line[i][0], line[i][1])
			var b := Vector2(line[i + 1][0], line[i + 1][1])
			while left < a.distance_to(b):
				var p := a + (b - a).normalized() * left
				var yaw := rng.randf_range(-0.14, 0.14) + (PI / 2.0 if line == d["branch"] else 0.0)
				z.turned_box(p.x, p.y, float(d["size"][0]) / 2.0, float(d["size"][1]) / 2.0, 0.0, float(d["top"]) - rng.randf_range(0.0, 0.012), yaw, "concrete", false)
				out.append(p)
				left += float(d["step"])
			left -= a.distance_to(b)
	return out
