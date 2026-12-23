# The things on the electronics bench, built from boxes and drums (#1032). Geometry only, so an art pass can replace this file:
# the view asks for a thing by name and moves it. Units are metres, a thing stands on y = 0 at its own origin.
# No face is one flat colour: every material carries a small grimy picture mixed from two palette colours.
extends RefCounted

static var _mats := {}

static func mat(base: Color, dirt := Palette.SOOT, amount := 0.45, metal := 0.0) -> StandardMaterial3D:
	var key := "%s%s%s%s" % [base.to_html(), dirt.to_html(), amount, metal]
	if not _mats.has(key):
		var rng := RandomNumberGenerator.new()
		rng.seed = hash(key)
		var img := Image.create(32, 32, false, Image.FORMAT_RGB8)
		for y in 32:
			for x in 32:
				var k := rng.randf() * amount * 0.6
				if rng.randf() < 0.06:
					k = amount
				img.set_pixel(x, y, base.lerp(dirt, k))
		for s in 5:  # scratches
			var at := Vector2i(rng.randi_range(0, 31), rng.randi_range(0, 31))
			for i in rng.randi_range(4, 12):
				img.set_pixel((at.x + i) % 32, (at.y + i / 4) % 32, base.lerp(Palette.CONCRETE_LIGHT, 0.3))
		var m := StandardMaterial3D.new()
		m.albedo_texture = ImageTexture.create_from_image(img)
		m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
		m.roughness = 0.7 if metal > 0.0 else 0.95
		m.metallic = metal
		m.metallic_specular = 0.25 if metal > 0.0 else 0.0
		_mats[key] = m
	return _mats[key]

static func box(parent: Node3D, size: Vector3, pos: Vector3, m: Material) -> MeshInstance3D:
	var mesh := BoxMesh.new()
	mesh.size = size
	return _put(parent, mesh, pos, m)

static func drum(parent: Node3D, radius: float, height: float, pos: Vector3, m: Material, top := -1.0, sides := 10) -> MeshInstance3D:
	var mesh := CylinderMesh.new()
	mesh.bottom_radius = radius
	mesh.top_radius = radius if top < 0.0 else top
	mesh.height = height
	mesh.radial_segments = sides
	mesh.rings = 1
	return _put(parent, mesh, pos, m)

static func _put(parent: Node3D, mesh: Mesh, pos: Vector3, m: Material) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	parent.add_child(mi)
	return mi

static func node(parent: Node3D, pos := Vector3.ZERO) -> Node3D:
	var n := Node3D.new()
	n.position = pos
	if parent != null:
		parent.add_child(n)
	return n

static func _wood(shade: int) -> StandardMaterial3D:
	return mat([Palette.WOOD, Palette.WOOD_DARK, Palette.VARNISH][shade % 3], Palette.SOOT, 0.55)

static func _steel() -> StandardMaterial3D:
	return mat(Palette.CONCRETE, Palette.STEEL_DARK, 0.6, 0.6)

static func _iron_dark() -> StandardMaterial3D:
	return mat(Palette.STEEL_DARK, Palette.RUST, 0.5, 0.5)

# The plank top with what always lies on it.
static func bench_top(parent: Node3D) -> void:
	for i in 6:
		box(parent, Vector3(1.3, 0.03, 0.127), Vector3(0.0, -0.015, -0.33 + i * 0.13), _wood(i % 2))
	for x: float in [-0.43, -0.36]:  # spare tins at the back
		drum(parent, 0.028, 0.045, Vector3(x, 0.022, -0.2), mat(Palette.BRASS_DARK, Palette.RUST, 0.6, 0.5))
	# Magnifier lamp: clamp, post, arm and a ring of dull steel.
	drum(parent, 0.04, 0.025, Vector3(0.43, 0.012, -0.2), _iron_dark())
	drum(parent, 0.007, 0.26, Vector3(0.43, 0.14, -0.2), _iron_dark())
	box(parent, Vector3(0.22, 0.012, 0.012), Vector3(0.33, 0.27, -0.2), _iron_dark())
	for i in 14:
		var a := TAU * i / 14.0
		var seg := box(parent, Vector3(0.028, 0.012, 0.012), Vector3(0.22 + cos(a) * 0.055, 0.27, -0.2 + sin(a) * 0.055), _iron_dark())
		seg.rotation.y = -a + PI * 0.5
	for i in 5:  # offcuts and solder wire
		var w := box(parent, Vector3(0.05, 0.003, 0.004), Vector3(-0.42 + i * 0.013, 0.003, 0.02 + i * 0.031), mat(Palette.COPPER, Palette.RUST, 0.4, 0.6))
		w.rotation.y = i * 1.3

# The soldering station with its needle dial: {node, needle}. The dial is the heat bar: grey cold, green good, red burnt.
static func station(parent: Node3D, zone: Array) -> Dictionary:
	var n := node(parent)
	box(n, Vector3(0.14, 0.05, 0.12), Vector3(0, 0.025, 0), mat(Palette.GUARD_GREEN, Palette.SOOT, 0.5))
	box(n, Vector3(0.124, 0.006, 0.084), Vector3(0, 0.052, -0.012), mat(Palette.PAPER, Palette.STRAW, 0.5))
	var hub := Vector3(0, 0.056, 0.018)
	for i in 24:
		var v := (i + 0.5) / 24.0
		var c := Palette.LEAD_GREY if v < float(zone[0]) else (Palette.GOOD_GREEN if v <= float(zone[1]) else Palette.WARNING_RED)
		var a := lerpf(-1.25, 1.25, v)
		var t := box(n, Vector3(0.0058, 0.002, 0.016), hub + Vector3(sin(a) * 0.05, 0, -cos(a) * 0.05), mat(c, Palette.SOOT, 0.2))
		t.rotation.y = -a
	var needle := node(n, hub + Vector3(0, 0.004, 0))
	box(needle, Vector3(0.0035, 0.002, 0.052), Vector3(0, 0, -0.022), mat(Palette.NEAR_BLACK, Palette.SOOT, 0.2))
	drum(n, 0.006, 0.01, hub + Vector3(0, 0.004, 0), _iron_dark())
	drum(n, 0.01, 0.014, Vector3(0.045, 0.056, 0.042), mat(Palette.GUARD_RIBBON, Palette.SOOT, 0.4))  # knob
	return {"node": n, "needle": needle}

static func screw(parent: Node3D) -> Node3D:
	var n := node(parent)
	drum(n, 0.0095, 0.008, Vector3(0, 0.004, 0), _steel(), 0.007, 8)
	box(n, Vector3(0.015, 0.002, 0.0028), Vector3(0, 0.0085, 0), mat(Palette.NEAR_BLACK, Palette.SOOT, 0.2))
	return n

static func hole(parent: Node3D, stripped: bool) -> Node3D:
	var n := node(parent)
	drum(n, 0.007, 0.002, Vector3(0, 0.001, 0), mat(Palette.NEAR_BLACK, Palette.SOOT, 0.3))
	if stripped:
		drum(n, 0.004, 0.004, Vector3(0, 0.002, 0), mat(Palette.RUST_BRIGHT, Palette.RUST, 0.6, 0.4), 0.001, 5)
	return n

# A chip of w x d metres with its legs; `dead` = burnt.
static func chip(parent: Node3D, w: float, d: float, dead := false) -> Node3D:
	var n := node(parent)
	box(n, Vector3(w, 0.012, d), Vector3(0, 0.009, 0), mat(Palette.FELT_BLACK, Palette.RUST if dead else Palette.FELT_GREY, 0.8 if dead else 0.35))
	for i in 6:
		for s: float in [-1.0, 1.0]:
			box(n, Vector3(0.006, 0.004, 0.009), Vector3(-w * 0.5 + 0.009 + i * (w - 0.018) / 5.0, 0.003, s * (d * 0.5 + 0.003)), _steel())
	if dead:
		box(n, Vector3(w * 0.7, 0.003, 0.008), Vector3(0, 0.016, 0), mat(Palette.RUST, Palette.NEAR_BLACK, 0.7))
	else:
		drum(n, 0.0035, 0.002, Vector3(-w * 0.5 + 0.01, 0.0155, -d * 0.5 + 0.01), _steel())
		box(n, Vector3(w * 0.45, 0.001, 0.005), Vector3(0.004, 0.0155, 0.004), mat(Palette.SILICATE, Palette.FELT_BLACK, 0.7))
	return n

static func pads(parent: Node3D, w: float, d: float) -> Node3D:
	var n := node(parent)
	for i in 6:
		for s: float in [-1.0, 1.0]:
			box(n, Vector3(0.006, 0.002, 0.008), Vector3(-w * 0.5 + 0.009 + i * (w - 0.018) / 5.0, 0.001, s * (d * 0.5 - 0.005)), mat(Palette.ALUMINIUM, Palette.LEAD_GREY, 0.6, 0.6))
	return n

# A loose part, by the tin it belongs in.
static func part(parent: Node3D, type: String) -> Node3D:
	var n := node(parent)
	match type:
		"gold":  # brass pins in a dark strip
			box(n, Vector3(0.03, 0.007, 0.008), Vector3(0, 0.004, 0), mat(Palette.FELT_BLACK, Palette.FELT_GREY, 0.3))
			for i in 4:
				box(n, Vector3(0.0035, 0.004, 0.026), Vector3(-0.0105 + i * 0.007, 0.009, 0), mat(Palette.BRASS, Palette.BRASS_DARK, 0.5, 0.7))
		"palladium":  # cream ceramic capacitor on two legs
			drum(n, 0.011, 0.009, Vector3(0, 0.007, -0.003), mat(Palette.TEXT_PAPER, Palette.STRAW, 0.5))
			box(n, Vector3(0.012, 0.002, 0.004), Vector3(0, 0.012, -0.003), mat(Palette.BRICK, Palette.RUST, 0.4))
			for s: float in [-0.005, 0.005]:
				box(n, Vector3(0.0022, 0.0022, 0.018), Vector3(s, 0.002, 0.012), _steel())
		"silver":  # relay contact: a plate with two rivets
			box(n, Vector3(0.024, 0.005, 0.019), Vector3(0, 0.003, 0), mat(Palette.ALUMINIUM_LIGHT, Palette.LEAD_GREY, 0.6, 0.7))
			for s: float in [-0.006, 0.006]:
				drum(n, 0.004, 0.005, Vector3(s, 0.007, 0), mat(Palette.ALUMINIUM, Palette.FELT_BLACK, 0.5, 0.7), 0.002, 6)
		"aluminium":  # heatsink comb
			var m := mat(Palette.CONCRETE_MOSSY, Palette.ALUMINIUM, 0.8, 0.4)
			box(n, Vector3(0.03, 0.006, 0.018), Vector3(0, 0.003, 0), m)
			for i in 4:
				box(n, Vector3(0.0035, 0.016, 0.018), Vector3(-0.012 + i * 0.008, 0.012, 0), m)
		_:  # a broken lump of plastic
			var m := mat(Palette.FELT_GREY, Palette.RUST, 0.7)
			var a := box(n, Vector3(0.022, 0.01, 0.016), Vector3(-0.002, 0.005, 0), m)
			a.rotation.y = 0.5
			var b := box(n, Vector3(0.012, 0.007, 0.022), Vector3(0.008, 0.006, 0.003), m)
			b.rotation = Vector3(0.2, -0.6, 0.15)
	return n

# An open sorting tin, w x d.
static func tin(parent: Node3D, w: float, d: float) -> Node3D:
	var n := node(parent)
	var m := mat(Palette.PAINT_GREEN_FADED, Palette.RUST, 0.8, 0.3)
	box(n, Vector3(w, 0.004, d), Vector3(0, 0.002, 0), mat(Palette.STEEL_DARK, Palette.RUST, 0.6, 0.4))
	for s: float in [-1.0, 1.0]:
		box(n, Vector3(w, 0.022, 0.004), Vector3(0, 0.011, s * (d * 0.5 - 0.002)), m)
		box(n, Vector3(0.004, 0.022, d), Vector3(s * (w * 0.5 - 0.002), 0.011, 0), m)
	return n

# What lies under the board: the opened casing of the thing, w x d, with its own tell-tale lump beyond the far edge.
static func chassis(parent: Node3D, item: String, w: float, d: float) -> Node3D:
	var n := node(parent)
	var shell := _iron_dark()
	if item == "old_tv" or item == "old_radio":
		shell = _wood(2)
	elif item == "old_fridge":
		shell = mat(Palette.PLASTER, Palette.RUST, 0.7)
	elif item == "military_board":
		shell = mat(Palette.GUARD_GREEN, Palette.RUST, 0.6, 0.3)
	box(n, Vector3(w + 0.05, 0.008, d + 0.05), Vector3(0, 0.004, 0), shell)
	for s: float in [-1.0, 1.0]:
		box(n, Vector3(0.008, 0.028, d + 0.05), Vector3(s * (w * 0.5 + 0.021), 0.018, 0), shell)
	var lump := node(n, Vector3(-0.08, 0.008, -d * 0.5 - 0.045))
	_tell(lump, item)
	# the board itself
	box(n, Vector3(w, 0.008, d), Vector3(0, 0.012, 0), mat(Palette.CIRCUIT_GREEN, Palette.MUD, 0.45))
	return n

static func _tell(n: Node3D, item: String) -> void:
	match item:
		"old_tv":  # the neck and bell of the picture tube
			var bell := drum(n, 0.055, 0.08, Vector3(0, 0.04, 0), mat(Palette.CAB_GLASS, Palette.LEAD_GREY, 0.5, 0.3), 0.022)
			bell.rotation.x = PI * 0.5
			var neck := drum(n, 0.018, 0.07, Vector3(0.07, 0.03, 0), mat(Palette.GLASS_DIRTY, Palette.SOOT, 0.4, 0.2))
			neck.rotation.z = PI * 0.5
		"old_radio":  # a paper speaker and two bakelite knobs
			drum(n, 0.04, 0.02, Vector3(0, 0.01, 0), _iron_dark())
			drum(n, 0.034, 0.012, Vector3(0, 0.024, 0), mat(Palette.PAPER, Palette.RUST, 0.6), 0.038)
			drum(n, 0.012, 0.014, Vector3(0, 0.03, 0), mat(Palette.FELT_BLACK, Palette.FELT_GREY, 0.4))
			for i in 2:
				drum(n, 0.016, 0.018, Vector3(0.1 + i * 0.045, 0.012, 0), mat(Palette.VARNISH, Palette.SOOT, 0.6))
		"military_board":  # screened cans
			for i in 4:
				drum(n, 0.02, 0.045, Vector3(i * 0.052, 0.022, 0), mat(Palette.ALUMINIUM, Palette.GUARD_GREEN, 0.6, 0.6))
		"old_fridge":  # the black compressor dome
			drum(n, 0.05, 0.04, Vector3(0, 0.02, 0), mat(Palette.FELT_BLACK, Palette.RUST, 0.6, 0.3))
			drum(n, 0.05, 0.03, Vector3(0, 0.055, 0), mat(Palette.FELT_BLACK, Palette.RUST, 0.6, 0.3), 0.02)
			box(n, Vector3(0.14, 0.008, 0.008), Vector3(0.1, 0.03, 0), mat(Palette.COPPER, Palette.RUST, 0.5, 0.6))
		"relay_silver":  # copper coils
			for i in 2:
				drum(n, 0.022, 0.045, Vector3(i * 0.06, 0.022, 0), mat(Palette.COPPER, Palette.COPPER_DARK, 0.9, 0.6))
				drum(n, 0.026, 0.006, Vector3(i * 0.06, 0.047, 0), _iron_dark())
		_:
			for i in 3:
				drum(n, 0.014, 0.035, Vector3(i * 0.036, 0.018, 0), mat(Palette.GAS_BOTTLE_GREEN, Palette.ALUMINIUM, 0.5, 0.4))

# The whole thing as it lies on the bench waiting to be picked.
static func offered(parent: Node3D, item: String) -> Node3D:
	var n := node(parent)
	match item:
		"old_tv":
			box(n, Vector3(0.13, 0.09, 0.08), Vector3(0, 0.045, 0), _wood(2))
			box(n, Vector3(0.082, 0.062, 0.006), Vector3(-0.016, 0.047, 0.042), mat(Palette.CAB_GLASS, Palette.GLASS_DIRTY, 0.8, 0.3))
			for i in 2:
				box(n, Vector3(0.012, 0.012, 0.008), Vector3(0.045, 0.062 - i * 0.022, 0.044), _steel())
		"old_radio":
			box(n, Vector3(0.14, 0.065, 0.055), Vector3(0, 0.033, 0), _wood(0))
			box(n, Vector3(0.07, 0.044, 0.004), Vector3(-0.028, 0.033, 0.029), mat(Palette.STRAW, Palette.WOOD_DARK, 0.9))
			box(n, Vector3(0.046, 0.016, 0.004), Vector3(0.038, 0.044, 0.029), mat(Palette.PAPER, Palette.RUST, 0.4))
			for i in 2:
				box(n, Vector3(0.012, 0.012, 0.01), Vector3(0.025 + i * 0.028, 0.018, 0.031), _iron_dark())
		"circuit_board", "military_board":
			var war := item == "military_board"
			box(n, Vector3(0.125, 0.007, 0.085), Vector3(0, 0.004, 0), mat(Palette.GUARD_GREEN if war else Palette.CIRCUIT_GREEN, Palette.MUD, 0.5))
			for i in 4:
				var c := chip(n, 0.028, 0.018)
				c.position = Vector3(-0.038 + i % 2 * 0.045, 0.004, -0.02 + i / 2 * 0.04)
			if war:
				for i in 3:
					drum(n, 0.012, 0.025, Vector3(0.045, 0.018, -0.025 + i * 0.026), mat(Palette.ALUMINIUM, Palette.GUARD_GREEN, 0.6, 0.6))
			else:
				box(n, Vector3(0.07, 0.003, 0.008), Vector3(0, 0.008, 0.038), mat(Palette.BRASS, Palette.BRASS_DARK, 0.6, 0.7))
		_:
			var lump := node(n, Vector3(-0.03, 0, 0))
			_tell(lump, item)
	return n

# The tool in your hand, its working tip at the origin, the handle along +y.
static func tool_of(parent: Node3D, kind: String) -> Node3D:
	var n := node(parent)
	if kind == "driver":
		drum(n, 0.0028, 0.07, Vector3(0, 0.035, 0), _steel())
		drum(n, 0.011, 0.075, Vector3(0, 0.106, 0), mat(Palette.GUARD_RIBBON, Palette.SOOT, 0.55))
	else:  # soldering iron: tip, barrel, wooden grip and its cloth cord
		drum(n, 0.001, 0.02, Vector3(0, 0.01, 0), mat(Palette.COPPER_DARK, Palette.SOOT, 0.5, 0.6), 0.004)
		drum(n, 0.006, 0.06, Vector3(0, 0.05, 0), _iron_dark())
		drum(n, 0.012, 0.075, Vector3(0, 0.117, 0), _wood(0))
		drum(n, 0.004, 0.09, Vector3(0, 0.198, 0), mat(Palette.FELT_BLACK, Palette.BRICK, 0.6))
	return n

# The whole table, for a place that has no bench in its look: long side along z, you stand at -x.
static func bench_prop() -> Node3D:
	var n := Node3D.new()
	n.name = "BenchProp"
	for i in 4:
		box(n, Vector3(0.153, 0.05, 1.3), Vector3(-0.233 + i * 0.155, 0.815, 0), _wood(i % 2))
	for x: float in [-0.26, 0.26]:
		for z: float in [-0.6, 0.6]:
			box(n, Vector3(0.06, 0.79, 0.06), Vector3(x, 0.395, z), _wood(1))
	box(n, Vector3(0.2, 0.012, 0.28), Vector3(-0.06, 0.846, -0.1), mat(Palette.CIRCUIT_GREEN, Palette.MUD, 0.45))
	var s := station(n, [0.58, 0.8])
	(s["node"] as Node3D).position = Vector3(0.1, 0.84, 0.35)
	(s["node"] as Node3D).rotation.y = -PI * 0.5
	var iron := tool_of(n, "iron")
	iron.position = Vector3(-0.1, 0.852, 0.2)
	iron.rotation.x = PI * 0.5
	for i in 3:
		drum(n, 0.05, 0.05, Vector3(0.2, 0.865, -0.45 + i * 0.12), mat(Palette.BRASS_DARK, Palette.RUST, 0.6, 0.5))
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var b := BoxShape3D.new()
	b.size = Vector3(0.62, 0.84, 1.3)
	shape.shape = b
	shape.position.y = 0.42
	body.add_child(shape)
	n.add_child(body)
	return n
