# The anvil, torch, hammer and the scrap itself, built from boxes and drums (#1033). Geometry only, so an art pass can replace
# this file. Units are metres; a thing stands on y = 0 at its own origin, except the anvil (its face is at y 0).
extends RefCounted

const M := preload("res://scripts/dismantle_model.gd")  # the grimy two-colour materials and box/drum helpers

static func _steel() -> Material:
	return M.mat(Palette.STEEL_DARK, Palette.RUST, 0.45, 0.6)

static func _rust(k := 0) -> Material:
	return M.mat(Palette.RUST if k == 0 else Palette.RUST_BRIGHT, Palette.SOOT, 0.55, 0.3)

static func _alu() -> Material:
	return M.mat(Palette.ALUMINIUM, Palette.CONCRETE_DARK, 0.6, 0.5)

static func _lead() -> Material:
	return M.mat(Palette.LEAD_GREY, Palette.SOOT, 0.55, 0.3)

# The anvil on its stump, face at y 0 (the floor is 0.55 below).
static func anvil(parent: Node3D) -> Node3D:
	var n := M.node(parent)
	M.drum(n, 0.2, 0.36, Vector3(0, -0.37, 0), M.mat(Palette.WOOD, Palette.WOOD_DARK, 0.8), 0.18, 12)
	M.drum(n, 0.182, 0.008, Vector3(0, -0.188, 0), M.mat(Palette.WOOD_DARK, Palette.SOOT, 0.7), -1.0, 12)
	M.box(n, Vector3(0.3, 0.04, 0.19), Vector3(0, -0.165, 0), _steel())  # foot
	M.box(n, Vector3(0.16, 0.08, 0.1), Vector3(0, -0.105, 0), _steel())  # waist
	M.box(n, Vector3(0.44, 0.065, 0.15), Vector3(-0.03, -0.0325, 0), _steel())  # face
	var horn := M.drum(n, 0.045, 0.17, Vector3(0.275, -0.035, 0), _steel(), 0.004, 8)
	horn.rotation.z = -PI * 0.5
	return n

# Two chained gas bottles (oxygen dull green, acetylene brick red), for the picture behind the anvil.
static func bottles(parent: Node3D) -> Node3D:
	var n := M.node(parent)
	for i in 2:
		var m := M.mat(Palette.GAS_BOTTLE_GREEN if i == 0 else Palette.BRICK, Palette.RUST, 0.55, 0.3)
		var x := i * 0.19
		M.drum(n, 0.08, 0.75, Vector3(x, 0.375, 0), m)
		M.drum(n, 0.08, 0.06, Vector3(x, 0.78, 0), m, 0.025)
		M.drum(n, 0.018, 0.07, Vector3(x, 0.84, 0), _steel())
	M.box(n, Vector3(0.36, 0.016, 0.02), Vector3(0.095, 0.5, 0.078), _steel())
	return n

# Hand torch: the nozzle is at the origin, the body leans along +y.
static func torch(parent: Node3D) -> Node3D:
	var n := M.node(parent)
	M.drum(n, 0.004, 0.05, Vector3(0, 0.025, 0), M.mat(Palette.COPPER_DARK, Palette.SOOT, 0.55, 0.5))
	M.drum(n, 0.008, 0.13, Vector3(0, 0.115, 0), M.mat(Palette.BRASS_DARK, Palette.SOOT, 0.55, 0.5))
	M.drum(n, 0.017, 0.11, Vector3(0, 0.235, 0), M.mat(Palette.BRICK, Palette.FELT_BLACK, 0.6))
	M.drum(n, 0.008, 0.18, Vector3(0, 0.38, 0), M.mat(Palette.FELT_BLACK, Palette.SOOT, 0.6))  # hose
	return n

# Hammer: the striking face is at the origin, the handle runs along +x towards the hand.
static func hammer(parent: Node3D) -> Node3D:
	var n := M.node(parent)
	M.box(n, Vector3(0.05, 0.1, 0.05), Vector3(0, 0.05, 0), _steel())
	var h := M.drum(n, 0.015, 0.28, Vector3(0.16, 0.055, 0), M.mat(Palette.WOOD, Palette.SOOT, 0.55))
	h.rotation.z = -PI * 0.5
	return n

# The torch flame: two unshaded cones, the pale core inside the orange one. Points down -y from the origin.
static func flame(parent: Node3D) -> Node3D:
	var n := M.node(parent)
	for part: Array in [[0.016, 0.085, Palette.FIRE, 0.75], [0.007, 0.05, Palette.TORCH_BULB, 1.0]]:
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.albedo_color = Color(part[2] as Color, part[3] as float)
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		M.drum(n, 0.002, part[1], Vector3(0, -float(part[1]) * 0.5, 0), m, part[0], 6)
	return n

static func spark(parent: Node3D) -> MeshInstance3D:
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = Palette.TORCH_BULB
	return M.box(parent, Vector3.ONE * 0.007, Vector3.ZERO, m)

# One piece of scrap by item id, about 0.3 m long, lying on y = 0. "" = a sack holding some of everything.
static func scrap(parent: Node3D, item: String) -> Node3D:
	var n := M.node(parent)
	match item:
		"scrap_rod":
			for i in 3:
				var pipe := M.drum(n, 0.017, 0.34 - i * 0.03, Vector3(0, 0.017 + (0.028 if i == 2 else 0.0), -0.022 + i * 0.022 if i < 2 else 0.0), _rust(i % 2))
				pipe.rotation = Vector3(0, i * 0.12 - 0.1, PI * 0.5)
			M.drum(n, 0.022, 0.03, Vector3(0.16, 0.017, -0.02), _steel()).rotation.z = PI * 0.5  # pipe joint
		"scrap_radiator":
			for i in 5:  # cast-iron sections standing side by side
				var x := -0.12 + i * 0.06
				M.box(n, Vector3(0.036, 0.15, 0.06), Vector3(x, 0.095, 0), _rust(i % 2))
				M.box(n, Vector3(0.012, 0.11, 0.065), Vector3(x, 0.095, 0), M.mat(Palette.FELT_BLACK, Palette.RUST, 0.7))
			for y: float in [0.035, 0.155]:
				M.drum(n, 0.018, 0.3, Vector3(0, y, 0), _rust()).rotation.z = PI * 0.5
		"scrap_rim":
			M.drum(n, 0.13, 0.07, Vector3(0, 0.035, 0), _rust(), -1.0, 14)
			M.drum(n, 0.095, 0.072, Vector3(0, 0.037, 0), M.mat(Palette.FELT_BLACK, Palette.RUST, 0.6), -1.0, 14)
			M.drum(n, 0.045, 0.08, Vector3(0, 0.04, 0), _rust(1))
			for i in 5:
				var a := TAU * i / 5.0
				M.drum(n, 0.008, 0.084, Vector3(cos(a) * 0.028, 0.042, sin(a) * 0.028), _steel())
		"scrap_beam":
			M.box(n, Vector3(0.34, 0.018, 0.09), Vector3(0, 0.009, 0), _rust())
			M.box(n, Vector3(0.34, 0.07, 0.022), Vector3(0, 0.053, 0), _rust(1))
			M.box(n, Vector3(0.34, 0.032, 0.05), Vector3(0, 0.102, 0), _steel())
		"milk_can":
			M.drum(n, 0.075, 0.17, Vector3(0, 0.085, 0), _alu(), -1.0, 12)
			M.drum(n, 0.075, 0.05, Vector3(0, 0.195, 0), _alu(), 0.042, 12)
			M.drum(n, 0.042, 0.04, Vector3(0, 0.24, 0), _alu(), -1.0, 12)
			M.drum(n, 0.05, 0.015, Vector3(0, 0.267, 0), M.mat(Palette.ALUMINIUM_LIGHT, Palette.CONCRETE_DARK, 0.6, 0.5), -1.0, 12)
			for x: float in [-0.078, 0.078]:
				M.box(n, Vector3(0.012, 0.05, 0.03), Vector3(x, 0.18, 0), _steel())
		"battery_plates":
			for i in 5:  # grids in a lopsided stack, with their lugs
				var at := Vector3(sin(i * 2.1) * 0.012, 0.008 + i * 0.014, cos(i * 1.7) * 0.01)
				M.box(n, Vector3(0.17, 0.011, 0.13), at, _lead()).rotation.y = sin(i * 3.3) * 0.14
				M.box(n, Vector3(0.03, 0.009, 0.03), at + Vector3(-0.05 + i * 0.022, 0, -0.078), _lead())
		"":
			M.drum(n, 0.12, 0.13, Vector3(0, 0.065, 0), M.mat(Palette.WOOD, Palette.MUD, 0.7), 0.085, 9)
			for i in 4:
				var stick := M.drum(n, 0.012, 0.24, Vector3(-0.05 + i * 0.033, 0.15, sin(i * 2.0) * 0.03), _rust(i % 2))
				stick.rotation = Vector3(sin(i * 1.3) * 0.4, 0, (i - 1.5) * 0.28)
		_:  # a scrap item added later: a lump of plate offcuts
			for i in 4:
				M.box(n, Vector3(0.18, 0.02, 0.1), Vector3(0, 0.012 + i * 0.022, 0), _rust(i % 2)).rotation.y = i * 0.7
	return n

# The whole station for a place that has no anvil in its look: front is -x, where you stand; with its own collider.
static func anvil_prop() -> Node3D:
	var n := Node3D.new()
	n.name = "AnvilProp"
	var a := anvil(n)
	a.position.y = 0.55
	a.rotation.y = PI * 0.5
	var b := bottles(n)
	b.position = Vector3(0.2, 0, 0.42)
	b.rotation.y = PI * 0.5
	var tool := torch(n)
	tool.position = Vector3(-0.12, 0.38, 0.14)
	tool.rotation.x = PI * 0.5
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = Vector3(0.55, 0.83, 1.0)
	shape.shape = s
	shape.position = Vector3(0, 0.415, 0.1)
	body.add_child(shape)
	n.add_child(body)
	return n
