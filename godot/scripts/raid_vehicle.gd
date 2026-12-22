# The vehicle that stands at the raid exit (port of src/raid/car.js and createBike() in src/raid/vehicleModels.js).
# Boxes and tubes, flat palette colours. Models point along +X with the wheels on y = 0, like in JS.
# build("car") = the faded red Łada, build("bike") = the old bicycle,
# build("van") = the UAZ van (#687, so far only in the garage yard). size("car") = the box collider's size.
extends RefCounted

const PaletteScript := preload("res://scripts/palette.gd")

# Collider boxes (width along X, height, depth along Z), centred at half height.
const CAR_BOX := Vector3(4.2, 1.5, 1.7)
const BIKE_BOX := Vector3(1.9, 1.0, 0.5)
const VAN_BOX := Vector3(4.36, 2.1, 1.94)

static func size(kind: String) -> Vector3:
	return BIKE_BOX if kind == "bike" else VAN_BOX if kind == "van" else CAR_BOX

static func build(kind: String) -> Node3D:
	return _bike() if kind == "bike" else _van() if kind == "van" else _car()

static func _mat(colour: Color, rough := 0.8) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = colour
	m.roughness = rough
	return m

static func _box(parent: Node3D, mat: Material, sz: Vector3, pos: Vector3) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var mesh := BoxMesh.new()
	mesh.size = sz
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = pos
	parent.add_child(mi)
	return mi

# A cylinder lying across the car/bike (axis along Z), a wheel or a hub.
static func _wheel(parent: Node3D, mat: Material, radius: float, width: float, pos: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = radius
	mesh.bottom_radius = radius
	mesh.height = width
	mesh.radial_segments = 16
	mi.mesh = mesh
	mi.material_override = mat
	mi.rotation.x = PI / 2.0
	mi.position = pos
	parent.add_child(mi)

static func _car() -> Node3D:
	var car := Node3D.new()
	car.name = "Lada"
	var paint := _mat(PaletteScript.BRICK, 0.55)       # faded red (JS 0x8a3b2e; nearest palette colour)
	var glass := _mat(PaletteScript.NIGHT_SKY, 0.2)
	var rubber := _mat(PaletteScript.FOG_DEPOT, 0.9)
	var chrome := _mat(PaletteScript.CONCRETE, 0.4)
	var rust := _mat(PaletteScript.RUST, 0.9)
	var lamp := _mat(PaletteScript.TEXT_PAPER)
	var tail := _mat(PaletteScript.WARNING_RED)
	_box(car, paint, Vector3(4.1, 0.62, 1.66), Vector3(0, 0.62, 0))           # body
	_box(car, paint, Vector3(2.1, 0.58, 1.5), Vector3(-0.15, 1.22, 0))        # cabin
	_box(car, glass, Vector3(1.7, 0.42, 1.52), Vector3(-0.15, 1.24, 0))       # side windows
	_box(car, glass, Vector3(2.12, 0.42, 1.3), Vector3(-0.15, 1.24, 0))       # front and back windows
	_box(car, chrome, Vector3(0.12, 0.16, 1.7), Vector3(2.08, 0.42, 0))       # bumpers
	_box(car, chrome, Vector3(0.12, 0.16, 1.7), Vector3(-2.08, 0.42, 0))
	for z in [-0.6, 0.6]:
		_box(car, lamp, Vector3(0.05, 0.16, 0.34), Vector3(2.06, 0.7, z))
		_box(car, tail, Vector3(0.05, 0.14, 0.3), Vector3(-2.06, 0.72, z))
	_box(car, rust, Vector3(0.5, 0.18, 0.02), Vector3(0.2, 0.5, 0.835))      # rust patch on the door
	for x in [-1.3, 1.3]:
		for z in [-0.78, 0.78]:
			_wheel(car, rubber, 0.31, 0.22, Vector3(x, 0.31, z))
			_wheel(car, chrome, 0.14, 0.24, Vector3(x, 0.31, z))
	return car

# The "loaf": one tall body with the cab over the engine, real proportions (4.36 x 1.94 x 2.1 m, wheelbase 2.3 m).
static func _van() -> Node3D:
	var van := Node3D.new()
	van.name = "Van"
	var paint := _mat(PaletteScript.GUARD_GREEN)
	var glass := _mat(PaletteScript.NIGHT_SKY, 0.2)
	var rubber := _mat(PaletteScript.FOG_DEPOT, 0.9)
	var steel := _mat(PaletteScript.FOG_RAID)
	var hub := _mat(PaletteScript.CONCRETE, 0.6)
	var lamp := _mat(PaletteScript.TEXT_PAPER)
	var tail := _mat(PaletteScript.WARNING_RED)
	_box(van, paint, Vector3(4.3, 1.5, 1.86), Vector3(0, 1.32, 0))            # the loaf
	_box(van, steel, Vector3(3.9, 0.2, 1.3), Vector3(0, 0.5, 0))              # frame under it
	_box(van, glass, Vector3(0.04, 0.5, 1.5), Vector3(2.15, 1.62, 0))         # windscreen
	_box(van, glass, Vector3(0.7, 0.45, 1.88), Vector3(1.3, 1.62, 0))         # cab windows
	_box(van, steel, Vector3(0.1, 0.16, 1.8), Vector3(2.2, 0.56, 0))          # bumpers
	_box(van, steel, Vector3(0.1, 0.16, 1.8), Vector3(-2.2, 0.56, 0))
	for z in [-0.62, 0.62]:
		_box(van, lamp, Vector3(0.05, 0.2, 0.2), Vector3(2.16, 1.0, z))
		_box(van, tail, Vector3(0.05, 0.2, 0.1), Vector3(-2.16, 0.95, z * 1.25))
	for x in [-1.15, 1.15]:
		for z in [-0.84, 0.84]:
			_wheel(van, rubber, 0.38, 0.22, Vector3(x, 0.38, z))
			_wheel(van, hub, 0.17, 0.24, Vector3(x, 0.38, z))
	return van

# A thin rod between two points (the frame).
static func _tube(parent: Node3D, mat: Material, a: Vector3, b: Vector3) -> void:
	var mi := MeshInstance3D.new()
	var mesh := CylinderMesh.new()
	mesh.top_radius = 0.022
	mesh.bottom_radius = 0.022
	mesh.height = a.distance_to(b)
	mesh.radial_segments = 6
	mi.mesh = mesh
	mi.material_override = mat
	mi.position = (a + b) * 0.5
	mi.basis = Basis(Quaternion(Vector3.UP, (b - a).normalized()))
	parent.add_child(mi)

static func _bike() -> Node3D:
	var bike := Node3D.new()
	bike.name = "Bike"
	var lean := Node3D.new()  # tilts the whole bike a few degrees on its kickstand
	lean.rotation.x = 0.12
	bike.add_child(lean)
	var rust := _mat(PaletteScript.RUST)
	var steel := _mat(PaletteScript.FOG_RAID)
	var rubber := _mat(PaletteScript.FOG_DEPOT, 0.95)
	for x in [-0.58, 0.58]:
		var tyre := MeshInstance3D.new()
		var torus := TorusMesh.new()
		torus.inner_radius = 0.31
		torus.outer_radius = 0.37
		torus.rings = 16
		torus.ring_segments = 6
		tyre.mesh = torus
		tyre.material_override = rubber
		tyre.rotation.x = PI / 2.0
		tyre.position = Vector3(x, 0.36, 0)
		lean.add_child(tyre)
	_tube(lean, rust, Vector3(-0.58, 0.36, 0), Vector3(-0.12, 0.78, 0))
	_tube(lean, rust, Vector3(-0.12, 0.78, 0), Vector3(0.42, 0.78, 0))
	_tube(lean, rust, Vector3(-0.12, 0.78, 0), Vector3(0.0, 0.34, 0))
	_tube(lean, rust, Vector3(0.0, 0.34, 0), Vector3(0.42, 0.78, 0))
	_tube(lean, rust, Vector3(0.0, 0.34, 0), Vector3(-0.58, 0.36, 0))
	_tube(lean, steel, Vector3(0.42, 0.78, 0), Vector3(0.58, 0.36, 0))       # fork
	_box(lean, steel, Vector3(0.06, 0.04, 0.5), Vector3(0.42, 0.88, 0))      # handlebar
	_box(lean, steel, Vector3(0.18, 0.05, 0.1), Vector3(-0.14, 0.86, 0))     # saddle
	_box(lean, steel, Vector3(0.4, 0.03, 0.2), Vector3(-0.7, 0.62, 0))       # rear rack
	return bike
