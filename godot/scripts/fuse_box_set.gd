# The model of the electrical box of depot 6 (#846) and the things inside it: built in code, every surface painted once with
# its own grime (never one flat colour), colours from palette.gd only. A PROVISIONAL look: the art worker does the accepted
# sample later (#845). Local space: 0 = the middle of the box's back on the wall, x right, y up, +z out of the wall.
extends RefCounted

const Kit := preload("res://scripts/prop_kit.gd")
const Art := preload("res://scripts/title_stairwell_art.gd")   # Sheet: metres in, hard pixels out
const WALL_T := 0.012   # thickness of the steel sheet

static var _mats := {}

# Half the outline of each thing as seen from the front (metres): where the torch picks it, and its patch on the back board.
const HALF := {"relay_silver": Vector2(0.055, 0.075), "circuit_board": Vector2(0.095, 0.075), "telephone_cable": Vector2(0.09, 0.09)}

# The whole case with its door. Returns {node, door}; turn door.rotation.y to open it (0 = shut). `slots` = [[x, y, item]]:
# the back board keeps a clean patch with screw holes under each thing, which shows once it has been taken. `up` = how high
# the middle of the box hangs (the lower conduit reaches the floor), `drop` = how far the rust has run down the wall.
static func build_model(size: Vector3, slots: Array, draw_range: float, up: float, drop: float) -> Dictionary:
	var root := Node3D.new()
	var w := size.x
	var h := size.y
	var d := size.z
	var shell := _mat("shell", func() -> Art.Sheet: return _paint_steel(0.8, 0.3, 8461, false))
	var back := _mat("back" + str(slots.hash()), func() -> Art.Sheet: return _paint_back(w, h, slots))
	var frame := _mat("frame", func() -> Art.Sheet: return _paint_skin([Palette.STEEL_DARK, Palette.FOG_RAID, Palette.RUST], 8466))
	Kit.quad(back, Vector3(-w * 0.5, h * 0.5, 0.012), Vector3(w, 0, 0), Vector3(0, -h, 0), root)
	for side: float in [-1.0, 1.0]:
		Kit.box(shell, Vector3(side * (w - WALL_T) * 0.5, 0, d * 0.5), Vector3(WALL_T, h, d), root, Rect2(0.1 if side < 0 else 0.55, 0, 0.3, 1))
		Kit.box(shell, Vector3(0, side * (h - WALL_T) * 0.5, d * 0.5), Vector3(w - WALL_T * 2.0, WALL_T, d), root, Rect2(0, 0.6 if side < 0 else 0.1, 1, 0.35))
		# the dark gasket frame round the opening: the outline of the thing from far away
		Kit.box(frame, Vector3(side * (w * 0.5 - 0.012), 0, d + 0.002), Vector3(0.03, h + 0.012, 0.012), root)
		Kit.box(frame, Vector3(0, side * (h * 0.5 - 0.012), d + 0.002), Vector3(w + 0.012, 0.03, 0.012), root)
	Kit.box(shell, Vector3(0, h * 0.5 + 0.012, d * 0.55), Vector3(w + 0.05, 0.022, d * 1.1 + 0.02), root, Rect2(0, 0.05, 1, 0.3))   # a rain lip
	# Conduits: up the wall from the top, down to the floor, each with its saddle clips
	var pipe := _mat("pipe", func() -> Art.Sheet: return _paint_steel(0.1, 0.4, 8462, true))
	Kit.bar(pipe, Vector3(-0.14, h * 0.5, 0.06), Vector3(-0.14, h * 0.5 + 1.5, 0.04), 0.055, root)
	Kit.bar(pipe, Vector3(0.14, -h * 0.5, 0.06), Vector3(0.14, -up, 0.04), 0.05, root)
	for at: Vector3 in [Vector3(-0.14, h * 0.5 + 0.35, 0.045), Vector3(-0.14, h * 0.5 + 1.1, 0.04), Vector3(0.14, -h * 0.5 - 0.3, 0.045), Vector3(0.14, -up + 0.12, 0.04)]:
		Kit.box(frame, at, Vector3(0.11, 0.03, 0.07), root)
	# Rust that rain has carried down the wall under it
	var stain := _mat("stain", func() -> Art.Sheet: return _paint_streaks(w + 0.1, drop), true)
	Kit.quad(stain, Vector3(-(w + 0.1) * 0.5, -h * 0.5 + 0.01, 0.006), Vector3(w + 0.1, 0, 0), Vector3(0, -drop, 0), root)
	var hinge := _mat("hinge", func() -> Art.Sheet: return _paint_rusty(8463))
	for y: float in [-h * 0.32, h * 0.32]:
		Kit.bar(hinge, Vector3(-w * 0.5 - 0.008, y - 0.065, d + 0.016), Vector3(-w * 0.5 - 0.008, y + 0.065, d + 0.016), 0.036, root)

	var door := Kit.node(root, Vector3(-w * 0.5, 0, d + 0.01))
	door.name = "Door"
	var front := _mat("door", func() -> Art.Sheet: return _paint_door(w, h))
	var inside := _mat("door_in", func() -> Art.Sheet: return _paint_steel(w, h, 8464, true))
	_door_face(front, w, h, 0.018, 1.0, door)
	_door_face(inside, w, h, 0.0, -1.0, door)
	for y: float in [-h * 0.5, h * 0.5]:
		Kit.box(frame, Vector3(w * 0.5, y, 0.01), Vector3(w, 0.014, 0.022), door)
	for x: float in [0.0, w]:
		Kit.box(frame, Vector3(x, 0, 0.01), Vector3(0.014, h, 0.022), door)
	# The pressed frame line a hand's width inside the edge
	for y: float in [-h * 0.5 + 0.045, h * 0.5 - 0.045]:
		Kit.box(frame, Vector3(w * 0.5, y, 0.021), Vector3(w - 0.09, 0.012, 0.006), door)
	for x: float in [0.045, w - 0.045]:
		Kit.box(frame, Vector3(x, 0, 0.021), Vector3(0.012, h - 0.09, 0.006), door)
	# Lock plate with its keyhole, and the hasp painted over long ago
	Kit.box(hinge, Vector3(w - 0.085, -0.03, 0.024), Vector3(0.065, 0.13, 0.012), door)
	Kit.box(_mat("hole", func() -> Art.Sheet: return _paint_skin([Palette.NEAR_BLACK, Palette.WARNING_BLACK, Palette.RUST], 8467)), Vector3(w - 0.085, -0.045, 0.031), Vector3(0.014, 0.034, 0.003), door)
	Kit.bar(_mat("silver", func() -> Art.Sheet: return _paint_skin([Palette.ALUMINIUM, Palette.ALUMINIUM_LIGHT, Palette.STEEL_DARK], 8471)), Vector3(w - 0.085, 0.0, 0.032), Vector3(w - 0.085, 0.016, 0.032), 0.022, door)
	_range(root, draw_range)
	return {"node": root, "door": door}

# The door sheet as a grid, so a kick can be pushed into it (a dent low on the right, a smaller one up left).
static func _door_face(m: Material, w: float, h: float, z: float, facing: float, parent: Node3D) -> void:
	var s := Kit.st()
	var nx := 10
	var ny := 14
	var at := func(i: int, j: int) -> Array:
		var u := float(i) / nx
		var v := float(j) / ny
		var p := Vector2(u * w, (0.5 - v) * h)
		var dent := 0.014 * maxf(0.0, 1.0 - p.distance_to(Vector2(w * 0.7, -h * 0.22)) / 0.13) + 0.007 * maxf(0.0, 1.0 - p.distance_to(Vector2(w * 0.28, h * 0.3)) / 0.08)
		var n := Vector3(0, 0, facing)
		return [Vector3(p.x, p.y, z - dent), Vector2(u if facing > 0 else 1.0 - u, v), n]
	for i in nx:
		for j in ny:
			Kit.four(s, [at.call(i, j), at.call(i + 1, j), at.call(i + 1, j + 1), at.call(i, j + 1)])
	s.generate_normals()
	Kit.done(s, m, parent)

# One takeable thing (or a porcelain fuse that stays), standing on the back board. Returns the node; `half` = its outline.
static func part(item_id: String) -> Dictionary:
	var n := Node3D.new()
	var half: Vector2 = HALF[item_id]
	var bake := _mat("bakelite", func() -> Art.Sheet: return _paint_skin([Palette.GUARD_BATON, Palette.FELT_BLACK, Palette.GUARD_BATON_GRIP], 8470))
	var metal := _mat("silver", func() -> Art.Sheet: return _paint_skin([Palette.ALUMINIUM, Palette.ALUMINIUM_LIGHT, Palette.STEEL_DARK], 8471))
	var copper := _mat("copper", func() -> Art.Sheet: return _paint_skin([Palette.COPPER, Palette.COPPER_DARK, Palette.RUST], 8472))
	match item_id:
		"relay_silver":   # a small contactor: bakelite body, silver contacts on top, copper screws, a paper label
			Kit.box(bake, Vector3(0, 0, 0.045), Vector3(0.1, 0.13, 0.08), n)
			Kit.box(bake, Vector3(0, 0, 0.095), Vector3(0.07, 0.07, 0.025), n, Rect2(0.3, 0.3, 0.5, 0.5))
			for x: float in [-0.03, 0.0, 0.03]:
				Kit.box(metal, Vector3(x, 0.052, 0.09), Vector3(0.018, 0.024, 0.012), n)
				Kit.box(copper, Vector3(x, -0.052, 0.088), Vector3(0.016, 0.016, 0.01), n)
			Kit.box(_mat("label", func() -> Art.Sheet: return _paint_skin([Palette.PAPER, Palette.STRAW, Palette.RUST], 8473)), Vector3(0, -0.012, 0.109), Vector3(0.048, 0.026, 0.003), n)
		"circuit_board":
			var green := _mat("pcb", func() -> Art.Sheet: return _paint_skin([Palette.CIRCUIT_GREEN, Palette.GUARD_COCKADE, Palette.SOOT], 8474))
			Kit.box(green, Vector3(0, 0, 0.026), Vector3(0.18, 0.14, 0.008), n)
			for k in 6:
				var p := Vector3(-0.06 + (k % 3) * 0.055, 0.03 - (k / 3) * 0.06, 0.038)
				Kit.box(bake, p, Vector3(0.036, 0.022, 0.016), n)
				Kit.box(copper, p + Vector3(0.004, -0.02, -0.004), Vector3(0.028, 0.008, 0.006), n)
			for k in 4:
				Kit.bar(metal, Vector3(-0.07 + k * 0.045, 0.062, 0.028), Vector3(-0.07 + k * 0.045, 0.048, 0.045), 0.012, n)
		"telephone_cable":   # a loose coil of grey wire tied with a copper twist, the bare ends sticking out
			var sheath := _mat("phone", func() -> Art.Sheet: return _paint_skin([Palette.PHONE_GREY, Palette.LEAD_GREY, Palette.SILICATE_DARK], 8475))
			for k in 3:
				var rad := 0.082 - k * 0.011
				var last := Vector3(rad, 0, 0.03 + k * 0.018)
				for i in range(1, 15):
					var a := TAU * i / 14.0
					var q := Vector3(cos(a) * rad, sin(a) * rad * (1.0 - 0.07 * k), 0.03 + k * 0.018 + sin(a * 2.0 + k) * 0.006)
					Kit.bar(sheath, last, q, 0.017, n)
					last = q
			Kit.bar(copper, Vector3(-0.09, 0, 0.02), Vector3(-0.045, 0, 0.078), 0.01, n)
			Kit.bar(sheath, Vector3(0.08, 0, 0.05), Vector3(0.095, -0.08, 0.045), 0.015, n)
			Kit.bar(copper, Vector3(0.095, -0.08, 0.045), Vector3(0.098, -0.098, 0.047), 0.007, n)
	return {"node": n, "half": half}

# Fittings that stay: porcelain fuses with their caps, two rails and a few cut wire stubs.
static func fittings(parent: Node3D, draw_range: float) -> void:
	var porcelain := _mat("porcelain", func() -> Art.Sheet: return _paint_skin([Palette.WHITEWASH_LIGHT, Palette.WHITEWASH_DARK, Palette.SOOT], 8480))
	var cap := _mat("cap", func() -> Art.Sheet: return _paint_skin([Palette.FELT_GREY, Palette.STEEL_DARK, Palette.RUST], 8481))
	var rail := _mat("rail", func() -> Art.Sheet: return _paint_rusty(8482))
	for y: float in [0.17, -0.04]:
		Kit.box(rail, Vector3(0, y, 0.008), Vector3(0.44, 0.03, 0.008), parent)
	for k in 3:
		var x := -0.17 + k * 0.058
		Kit.box(porcelain, Vector3(x, -0.24, 0.03), Vector3(0.045, 0.085, 0.05), parent)
		Kit.box(cap, Vector3(x, -0.24, 0.063), Vector3(0.03, 0.03, 0.02), parent)
	var colours := [Palette.CABLE_BLACK, Palette.CORD_ORANGE, Palette.PHONE_GREY]
	var runs := [[Vector3(-0.1, 0.33, 0.04), Vector3(-0.13, 0.25, 0.03)], [Vector3(0.14, -0.32, 0.04), Vector3(0.19, -0.1, 0.02)], [Vector3(-0.19, 0.25, 0.02), Vector3(-0.2, -0.19, 0.03)]]
	for i in runs.size():
		var c: Color = colours[i]
		var m := _mat("wire%d" % i, func() -> Art.Sheet: return _paint_skin([c, c.lerp(Palette.SOOT, 0.3), c.lerp(Palette.DIRT, 0.4)], 8483 + i))
		Kit.bar(m, runs[i][0], runs[i][1], 0.01, parent)
	_range(parent, draw_range)

# The main switch (#847): a bakelite base with a rust-brick lever and a pilot lamp of the same red above it (MOODBOARD,
# "Fuse box"). `at` = the pivot's place on the back board. Returns {arm, lamp}: turn arm.rotation.x, swap lamp.material_override.
static func main_switch(parent: Node3D, at: Vector3, draw_range: float) -> Dictionary:
	var root := Kit.node(parent, Vector3(at.x, at.y, 0.0))
	root.name = "MainSwitch"
	var bake := _mat("bakelite", func() -> Art.Sheet: return _paint_skin([Palette.GUARD_BATON, Palette.FELT_BLACK, Palette.GUARD_BATON_GRIP], 8470))
	var metal := _mat("silver", func() -> Art.Sheet: return _paint_skin([Palette.ALUMINIUM, Palette.ALUMINIUM_LIGHT, Palette.STEEL_DARK], 8471))
	var red := _mat("lever", func() -> Art.Sheet: return _paint_skin([Palette.BRICK, Palette.BRICK_DARK, Palette.RUST], 8485))
	Kit.box(bake, Vector3(0, 0, 0.022), Vector3(0.08, 0.15, 0.028), root)
	for y: float in [-0.055, 0.055]:   # the two contacts the blade sits in
		Kit.box(metal, Vector3(0, y, 0.042), Vector3(0.026, 0.018, 0.014), root)
	for x: float in [-0.022, 0.022]:
		Kit.box(metal, Vector3(x, 0, 0.052), Vector3(0.008, 0.03, 0.034), root)
	var arm := Kit.node(root, Vector3(0, 0, 0.062))
	Kit.bar(red, Vector3.ZERO, Vector3(0, 0, 0.085), 0.022, arm)
	Kit.box(red, Vector3(0, 0, 0.098), Vector3(0.062, 0.028, 0.03), arm)
	Kit.box(bake, Vector3(0, 0.125, 0.018), Vector3(0.042, 0.042, 0.024), root)   # the lamp's collar
	var lamp := MeshInstance3D.new()
	var glass := BoxMesh.new()
	glass.size = Vector3(0.022, 0.022, 0.016)
	lamp.mesh = glass
	lamp.position = Vector3(0, 0.125, 0.036)
	root.add_child(lamp)
	_range(root, draw_range)
	return {"arm": arm, "lamp": lamp}

# Flat, unlit: the pilot lamp and the sparks give their own colour in the dark without lighting anything.
static func glow(colour: Color) -> StandardMaterial3D:
	var key := "glow" + colour.to_html()
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = colour
		_mats[key] = m
	return _mats[key]

# The shock (#847): jagged white-blue and flashlight-yellow threads off the part, and a real light for the few frames they live.
static func spark(at: Vector3, energy: float, reach: float) -> Node3D:
	var n := Node3D.new()
	n.name = "Spark"
	n.position = at
	var rng := RandomNumberGenerator.new()
	rng.seed = 847
	for i in 11:
		var a := TAU * i / 11.0 + rng.randf() * 0.4
		var last := Vector3(0, 0, 0.11)
		for k in 3:
			var far := (k + 1) * rng.randf_range(0.028, 0.055)
			var next := Vector3(cos(a) * far + rng.randf_range(-0.02, 0.02), sin(a) * far + rng.randf_range(-0.02, 0.02), 0.11 + rng.randf_range(-0.02, 0.05))
			Kit.bar(glow(Palette.DAYLIGHT_COLD if k < 2 else Palette.FLASHLIGHT), last, next, 0.008 - k * 0.002, n)
			last = next
	Kit.box(glow(Palette.DAYLIGHT_COLD), Vector3(0, 0, 0.11), Vector3(0.035, 0.035, 0.02), n)
	var light := OmniLight3D.new()
	light.name = "Light"
	light.light_color = Palette.DAYLIGHT_COLD
	light.light_energy = energy
	light.omni_range = reach
	light.position = Vector3(0, 0, 0.17)
	n.add_child(light)
	return n

static func _range(node: Node, far: float) -> void:
	for m: MeshInstance3D in node.find_children("*", "MeshInstance3D", true, false):
		m.visibility_range_end = far

static func _mat(key: String, paint: Callable, see_through := false) -> StandardMaterial3D:
	if not _mats.has(key):
		var img: Image = (paint.call() as Art.Sheet).image()
		img.generate_mipmaps()
		var m := StandardMaterial3D.new()
		m.albedo_texture = ImageTexture.create_from_image(img)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
		m.roughness = 0.9
		m.metallic_specular = 0.15
		m.cull_mode = BaseMaterial3D.CULL_DISABLED
		if see_through:
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_mats[key] = m
	return _mats[key]

# ---- the pictures ----

# A small worn surface: two shades, dirt in patches, a few specks.
static func _paint_skin(cols: Array, seed_: int) -> Art.Sheet:
	var s := Art._s(0.1, 0.1, 640.0, seed_)
	s.base([cols[0], cols[0], cols[1]], 0.03)
	s.dirt(cols[2], 0.6, 0.025, 3, 0.55, func(_u: float, v: float) -> float: return 0.3 + v * 0.3)
	for i in 14:
		s.disc(s.rng.randf() * 0.1, s.rng.randf() * 0.1, 0.0015, cols[2], 0.8, 0.5)
	return s

static func _paint_rusty(seed_: int) -> Art.Sheet:
	var s := Art._s(0.2, 0.1, 400.0, seed_)
	s.base([Palette.STEEL_DARK, Palette.RUST, Palette.STEEL_DARK], 0.025)
	s.dirt(Palette.RUST_BRIGHT, 0.7, 0.02, 4, 0.6, func(_u: float, _v: float) -> float: return 0.4)
	return s

# Grey enamel: chalky in places, grime at the bottom, rust creeping from the edges.
static func _paint_steel(w: float, h: float, seed_: int, bare: bool) -> Art.Sheet:
	var s := Art._s(w, h, 380.0, seed_)
	s.base([Palette.GUARD_GREEN_DARK, Palette.GUARD_GREEN, Palette.GUARD_GREEN_DARK, Palette.FLOOR_DARK] if not bare else [Palette.CONCRETE_DARK, Palette.FELT_GREY, Palette.CONCRETE_DARK], 0.09)
	s.dirt(Palette.STEEL_DARK, 0.6, 0.1, 2, 0.58, func(_u: float, v: float) -> float: return 0.25 + v * 0.35)
	s.dirt(Palette.RUST, 0.85, 0.035, 5, 0.72, func(u: float, v: float) -> float: return maxf(pow(v, 4.0), pow(absf(u - 0.5) * 2.0, 8.0)) * 0.6)
	for i in 5:
		s.run(s.rng.randf() * w, s.rng.randf() * h * 0.4, h * 0.35, 0.006, Palette.STEEL_DARK, 0.35)
	return s

# Only the runs themselves, the wall shows between them.
static func _paint_streaks(w: float, h: float) -> Art.Sheet:
	var s := Art._s(w, h, 200.0, 8492)
	s.p.fill(Color(Palette.RUST, 0.0))
	for i in 11:
		var x := 0.05 + s.rng.randf() * (w - 0.1)
		var long := h * s.rng.randf_range(0.35, 1.0)
		s.run(x, 0.0, long, s.rng.randf_range(0.008, 0.026), Palette.RUST, 0.85)
		s.run(x + 0.006, 0.0, long * 0.5, 0.006, Palette.RUST_BRIGHT, 0.6)
	s.rect(0.05, 0.0, w - 0.1, 0.02, Palette.SOOT, 0.6)
	return s

static func _paint_door(w: float, h: float) -> Art.Sheet:
	var s := _paint_steel(w, h, 8490, false)
	# Rust along the bottom edge and out of the two hinges
	s.dirt(Palette.RUST, 0.9, 0.03, 8, 0.55, func(_u: float, v: float) -> float: return maxf(0.0, v - 0.82) * 4.0)
	for y: float in [h * 0.5 - 0.23, h * 0.5 + 0.23]:
		s.disc(0.01, y, 0.035, Palette.RUST, 0.8, 0.7)
		s.run(0.022, y, 0.14, 0.018, Palette.RUST, 0.8)
		s.run(0.012, y, 0.08, 0.008, Palette.RUST_BRIGHT, 0.6)
	s.lip(0.025, 0.025, w - 0.05, h - 0.05, Palette.PAINT_GREEN_FADED, Palette.STEEL_DARK, 0.7)
	# The kick (the same place as the dent in the mesh): scraped to bare metal, shaded above
	s.disc(w * 0.7, h * 0.72, 0.055, Palette.STEEL_DARK, 0.3, 0.6)
	s.line(Vector2(w * 0.62, h * 0.75), Vector2(w * 0.8, h * 0.69), 0.003, Palette.ALUMINIUM, 0.7, 0.004, 0.5, 0.2)
	s.line(Vector2(w * 0.65, h * 0.78), Vector2(w * 0.73, h * 0.77), 0.002, Palette.RUST_BRIGHT, 0.8, 0.003, 0.4)
	# The faded warning plate: a yellow triangle with a bolt, and the word under it
	var cx := w * 0.5
	var top := h * 0.2
	var tall := 0.17
	for row in int(tall * s.ppm):
		var k := float(row) / (tall * s.ppm)
		s.rect(cx - 0.1 * k, top + row / s.ppm, 0.2 * k, 1.0 / s.ppm, Palette.SAFETY_YELLOW_FADED, 0.85)
	for e: Array in [[Vector2(cx, top), Vector2(cx - 0.1, top + tall)], [Vector2(cx, top), Vector2(cx + 0.1, top + tall)], [Vector2(cx - 0.1, top + tall), Vector2(cx + 0.1, top + tall)]]:
		s.line(e[0], e[1], 0.004, Palette.WARNING_BLACK, 0.85, 0.001, 0.4, 0.1)
	for e: Array in [[Vector2(cx + 0.012, top + 0.055), Vector2(cx - 0.018, top + 0.11)], [Vector2(cx - 0.018, top + 0.11), Vector2(cx + 0.014, top + 0.105)], [Vector2(cx + 0.014, top + 0.105), Vector2(cx - 0.012, top + 0.155)]]:
		s.line(e[0], e[1], 0.005, Palette.WARNING_BLACK, 0.9, 0.001, 0.3)
	s.write("ОПАСНО", cx - 0.135, top + tall + 0.035, 0.032, 0.055, 0.015, 0.0045, Palette.WHITEWASH_DARK, 0.85, 0.002, 0.4, 0.15, 0.2)
	s.dirt(Palette.GUARD_GREEN, 0.8, 0.02, 9, 0.7, func(_u: float, v: float) -> float: return 0.4 if v > 0.18 and v < 0.6 else 0.0)  # the paint has flaked off the sign
	return s

static func _paint_back(w: float, h: float, slots: Array) -> Art.Sheet:
	var s := Art._s(w, h, 380.0, 8491)
	s.base([Palette.SILICATE_DARK, Palette.GUARD_TORCH, Palette.CONCRETE_DARK], 0.08)
	s.dirt(Palette.SOOT, 0.7, 0.12, 2, 0.55, func(u: float, v: float) -> float: return 0.2 + maxf(pow(absf(u - 0.5) * 2.0, 3.0), pow(v, 3.0)) * 0.5)
	s.dirt(Palette.RUST, 0.8, 0.03, 6, 0.72, func(_u: float, v: float) -> float: return maxf(0.0, v - 0.7) * 2.0)
	for slot: Array in slots:   # the cleaner patch where each thing sat for thirty years, with its screw holes
		var half: Vector2 = HALF[slot[2]]
		var c := Vector2(w * 0.5 + slot[0], h * 0.5 - slot[1])
		s.rect(c.x - half.x, c.y - half.y, half.x * 2.0, half.y * 2.0, Palette.PAINT_GREEN_FADED, 0.5)
		s.lip(c.x - half.x, c.y - half.y, half.x * 2.0, half.y * 2.0, Palette.CONCRETE_LIGHT, Palette.SOOT, 0.5, false)
		for k: Vector2 in [Vector2(-0.7, -0.7), Vector2(0.7, 0.7)]:
			s.disc(c.x + k.x * half.x, c.y + k.y * half.y, 0.006, Palette.NEAR_BLACK)
	return s
