# The things on the electronics bench (#1032, looks #1050): the view asks for a thing by name and moves it. Units are metres, a thing
# stands on y = 0 at its own origin. Every thing is one mesh (worn_mesh.gd) on the sheets painted by bench_art.gd.
# mat(), box(), drum() and node() stay for the anvil's small extras and whoever else borrows them.
extends RefCounted

const Worn := preload("res://scripts/worn_mesh.gd")
const Art := preload("res://scripts/bench_art.gd")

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

static func _skin(sheet: String, cut := false) -> StandardMaterial3D:
	var key := "sheet:%s%s" % [sheet, cut]
	if not _mats.has(key):
		var m := Worn.skin(Art.DIR + sheet + ".png")
		if cut:  # torn paper, scratches on glass: hard-edged holes
			m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
			m.alpha_scissor_threshold = 0.5
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
		_mats[key] = m
	return _mats[key]

static func _worn(rnd_seed: int, wob := 0.0) -> Worn:
	var w := Worn.new(512, rnd_seed)
	w.wob = wob
	return w

# One flat picture lying at the height y (or leaning), its own node.
static func _card(parent: Node3D, sheet: String, r: Rect2, size: Vector2, at: Transform3D, px: Vector2) -> MeshInstance3D:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	r = r.grow(-0.5)
	for q: Vector2 in [Vector2(0, 0), Vector2(1, 0), Vector2(1, 1), Vector2(0, 0), Vector2(1, 1), Vector2(0, 1)]:
		st.set_normal(at.basis.y)
		st.set_uv((r.position + r.size * q) / px)
		st.add_vertex(at * Vector3((q.x - 0.5) * size.x, 0, (q.y - 0.5) * size.y))
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	mi.material_override = _skin(sheet, true)
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

# The plywood top with what always lies on it.
static func bench_top(parent: Node3D) -> void:
	var top := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(1.3, 0.782)
	top.mesh = plane
	top.material_override = _skin("top")
	top.position = Vector3(0, 0, 0.0)
	parent.add_child(top)
	var w := _worn(1050, 0.0008)
	for x: float in [-0.43, -0.352]:  # tins of screws at the back
		w.at = Transform3D(Basis.from_euler(Vector3(0, x * 9.0, 0.02)), Vector3(x, 0, -0.215 + (x + 0.4) * 0.3))
		w.lathe([[0.026, 0.008], [0.027, 0.05], [0.0285, 0.0515], [0.028, 0.025], [0.0285, 0.0]], 12, Art.STEEL, Art.WINDING, Rect2(), 0.0012)
		for i in 7:
			w.rod(Vector3(cos(i * 2.4) * 0.012, 0.012, sin(i * 2.4) * 0.014), Vector3(cos(i * 2.4 + 0.5) * 0.02, 0.05 + 0.006 * (i % 3), sin(i * 2.4) * 0.02), 0.0016, Art.STEEL, 4)
	# The bulb lamp: a cast foot, a bent post, a ring of dull steel
	w.at = Transform3D(Basis.IDENTITY, Vector3(0.43, 0, -0.2))
	w.lathe([[0.012, 0.03], [0.02, 0.026], [0.043, 0.016], [0.046, 0.0]], 12, Art.STEEL, Art.BAKELITE, Rect2(), 0.001)
	w.tube(Worn.bend([Vector3(0, 0.02, 0), Vector3(0.004, 0.14, 0.002), Vector3(-0.012, 0.25, 0), Vector3(-0.08, 0.283, 0.0), Vector3(-0.155, 0.27, 0)]), 0.006, Art.BARREL)
	var ring := []
	for i in 17:
		ring.append(Vector3(-0.21 + cos(TAU * i / 16.0) * 0.056, 0.27 + sin(TAU * i / 16.0) * 0.006, sin(TAU * i / 16.0) * 0.056))
	w.tube(ring, 0.008, Art.STEEL)
	w.tube(Worn.bend([Vector3(0.03, 0.012, 0.02), Vector3(0.08, 0.004, 0.07), Vector3(0.05, 0.004, 0.13), Vector3(0.12, 0.004, 0.17), Vector3(0.22, 0.004, 0.15)]), 0.0035, Art.CORD, 4)
	w.at = Transform3D.IDENTITY
	# The rag, thrown down
	var net := []
	for i in 9:
		var row := []
		for k in 9:
			var u := k / 8.0 - 0.5
			var v := i / 8.0 - 0.5
			var fold := absf(sin(u * 9.0 + v * 4.0)) * 0.013 + absf(sin(v * 11.0 - u * 3.0 + 1.0)) * 0.009
			var q := Vector2(u * 0.17 + sin(v * 7.0) * 0.012, v * 0.14 + sin(u * 8.0) * 0.011).rotated(0.5)
			row.append(Vector3(0.44 + q.x, 0.002 + fold * (1.0 - 0.6 * maxf(absf(u), absf(v)) * 2.0), 0.115 + q.y))
		net.append(row)
	w.grid(net, Art.RAG, Vector3.UP, false)
	for i in 7:  # offcuts of wire and a twist of solder
		var o := Vector3(-0.44 + 0.02 * (i % 3), 0.002, 0.0 + i * 0.022)
		var a := i * 1.3 + 0.4
		w.tube(Worn.bend([o, o + Vector3(cos(a) * 0.022, 0.002, sin(a) * 0.022), o + Vector3(cos(a + 0.5) * 0.045, 0, sin(a + 0.5) * 0.045)], 2), 0.0013, Art.BIT if i % 3 else Art.SOLDER, 4)
	w.put(parent, _skin("things"))

# What level 2 of the bench brings to the top (#1050): an iron on a wire stand and a loupe on an arm. {root, iron}
static func better_tools(parent: Node3D) -> Dictionary:
	var n := node(parent)
	loupe(n, Transform3D(Basis(Vector3.UP, 0.0), Vector3(-0.372, 0, -0.10)))
	var stand := node(n, Vector3(0.165, 0, -0.205))
	stand.rotation.y = 0.25
	iron_stand(stand)
	var iron := tool_of(stand, "iron2")
	iron.transform = _in_stand()
	return {"root": n, "iron": iron}

static func _in_stand() -> Transform3D:
	return Transform3D(Basis.from_euler(Vector3(0.0, 0.0, -1.05)), Vector3(-0.052, 0.022, 0.0))

# A tin base with a wet sponge, and a coil of fence wire the iron is pushed into.
static func iron_stand(parent: Node3D) -> void:
	var w := _worn(1052, 0.001)
	w.box(Vector3(0.125, 0.008, 0.062), Vector3(0, 0.004, 0), Art.STEEL)
	w.box(Vector3(0.034, 0.012, 0.044), Vector3(-0.036, 0.013, 0.0), Art.RAG, Vector3(0, 0.1, 0))
	var dir := _in_stand().basis.y
	var x := Vector3.BACK
	var y := dir.cross(x)
	var coil := []
	for i in 46:
		var a := TAU * i / 9.0
		var r := 0.0125 + 0.004 * i / 45.0
		coil.append(Vector3(-0.012, 0.045, 0) + dir * (i * 0.00135) + x * cos(a) * r + y * sin(a) * r)
	w.tube(coil, 0.0016, Art.STEEL, 4)
	w.tube([Vector3(0.02, 0.006, 0.022), Vector3(0.012, 0.05, 0.02), Vector3(0.02, 0.06, 0.012)], 0.0018, Art.STEEL, 4)
	w.tube([Vector3(0.02, 0.006, -0.022), Vector3(0.012, 0.05, -0.02), Vector3(0.02, 0.06, -0.012)], 0.0018, Art.STEEL, 4)
	w.put(parent, _skin("things"))

# The loupe: a clamp, a jointed arm of flat steel, a real lens in a black ring over the far left of the work.
# `wide`: the ring that much bigger than its arm (in the room it is seen from the door).
static func loupe(parent: Node3D, at: Transform3D, wide := 1.0) -> void:
	var w := _worn(1053, 0.0006)
	w.at = at
	w.box(Vector3(0.046, 0.034, 0.03), Vector3(0, 0.017, 0), Art.TIN)
	w.rod(Vector3(0, 0.03, 0), Vector3(0, 0.085, 0), 0.006, Art.STEEL, 6)
	var joint := Vector3(-0.02, 0.2, -0.03)
	var hold := Vector3(0.055, 0.19, 0.005)
	for s: float in [-0.007, 0.007]:
		w.tube([Vector3(s, 0.075, 0), joint + Vector3(s, 0, 0)], 0.0028, Art.STEEL, 4)
		w.tube([joint + Vector3(0, s, 0), hold + Vector3(0, s, 0)], 0.0028, Art.STEEL, 4)
	for q: Vector3 in [Vector3(0, 0.08, 0), joint, hold]:
		w.rod(q - Vector3(0, 0, 0.011), q + Vector3(0, 0, 0.011), 0.008, Art.BAKELITE, 8, Art.LID)
	var mid := hold + Vector3(0.057, -0.010, 0.025) * wide
	var ring := []
	for i in 19:
		var a := TAU * i / 18.0
		ring.append(mid + Vector3(cos(a) * 0.046, sin(a) * 0.004, sin(a) * 0.046) * wide)
	w.tube(ring, 0.006 * lerpf(1.0, wide, 0.25), Art.BAKELITE, 6)
	w.put(parent, _skin("things"))
	_card(parent, "things", Art.LENS, Vector2(0.088, 0.088) * wide, at * Transform3D(Basis.IDENTITY, mid), Vector2(512, 512))

# The soldering station with its needle dial: {node, needle}. A panel meter off some works, let into a biscuit tin. The dial is the
# heat bar: hatched = cold, green = good, red = burnt; the green stretch is painted exactly on `zone`. `tilt`: its back is propped
# up on a block by so much, to be read from above; the tin's front edge stays at z = 0.06.
static func station(parent: Node3D, zone: Array, tilt := 0.0) -> Dictionary:
	var n := node(parent)
	if tilt > 0.0:
		var prop := _worn(1056, 0.001)
		var lift := 0.09 * sin(tilt)
		prop.box(Vector3(0.105, lift, 0.032), Vector3(0.012, lift * 0.5, -0.031), Art.WOODEN, Vector3(0, 0.09, 0))
		prop.put(n, _skin("things"))
		n = node(n)
		n.transform = Transform3D(Basis.IDENTITY, Vector3(0, 0, 0.06)) * Transform3D(Basis(Vector3.RIGHT, tilt), Vector3.ZERO) * Transform3D(Basis.IDENTITY, Vector3(0, 0, -0.06))
	var w := _worn(1054, 0.0022)
	w.box(Vector3(0.14, 0.048, 0.12), Vector3(0, 0.024, 0), {"top": Art.TIN, "side": Rect2(0, 40, 128, 52)}, Vector3(0, 0.012, 0), 900.0, 0.985)
	w.wob = 0.0006
	var face := Vector2(0.124, 0.084)
	for s: float in [-1.0, 1.0]:  # its black frame, one corner broken off
		w.box(Vector3(face.x + 0.008, 0.009, 0.006), Vector3(-0.004 if s < 0.0 else 0.0, 0.0525, -0.012 + s * (face.y * 0.5)), Art.BAKELITE)
		w.box(Vector3(0.006, 0.009, face.y - 0.004 - (0.012 if s > 0.0 else 0.0)), Vector3(s * (face.x * 0.5), 0.0525, -0.012 + (0.006 if s > 0.0 else 0.0)), Art.BAKELITE)
	w.box(Vector3(face.x - 0.004, 0.0075, 0.007), Vector3(0, 0.0545, 0.0268), Art.BAKELITE)
	var hub := Vector3(0, 0.056, 0.018)
	w.rod(hub - Vector3(0, 0.003, 0), hub + Vector3(0, 0.0055, 0), 0.0058, Art.BRASS, 10, Art.BRASS)
	w.at = Transform3D(Basis(Vector3.UP, 0.6), Vector3(0.045, 0.048, 0.0445))
	w.lathe([[0.0085, 0.014], [0.0105, 0.012], [0.0112, 0.0]], 9, Art.BAKELITE, Art.BAKELITE)  # the knob, and a nail where the other one was
	w.box(Vector3(0.0016, 0.002, 0.008), Vector3(0, 0.0145, -0.004), Art.ENAMEL)
	w.at = Transform3D(Basis.IDENTITY, Vector3(-0.03, 0.048, 0.045))
	w.rod(Vector3.ZERO, Vector3(0.003, 0.012, 0.001), 0.002, Art.STEEL, 5, Art.STEEL)
	w.at = Transform3D.IDENTITY
	w.tube(Worn.bend([Vector3(-0.066, 0.02, 0.03), Vector3(-0.085, 0.006, 0.05), Vector3(-0.075, 0.0035, 0.085), Vector3(-0.03, 0.0035, 0.10)]), 0.0032, Art.CORD, 5)
	w.tube(Worn.bend([Vector3(0.05, 0.03, -0.06), Vector3(0.055, 0.01, -0.085), Vector3(0.09, 0.0035, -0.11), Vector3(0.10, 0.0035, -0.19)]), 0.0032, Art.CORD, 5)
	w.put(n, _skin("things"))
	# the paper with the scale: painted now, because the green depends on the bench level
	var paper := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = face
	paper.mesh = plane
	var m := (_skin("things") as StandardMaterial3D).duplicate() as StandardMaterial3D
	var baked := (load(Art.DIR + "dial.png") as Texture2D).get_image()
	var img := Art.scale(baked, zone)
	img.generate_mipmaps()
	m.albedo_texture = ImageTexture.create_from_image(img)
	paper.material_override = m
	paper.position = Vector3(0, 0.0535, -0.012)
	n.add_child(paper)
	var needle := node(n, hub + Vector3(0, 0.002, 0))
	var q := _worn(1055)
	q.box(Vector3(0.0046, 0.0014, 0.050), Vector3(0, 0, -0.021), {"all": Rect2(150, 10, 30, 30)})
	q.box(Vector3(0.0072, 0.0014, 0.017), Vector3(0, 0, -0.0505), {"all": Rect2(150, 10, 30, 30)})  # its end dipped in white, black round it
	q.box(Vector3(0.0042, 0.0010, 0.0142), Vector3(0, 0.0010, -0.0508), {"all": Art.ENAMEL})
	q.put(needle, _skin("things"))
	_card(n, "dial", Art.GLASS, face, Transform3D(Basis.IDENTITY, Vector3(0, 0.0605, -0.012)), Vector2(Art.SIZE["dial"]))
	return {"node": n if tilt <= 0.0 else n.get_parent(), "needle": needle}

static func screw(parent: Node3D) -> Node3D:
	var n := node(parent)
	var w := _worn(1056)
	w.lathe([[0.0075, 0.0085], [0.0095, 0.0062], [0.0098, 0.0]], 10, Art.SCREW_SIDE, Art.SCREW)
	w.put(n, _skin("board"))
	return n

static func hole(parent: Node3D, stripped: bool) -> Node3D:
	var n := node(parent)
	var w := _worn(1057)
	if stripped:  # the head is still in there, chewed round
		w.lathe([[0.0066, 0.0055], [0.0095, 0.004], [0.0098, 0.0]], 10, Art.SCREW_SIDE, Art.STRIPPED)
	else:
		w.lathe([[0.0092, 0.0012], [0.0094, 0.0]], 10, Art.SCREW_SIDE, Art.HOLE)
	w.put(n, _skin("board"))
	return n

# A chip of w x d metres with its legs; `dead` = burnt.
static func chip(parent: Node3D, w: float, d: float, dead := false) -> Node3D:
	var n := node(parent)
	var q := _worn(int(w * 9000.0 + d * 700.0), 0.0004)
	var face := Art.CHIP_DEAD if dead else (Art.CHIP_A if int(roundf(w * 1000.0)) % 20 == 0 else Art.CHIP_B)
	q.box(Vector3(w, 0.012, d), Vector3(0, 0.009, 0), {"top": face, "side": Art.CHIP_SIDE}, Vector3(0.05 if dead else 0.0, 0, 0.02 if dead else 0.0), 900.0, 0.97)
	for i in 6:
		for s: float in [-1.0, 1.0]:  # out of the side, then down to the board
			var x := -w * 0.5 + 0.009 + i * (w - 0.018) / 5.0
			q.box(Vector3(0.0055, 0.0018, 0.006), Vector3(x, 0.0078, s * (d * 0.5 + 0.002)), Art.LEG)
			q.box(Vector3(0.0048, 0.0085, 0.0018), Vector3(x, 0.004, s * (d * 0.5 + 0.005)), Art.LEG, Vector3(s * -0.12, 0, 0.08 * sin(i * 2.0)))
	q.put(n, _skin("board"))
	return n

static func pads(parent: Node3D, w: float, d: float) -> Node3D:
	var n := node(parent)
	var q := _worn(int(w * 9000.0), 0.0007)
	for i in 6:
		for s: float in [-1.0, 1.0]:
			q.lathe([[0.0012, 0.0024 + 0.0008 * (i % 2)], [0.0036, 0.0]], 6, Art.PAD, Art.HOLE)
			q.at = Transform3D(Basis.IDENTITY, Vector3(-w * 0.5 + 0.009 + i * (w - 0.018) / 5.0, 0.0, s * (d * 0.5 + 0.002)))
	q.at = Transform3D.IDENTITY
	q.put(n, _skin("board"))
	return n

# A loose part, by the tin it belongs in.
static func part(parent: Node3D, type: String) -> Node3D:
	var n := node(parent)
	var w := _worn(hash(type), 0.0004)
	match type:
		"gold":  # brass pins in a dark strip, one bent, one missing
			w.box(Vector3(0.032, 0.007, 0.008), Vector3(0, 0.004, 0), Art.BAKELITE)
			for i in 5:
				if i != 3:
					w.box(Vector3(0.0032, 0.0032, 0.026), Vector3(-0.0125 + i * 0.0062, 0.009, 0), Art.BRASS, Vector3(0.05, 0.22 if i == 4 else 0.0, 0))
		"palladium":  # cream ceramic capacitor on two legs
			w.lathe([[0.0085, 0.0095], [0.0112, 0.007], [0.0105, 0.002]], 12, Art.DISC, Art.DISC)
			for s: float in [-0.005, 0.005]:
				w.tube([Vector3(s, 0.005, 0.008), Vector3(s * 1.3, 0.003, 0.016), Vector3(s * 1.1 + 0.003, 0.0015, 0.025)], 0.0011, Art.STEEL, 4)
		"silver":  # relay contact: a sprung plate with two rivets
			w.box(Vector3(0.025, 0.0035, 0.019), Vector3(0, 0.0035, 0), {"top": Art.CONTACT, "side": Rect2(234, 324, 40, 8)}, Vector3(0.05, 0, 0.09))
			w.box(Vector3(0.009, 0.002, 0.009), Vector3(0.016, 0.0035, 0.002), Art.BRASS, Vector3(0, 0, -0.3))
			for s: float in [-0.006, 0.006]:
				w.at = Transform3D(Basis.IDENTITY, Vector3(s, 0.004, 0))
				w.lathe([[0.0022, 0.0042], [0.0042, 0.0026], [0.0044, 0.0]], 8, Art.CONTACT, Art.CONTACT)
		"aluminium":  # heatsink comb, one fin bent over
			w.box(Vector3(0.031, 0.005, 0.019), Vector3(0, 0.0025, 0), Art.SINK)
			for i in 5:
				w.box(Vector3(0.0022, 0.016, 0.018), Vector3(-0.013 + i * 0.0065 + (0.002 if i == 4 else 0.0), 0.012, 0), Art.SINK, Vector3(0, 0, -0.35 if i == 4 else 0.03 * sin(i * 3.0)))
		_:  # broken plastic with a stub of wire in it
			w.wob = 0.0025
			w.box(Vector3(0.022, 0.008, 0.016), Vector3(-0.002, 0.005, 0), Art.PLASTIC, Vector3(0.05, 0.5, 0.1), 900.0, 0.7)
			w.box(Vector3(0.012, 0.006, 0.02), Vector3(0.008, 0.007, 0.003), Art.PLASTIC, Vector3(0.2, -0.6, 0.15), 900.0, 0.8)
			w.tube([Vector3(-0.004, 0.006, 0.004), Vector3(-0.014, 0.009, 0.01), Vector3(-0.019, 0.002, 0.016)], 0.0013, Art.CORD, 4)
	w.put(n, _skin("things"))
	return n

# The sorting tins, one of each kind that was in the house, each filling w x d: a sprat tin with its lid peeled back, a tea tin's lid,
# the lid of a big jar, the sawn-off foot of an oil can, a stew tin cut low. Their names are on tape in front.
static func tin(parent: Node3D, w: float, d: float, kind := 0) -> Node3D:
	var n := node(parent)
	var q := _worn(1060 + kind)
	var x := w * 0.5 - 0.002
	var squash := Vector2(1.0, (d * 0.5 - 0.002) / x)
	var wall: Rect2 = Art.WALLS[kind]
	var floor_of: Rect2 = Art.FLOORS[kind]
	match kind:
		0:
			q.corners = 3.4
			q.lathe([[x - 0.006, 0.003], [x - 0.005, 0.016], [x - 0.002, 0.0185], [x, 0.017], [x - 0.001, 0.0]], 24, wall, floor_of, Rect2(), 0.0008, squash)
			var net := []
			for i in 6:  # the lid, curled up and back over the far edge
				var a := i * 0.36
				var row := []
				for k in 5:
					var u := k / 4.0 - 0.5
					row.append(Vector3(u * (0.086 - 0.02 * absf(u)) * (1.0 - 0.06 * i), 0.019 + sin(a) * 0.028, -d * 0.5 + 0.006 - i * 0.0085 + (1.0 - cos(a)) * 0.004 + 0.003 * sin(u * 6.0)))
				net.append(row)
			net.reverse()
			q.grid(net, Art.FISH_LID, Vector3.UP)
		1:
			q.corners = 9.0
			q.lathe([[x - 0.004, 0.003], [x - 0.003, 0.022], [x - 0.001, 0.0245], [x, 0.0225], [x - 0.002, 0.0]], 24, wall, floor_of, Rect2(), 0.0014, squash)
		2:
			q.lathe([[x - 0.007, 0.003], [x - 0.006, 0.013], [x - 0.003, 0.0155], [x, 0.0135], [x - 0.002, 0.0]], 20, wall, floor_of, Rect2(), 0.001, squash)
		3:
			q.corners = 9.0
			q.lathe([[x - 0.004, 0.003], [x - 0.0035, 0.020], [x - 0.0025, 0.0225], [x - 0.001, 0.0205], [x, 0.0]], 24, wall, floor_of, Rect2(), 0.003, squash)
			for t: Array in [[-0.03, 1.0, 0.35], [0.034, -1.0, -0.5]]:  # two tongues of tin the snips left
				q.box(Vector3(0.018, 0.012, 0.0012), Vector3(t[0], 0.025, t[1] * (d * 0.5 - 0.003)), Rect2(4, 110, 60, 11), Vector3(t[2], 0, 0.1), 900.0, 0.5)
		_:
			q.lathe([[x - 0.005, 0.003], [x - 0.0045, 0.025], [x - 0.0025, 0.0275], [x, 0.0255], [x - 0.001, 0.0]], 20, wall, floor_of, Rect2(), 0.0018, squash)
	q.put(n, _skin("tins"))
	# the tape with its name, stuck half on the tin and half on the wood, facing you
	var lean := Basis.from_euler(Vector3(0.42, [0.03, -0.05, 0.06, -0.02, 0.045][kind], 0.0))
	_card(n, "tins", Art.TAPES[kind], Vector2(0.104, 0.0377), Transform3D(lean, Vector3([0.002, -0.003, 0.0, 0.003, -0.002][kind], 0.0105, d * 0.5 + 0.0175)), Vector2(512, 512))
	return n

# What lies under the board: the opened casing of the thing, w x d, with its own tell-tale lump beyond the far edge.
static func chassis(parent: Node3D, item: String, w: float, d: float) -> Node3D:
	var n := node(parent)
	var shell := Art.STEEL
	if item == "old_tv" or item == "old_radio":
		shell = Art.VENEER
	elif item == "old_fridge":
		shell = Art.ENAMEL
	elif item == "military_board":
		shell = Art.ARMY
	var q := _worn(hash(item), 0.0015)
	q.box(Vector3(w + 0.05, 0.008, d + 0.05), Vector3(0, 0.004, 0), shell, Vector3.ZERO, 260.0)
	for s: float in [-1.0, 1.0]:  # the sides, sprung a little apart
		q.box(Vector3(0.008, 0.028, d + 0.05), Vector3(s * (w * 0.5 + 0.0215), 0.018, 0), shell, Vector3(0, 0.006 * s, -0.05 * s), 260.0)
	q.box(Vector3(w * 0.55, 0.02, 0.007), Vector3(w * 0.2, 0.014, d * 0.5 + 0.02), shell, Vector3(0.1, 0.01, 0), 300.0)  # what is left of the front lip
	q.put(n, _skin("things"))
	var lump := node(n, Vector3(-0.08, 0.008, -d * 0.5 - 0.045))
	_tell(lump, item)
	var b := _worn(1070)
	b.box(Vector3(w, 0.008, d), Vector3(0, 0.012, 0), {"top": Art.FACE, "side": Art.EDGE})
	_components(b, Vector3(-w * 0.5, 0.016, -d * 0.5))
	b.put(n, _skin("board"))
	return n

# The small stuff between the chips, in the gaps no chip or screw can use (millimetres on the board): cans that lean, resistors
# with their legs bent, a scorched power block, a coil, dipped capacitors. Nothing here can be clicked.
static func _components(b: Worn, corner: Vector3) -> void:
	for c: Array in [[176, 134, 11, 30, 0, 0.05], [48, 136, 9, 24, 1, -0.07], [398, 150, 10.5, 26, 0, 0.09], [178, 30, 7, 17, 1, 0.04], [40, 214, 8, 19, 1, 0.12], [282, 24, 6, 14, 0, 0.02]]:
		b.at = Transform3D(Basis.from_euler(Vector3(c[5], c[0], c[5] * 0.6)), corner + Vector3(c[0], 0, c[1]) * 0.001)
		var r: float = c[2] * 0.001
		b.lathe([[r * 0.86, c[3] * 0.001], [r, c[3] * 0.001 - 0.0016], [r, 0.0]], 10, Art.CAN if c[4] == 0 else Art.CAN_B, Art.CAN_TOP, Rect2(), 0.0003)
	for c: Array in [[88, 136, 0.1, 0], [122, 144, -0.05, 1], [232, 132, 0.02, 2], [234, 150, 0.06, 0], [368, 128, 1.5, 1], [180, 206, 1.62, 2], [180, 78, 1.5, 0], [278, 196, 1.48, 1], [152, 258, 0.04, 2], [330, 30, 0.0, 0], [92, 26, 0.12, 1], [128, 22, -0.06, 2]]:
		b.at = Transform3D(Basis(Vector3.UP, c[2]), corner + Vector3(c[0], 4.2, c[1]) * 0.001)
		b.rod(Vector3(-0.0095, 0, 0), Vector3(0.0095, 0, 0), 0.0034, Art.RESISTOR[c[3]], 7, Art.CERAMIC_TOP)
		b.tube([Vector3(-0.0155, -0.004, 0), Vector3(-0.0145, 0, 0), Vector3(-0.009, 0, 0)], 0.0008, Art.LEG, 4)
		b.tube([Vector3(0.0155, -0.004, 0.001), Vector3(0.0145, 0, 0), Vector3(0.009, 0, 0)], 0.0008, Art.LEG, 4)
	b.wob = 0.0008
	b.at = Transform3D(Basis(Vector3.UP, 0.04), corner + Vector3(328, 0, 144) * 0.001)
	b.box(Vector3(0.046, 0.011, 0.012), Vector3(0, 0.0065, 0), {"top": Art.BLOCK, "side": Art.BLOCK})
	b.at = Transform3D(Basis(Vector3.UP, 0.3), corner + Vector3(72, 0, 148) * 0.001)
	b.lathe([[0.009, 0.004], [0.0095, 0.0]], 10, Art.CHIP_SIDE, Art.CHIP_SIDE)
	b.lathe([[0.0075, 0.015], [0.0075, 0.004]], 10, Art.COIL, Art.HOLE)
	for c: Array in [[142, 152, 0.3], [208, 160, 1.3], [270, 150, 0.2], [60, 30, 0.1], [282, 112, 1.6], [128, 250, -0.2]]:
		b.at = Transform3D(Basis.from_euler(Vector3(0.15, c[2], 0.0)), corner + Vector3(c[0], 0, c[1]) * 0.001)
		b.box(Vector3(0.0125, 0.0105, 0.0042), Vector3(0, 0.0082, 0), {"front": Art.FILM, "back": Art.FILM, "all": Art.FILM}, Vector3.ZERO, 900.0, 0.85)
		b.box(Vector3(0.008, 0.004, 0.0008), Vector3(0, 0.0015, 0), Art.LEG)
	b.at = Transform3D.IDENTITY
	b.wob = 0.0

static func _tell(n: Node3D, item: String) -> void:
	var w := _worn(hash(item + "tell"), 0.0008)
	match item:
		"old_tv":  # the neck and bell of the picture tube, its yoke of wire
			w.at = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), Vector3(0, 0.045, 0.02))
			w.lathe([[0.056, 0.0], [0.05, -0.012], [0.024, -0.055]], 14, Art.TUBE, Art.TUBE)
			w.at = Transform3D(Basis(Vector3.BACK, -PI * 0.5), Vector3(0.05, 0.028, 0))
			w.lathe([[0.012, 0.09], [0.016, 0.082], [0.017, 0.0]], 10, Art.TUBE, Art.CONE)
			w.lathe([[0.024, 0.05], [0.028, 0.045], [0.029, 0.016], [0.024, 0.01]], 10, Art.WINDING, Art.WINDING)
		"old_radio":  # a paper speaker in its basket and two knobs
			w.lathe([[0.041, 0.034], [0.044, 0.03], [0.040, 0.026], [0.026, 0.0]], 16, Art.STEEL, Rect2(), Rect2(), 0.001)
			w.lathe([[0.013, 0.018], [0.0395, 0.033]], 16, Art.CONE)
			w.lathe([[0.006, 0.022], [0.013, 0.018]], 10, Art.PLASTIC, Art.CONE)
			for i in 2:
				w.at = Transform3D(Basis.from_euler(Vector3(0.0, i, 0.12 * i)), Vector3(0.1 + i * 0.045, 0, 0.004 * i))
				w.lathe([[0.012, 0.019], [0.0145, 0.017], [0.016, 0.0]], 10, Art.BAKELITE, Art.BAKELITE)
		"military_board":  # screened cans, one with its lid pushed in
			for i in 4:
				w.at = Transform3D(Basis.from_euler(Vector3(0, i, 0.04 * sin(i * 2.0))), Vector3(i * 0.052, 0, 0))
				w.lathe([[0.016, 0.043 - 0.005 * (i % 2)], [0.02, 0.041], [0.0205, 0.0]], 10, Art.ARMY if i == 1 else Art.STEEL, Art.LID, Rect2(), 0.0012 if i == 2 else 0.0004)
		"old_fridge":  # the black compressor dome with its pipes
			w.lathe([[0.012, 0.074], [0.034, 0.066], [0.049, 0.045], [0.051, 0.036], [0.056, 0.034], [0.056, 0.029], [0.051, 0.028], [0.048, 0.0]], 16, Art.BAKELITE, Art.DOME, Rect2(), 0.001)
			w.tube(Worn.bend([Vector3(0.04, 0.05, 0.01), Vector3(0.075, 0.06, 0.012), Vector3(0.10, 0.03, 0.0), Vector3(0.15, 0.012, 0.012), Vector3(0.18, 0.012, 0.0)]), 0.004, Art.BIT, 5)
			w.tube(Worn.bend([Vector3(0.045, 0.02, -0.01), Vector3(0.08, 0.02, -0.02), Vector3(0.12, 0.045, -0.012)]), 0.0032, Art.BIT, 5)
		"relay_silver":  # two coils on an iron yoke
			w.box(Vector3(0.10, 0.006, 0.04), Vector3(0.03, 0.003, 0), Art.STEEL)
			for i in 2:
				w.at = Transform3D(Basis.IDENTITY, Vector3(i * 0.06, 0.006, 0))
				w.lathe([[0.022, 0.042], [0.0225, 0.0]], 12, Art.WINDING)
				w.lathe([[0.024, 0.046], [0.0255, 0.045], [0.0255, 0.040], [0.022, 0.039]], 12, Art.BAKELITE, Art.LID)
			w.at = Transform3D.IDENTITY
			w.box(Vector3(0.095, 0.003, 0.018), Vector3(0.03, 0.055, 0.004), Art.BRASS, Vector3(0, 0, 0.05))
		_:
			for i in 3:
				w.at = Transform3D(Basis.from_euler(Vector3(0.05 * i, i, 0)), Vector3(i * 0.036, 0, 0))
				w.lathe([[0.012, 0.035 - i * 0.005], [0.014, 0.033 - i * 0.005], [0.0142, 0.0]], 10, Art.TUBE, Art.LID, Rect2(), 0.0004)
	w.put(n, _skin("things"))

# The whole thing as it lies on the bench waiting to be picked.
static func offered(parent: Node3D, item: String) -> Node3D:
	var n := node(parent)
	var w := _worn(hash(item + "whole"), 0.0014)
	match item:
		"old_tv":
			w.box(Vector3(0.13, 0.09, 0.08), Vector3(0, 0.048, 0), {"front": Art.TV, "all": Art.VENEER}, Vector3(0, 0.05, 0.01), 1000.0, 0.97)
			w.box(Vector3(0.09, 0.06, 0.03), Vector3(-0.004, 0.045, -0.052), Art.BAKELITE, Vector3.ZERO, 900.0, 0.9)
			for i in 2:
				w.rod(Vector3(0.0465, 0.066 - i * 0.022, 0.038), Vector3(0.0465, 0.066 - i * 0.022, 0.046 + 0.002 * i), 0.0065, Art.BAKELITE, 8, Art.LID)
			for x: float in [-0.05, 0.05]:
				w.box(Vector3(0.012, 0.006, 0.06), Vector3(x, 0.002, 0), Art.BAKELITE)
			w.put(n, _skin("things"))
		"old_radio":
			w.box(Vector3(0.14, 0.066, 0.055), Vector3(0, 0.034, 0), {"front": Art.RADIO, "all": Art.VENEER}, Vector3(0, -0.04, 0.012), 1000.0, 0.975)
			for i in 2:
				w.rod(Vector3(0.027 + i * 0.028, 0.018, 0.027), Vector3(0.027 + i * 0.028, 0.018, 0.037 - 0.004 * i), 0.0075, Art.BAKELITE, 9, Art.LID)
			w.tube(Worn.bend([Vector3(0.05, 0.02, -0.027), Vector3(0.075, 0.004, -0.045), Vector3(0.095, 0.003, -0.01), Vector3(0.085, 0.003, 0.03)]), 0.0024, Art.CORD, 4)
			w.put(n, _skin("things"))
		"circuit_board", "military_board":
			var war := item == "military_board"
			w.wob = 0.0008
			w.box(Vector3(0.125, 0.006, 0.085), Vector3(0, 0.004, 0), {"top": Rect2(44, 30, 230, 156), "side": Art.EDGE}, Vector3(0.01, 0.05, 0))
			for i in 4:
				w.box(Vector3(0.028, 0.007, 0.018), Vector3(-0.038 + i % 2 * 0.045, 0.0105, -0.02 + i / 2 * 0.04), {"top": Art.CHIP_A if i % 2 else Art.CHIP_B, "side": Art.CHIP_SIDE}, Vector3(0, 0.05, 0))
				for k in 5:
					for s: float in [-1.0, 1.0]:
						w.box(Vector3(0.0024, 0.006, 0.002), Vector3(-0.049 + i % 2 * 0.045 + k * 0.0055, 0.0085, -0.02 + i / 2 * 0.04 + s * 0.0105), Art.LEG)
			for c: Vector2 in [Vector2(0.03, -0.028), Vector2(0.043, -0.014), Vector2(-0.056, 0.0)]:
				w.at = Transform3D(Basis.from_euler(Vector3(0.1, 0, 0.06)), Vector3(c.x, 0.006, c.y))
				w.lathe([[0.0045, 0.017], [0.0052, 0.016], [0.0052, 0.0]], 8, Art.CAN, Art.CAN_TOP)
			w.at = Transform3D.IDENTITY
			w.put(n, _skin("board"))
			var t := _worn(1072, 0.0005)
			if war:  # screened cans and a frame painted army green
				for i in 3:
					t.at = Transform3D(Basis.IDENTITY, Vector3(0.047, 0.006, -0.025 + i * 0.026))
					t.lathe([[0.010, 0.024], [0.0118, 0.0225], [0.012, 0.0]], 9, Art.ARMY if i else Art.STEEL, Art.LID)
				t.at = Transform3D.IDENTITY
				for s: float in [-1.0, 1.0]:
					t.box(Vector3(0.128, 0.011, 0.004), Vector3(0, 0.006, s * 0.044), Art.ARMY, Vector3(0, 0.05, 0))
			else:
				t.box(Vector3(0.07, 0.002, 0.009), Vector3(0, 0.008, 0.0375), Art.BRASS, Vector3(0, 0.05, 0))
			t.put(n, _skin("things"))
		_:
			var lump := node(n, Vector3(-0.03, 0, 0))
			_tell(lump, item)
	return n

# A puff of solder smoke, a flat ragged picture.
static func puff(parent: Node3D) -> MeshInstance3D:
	return _card(parent, "things", Art.SMOKE, Vector2(0.026, 0.026), Transform3D.IDENTITY, Vector2(512, 512))

# The tool in your hand, its working tip at the origin, the handle along +y.
static func tool_of(parent: Node3D, kind: String) -> Node3D:
	var n := node(parent)
	var w := _worn(hash(kind))
	if kind == "driver":
		w.box(Vector3(0.007, 0.008, 0.0014), Vector3(0, 0.004, 0), Art.STEEL, Vector3.ZERO, 900.0, 0.6)
		w.lathe([[0.0028, 0.072], [0.0028, 0.007]], 6, Art.BARREL)
		_grip(w, [[0.0065, 0.068], [0.0105, 0.075], [0.0092, 0.08], [0.0118, 0.09], [0.0115, 0.140], [0.007, 0.146]], Art.DRIVER)
	elif kind == "iron":  # the old one: a copper bit filed crooked, a barrel blue from heat, a charred wooden grip, a cloth cord
		_grip(w, [[0.0008, 0.0], [0.0036, 0.007], [0.004, 0.022]], Art.BIT)
		_grip(w, [[0.0062, 0.02], [0.0066, 0.024], [0.0066, 0.078], [0.009, 0.08], [0.009, 0.083]], Art.BARREL)
		_grip(w, [[0.0085, 0.083], [0.0125, 0.092], [0.0108, 0.12], [0.0124, 0.148], [0.0095, 0.157]], Art.WOODEN)
		w.tube(Worn.bend([Vector3(0, 0.155, 0), Vector3(0.002, 0.20, 0), Vector3(0.018, 0.25, 0.02), Vector3(0.05, 0.27, 0.07)]), 0.0036, Art.CORD, 5)
	else:  # level 2: thinner, a black grip with a guard, the bit still copper
		_grip(w, [[0.0006, 0.0], [0.0026, 0.008], [0.0028, 0.024]], Art.BIT)
		_grip(w, [[0.0048, 0.022], [0.005, 0.026], [0.005, 0.07]], Art.STEEL)
		_grip(w, [[0.011, 0.07], [0.0125, 0.073], [0.0078, 0.077], [0.0085, 0.11], [0.0098, 0.14], [0.0065, 0.15]], Art.BAKELITE)
		w.tube(Worn.bend([Vector3(0, 0.148, 0), Vector3(0.002, 0.19, 0), Vector3(0.018, 0.23, 0.02), Vector3(0.05, 0.24, 0.07)]), 0.0032, Art.CORD, 5)
	w.put(n, _skin("things"))
	return n

# A turned handle whose picture runs along it (x), from the tip to the butt.
static func _grip(w: Worn, rows: Array, r: Rect2) -> void:
	var long: float = float(rows[-1][1]) - float(rows[0][1])
	for i in rows.size() - 1:
		var a: Array = rows[i]
		var b: Array = rows[i + 1]
		var x0 := r.position.x + r.size.x * (float(a[1]) - float(rows[0][1])) / long
		var x1 := maxf(x0 + 1.5, r.position.x + r.size.x * (float(b[1]) - float(rows[0][1])) / long)
		for s in 9:
			var a0 := TAU * s / 9.0
			var a1 := TAU * (s + 1) / 9.0
			var y0 := r.position.y + 0.5 + (r.size.y - 1.0) * s / 9.0
			var y1 := r.position.y + 0.5 + (r.size.y - 1.0) * (s + 1) / 9.0
			var n0 := Vector3(cos(a0), 0, sin(a0))
			var n1 := Vector3(cos(a1), 0, sin(a1))
			var up := (float(a[0]) - float(b[0])) / maxf(0.0005, float(b[1]) - float(a[1]))
			var p := [n0 * float(a[0]) + Vector3.UP * float(a[1]), n0 * float(b[0]) + Vector3.UP * float(b[1]), n1 * float(b[0]) + Vector3.UP * float(b[1]), n1 * float(a[0]) + Vector3.UP * float(a[1])]
			var n := [n0 + Vector3.UP * up, n0 + Vector3.UP * up, n1 + Vector3.UP * up, n1 + Vector3.UP * up]
			var uv := [Vector2(x0, y0), Vector2(x1, y0), Vector2(x1, y1), Vector2(x0, y1)]
			var out: Vector3 = n[0] + n[2]
			w.tri([p[0], p[1], p[2]], [uv[0], uv[1], uv[2]], [n[0], n[1], n[2]], out)
			w.tri([p[0], p[2], p[3]], [uv[0], uv[2], uv[3]], [n[0], n[2], n[3]], out)
	var last: Array = rows[-1]
	for s in 9:  # the butt
		var q := func(k: int) -> Vector3: return Vector3(cos(TAU * k / 9.0) * float(last[0]), last[1], sin(TAU * k / 9.0) * float(last[0]))
		var e := r.position + Vector2(r.size.x - 6.0, 6.0)
		w.tri([Vector3(0, last[1], 0), q.call(s), q.call(s + 1)], [e, e + Vector2(3, 0), e + Vector2(0, 3)], [Vector3.UP, Vector3.UP, Vector3.UP], Vector3.UP)

# The whole table, for a place that has no bench in its look: long side along z, you stand at -x.
static func bench_prop() -> Node3D:
	var n := Node3D.new()
	n.name = "BenchProp"
	var top := MeshInstance3D.new()
	var plane := PlaneMesh.new()
	plane.size = Vector2(1.3, 0.62)
	top.mesh = plane
	top.material_override = _skin("top")
	top.position.y = 0.841
	top.rotation.y = -PI * 0.5
	n.add_child(top)
	var w := _worn(1080, 0.003)
	w.box(Vector3(0.62, 0.045, 1.3), Vector3(0, 0.817, 0), {"side": Art.VENEER, "bottom": Art.VENEER})
	for x: float in [-0.26, 0.26]:
		for z: float in [-0.6, 0.6]:
			w.box(Vector3(0.06, 0.8, 0.06), Vector3(x, 0.397, z), Art.VENEER, Vector3(0, 0, 0.01 * signf(z)), 160.0, 0.95)
	for i in 3:
		w.at = Transform3D(Basis(Vector3.UP, i * 2.0), Vector3(0.2, 0.84, -0.45 + i * 0.12))
		w.lathe([[0.045, 0.012], [0.047, 0.05], [0.05, 0.05], [0.049, 0.0]], 12, Art.STEEL if i != 1 else Art.TIN, Art.WINDING, Rect2(), 0.002)
	w.at = Transform3D.IDENTITY
	w.put(n, _skin("things"))
	var b := _worn(1081)
	b.at = Transform3D(Basis(Vector3.UP, -PI * 0.5 + 0.06), Vector3(-0.06, 0.841, -0.1))
	b.box(Vector3(0.28, 0.008, 0.185), Vector3(0, 0.006, 0), {"top": Art.FACE, "side": Art.EDGE})
	b.put(n, _skin("board"))
	var s := station(n, [0.58, 0.8])
	(s["node"] as Node3D).position = Vector3(0.1, 0.841, 0.35)
	(s["node"] as Node3D).rotation.y = -PI * 0.5
	var iron := tool_of(n, "iron")
	iron.position = Vector3(-0.1, 0.852, 0.2)
	iron.rotation.x = PI * 0.5
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var bx := BoxShape3D.new()
	bx.size = Vector3(0.62, 0.84, 1.3)
	shape.shape = bx
	shape.position.y = 0.42
	body.add_child(shape)
	n.add_child(body)
	return n
