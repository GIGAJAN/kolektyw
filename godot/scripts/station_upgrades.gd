# Shows on the stations what was bought from Kuzmicz (#1050): one mesh per station, one sheet each, only from level 2 on; level 1
# looks as it always did. A station calls watch() once with what to do about its level; a small clock then notices a purchase, or a
# friend's one in a shared game, while you are standing there. The dismantling view asks for its own tools (dismantle_view.gd).
extends Node

const Worn := preload("res://scripts/worn_mesh.gd")
const Art := preload("res://scripts/station_upgrade_art.gd")
const Bench := preload("res://scripts/dismantle_model.gd")

const EVERY := 0.5  # seconds between looks at the saved level

static var _skins := {}

var _id: String
var _show: Callable  # (level)
var _level := 0
var _left := 0.0

static func watch(station: Node3D, id: String, show: Callable) -> void:
	var w: Node = (load("res://scripts/station_upgrades.gd") as GDScript).new()
	w.name = "LevelLook"
	w._id = id
	w._show = show
	station.add_child(w)
	w._look()

func _process(delta: float) -> void:
	_left -= delta
	if _left <= 0.0:
		_left = EVERY
		_look()

func _look() -> void:
	var now := int(get_node("/root/GameState").state["upgrades"].get(_id, 1))
	if now != _level:
		_level = now
		_show.call(now)

# For a station whose first level is part of the place's look: a node at `at` that only exists from level 2. It is drawn and lit as
# far and by the same lamps as the station's own small things.
static func add_on(station: Node3D, id: String, at: Transform3D, build: Callable) -> void:
	watch(station, id, func(level: int) -> void:
		var old := station.get_node_or_null("LevelTwo")
		if old != null and level < 2:
			old.free()
		if old == null and level >= 2:
			var n := Node3D.new()
			n.name = "LevelTwo"
			n.transform = at
			station.add_child(n)
			build.call(n))

static func _skin(sheet: String) -> StandardMaterial3D:
	if not _skins.has(sheet):
		_skins[sheet] = Worn.skin(Art.DIR + sheet + ".png")
	return _skins[sheet]

# The barrel walled in: origin on the floor under the drum, its fire door towards +x (as stove_fire.gd). The steel frame of the door,
# the drum's old pipe and the pot on its lid stay and stand out of the brick.
static func brick_stove(parent: Node3D) -> MeshInstance3D:
	var w := Worn.new(512, 10801)
	w.wob = 0.005
	var x0 := -0.345
	var x1 := 0.300
	var z0 := -0.335
	var z1 := 0.375
	var top := 1.005
	w.box(Vector3(x1 - x0, top, z1 - z0), Vector3((x0 + x1) * 0.5, top * 0.5, (z0 + z1) * 0.5), {"right": Art.FRONT, "left": Art.FRONT, "front": Art.SIDE, "back": Art.SIDE}, Vector3(0.004, 0, -0.005), 330.0, 0.985)
	w.wob = 0.003
	# a course that sticks out at the foot, one brick of it gone, and one under the hob
	for q: Array in [[0.316, -0.27, 0.13], [0.318, -0.04, 0.22], [0.314, 0.285, 0.18]]:
		w.box(Vector3(0.036, 0.075, q[2]), Vector3(q[0], 0.037, q[1]), Art.BRICKS, Vector3(0, 0.03 * sin(float(q[1]) * 20.0), 0), 330.0)
	for z: float in [z1 + 0.008, z0 - 0.006]:
		w.box(Vector3(x1 - x0 - 0.02, 0.072, 0.034), Vector3(-0.03, 0.036, z), Art.BRICKS, Vector3.ZERO, 330.0)
	for i in 3:
		w.box(Vector3(0.03, 0.062, 0.225), Vector3(0.304 + 0.004 * (i % 2), 0.958, -0.215 + i * 0.236), Art.BRICKS, Vector3(0, 0.02 * (i - 1), 0), 330.0)
	# angle iron up the near corners, a strap round the middle with its bolt
	for z: float in [z0 + 0.012, z1 - 0.012]:
		w.box(Vector3(0.036, 0.90, 0.006), Vector3(x1 - 0.014, 0.52, z + 0.016 * signf(z)), Art.IRON)
		w.box(Vector3(0.006, 0.90, 0.036), Vector3(x1 + 0.004, 0.52, z), Art.IRON)
	for z: float in [z0 - 0.002, z1 + 0.003]:
		w.box(Vector3(x1 - x0 + 0.01, 0.030, 0.007), Vector3((x0 + x1) * 0.5, 0.70, z), Art.IRON, Vector3(0, 0, 0.012))
	w.box(Vector3(0.007, 0.030, z1 - z0 + 0.01), Vector3(x1 + 0.007, 0.703, (z0 + z1) * 0.5), Art.IRON)
	w.rod(Vector3(x1 + 0.008, 0.704, 0.30), Vector3(x1 + 0.028, 0.704, 0.30), 0.011, Art.IRON, 6, Art.IRON)
	# the hob, cracked across a corner and lying a little off true
	w.box(Vector3(0.70, 0.024, 0.755), Vector3(-0.018, 1.016, 0.018), {"top": Art.TOP, "all": Art.IRON}, Vector3(0.004, 0.012, 0.003), 330.0)
	for q: Array in [[-0.25, 1.058, 0.24, 0.35], [-0.24, 1.123, 0.23, -0.12]]:  # two spare bricks left to dry on it
		w.box(Vector3(0.12, 0.063, 0.23), Vector3(q[0], q[1], q[2]), Art.BRICKS, Vector3(0, q[3], 0.01), 330.0)
	# the flue: roof tin beaten round the old pipe, in three lengths, with a collar and a damper
	w.lathe([[0.090, 1.135], [0.096, 1.100], [0.135, 1.040], [0.142, 1.028]], 10, Rect2(242, 460, 170, 50), Rect2(), Rect2(), 0.003)
	w.lathe([[0.079, 1.545], [0.081, 1.300], [0.086, 1.294], [0.086, 1.270], [0.082, 1.265], [0.084, 1.060]], 11, Art.FLUE, Rect2(), Rect2(), 0.0025)
	w.lathe([[0.062, 1.552], [0.083, 1.548], [0.084, 1.518]], 11, Art.IRON)
	w.rod(Vector3(0.0, 1.40, -0.10), Vector3(0.0, 1.40, 0.125), 0.006, Art.IRON, 5)
	w.tube(Worn.bend([Vector3(0.0, 1.40, 0.12), Vector3(0.012, 1.405, 0.135), Vector3(0.03, 1.36, 0.137)], 2), 0.0055, Art.IRON, 5)
	return w.put(parent, _skin("stove"))

# A hand-cranked stripper clamped to the edge of the bench: origin on the bench top at the edge, you stand at -x. A cable is in it,
# its jacket slit and curling off.
static func stripper(parent: Node3D) -> MeshInstance3D:
	var w := Worn.new(256, 10802)
	w.wob = 0.0012
	w.at = Transform3D(Basis.from_scale(Vector3.ONE * 1.65), Vector3.ZERO)  # over life size, it must be seen from the door
	# the clamp under the edge
	w.box(Vector3(0.115, 0.016, 0.075), Vector3(0.045, 0.008, 0), Art.CAST)
	w.box(Vector3(0.018, 0.115, 0.055), Vector3(-0.018, -0.045, 0), Art.CAST)
	w.box(Vector3(0.080, 0.016, 0.048), Vector3(0.018, -0.103, 0), Art.CAST)
	w.rod(Vector3(0.035, -0.165, 0), Vector3(0.035, -0.052, 0), 0.007, Art.THREAD, 7)
	w.rod(Vector3(0.012, -0.160, 0.012), Vector3(0.058, -0.163, -0.012), 0.004, Art.STEEL, 5)
	# two cheeks, two toothed rollers, the bridge with its pressure screw and the blade
	for z: float in [-0.036, 0.036]:
		w.box(Vector3(0.082, 0.165, 0.011), Vector3(0.045, 0.095, z), Art.CAST, Vector3(0, 0, 0.01 * signf(z)), 900.0, 0.62)
	w.box(Vector3(0.050, 0.016, 0.086), Vector3(0.045, 0.184, 0), Art.STEEL)
	w.rod(Vector3(0.045, 0.062, -0.031), Vector3(0.045, 0.062, 0.031), 0.029, Art.ROLLER, 12)
	w.rod(Vector3(0.046, 0.127, -0.031), Vector3(0.046, 0.127, 0.031), 0.024, Art.ROLLER, 12)
	w.rod(Vector3(0.045, 0.17, 0), Vector3(0.045, 0.246, 0), 0.007, Art.THREAD, 7, Art.STEEL)
	w.tube([Vector3(0.045, 0.238, -0.042), Vector3(0.045, 0.246, 0), Vector3(0.045, 0.241, 0.044)], 0.0065, Art.STEEL, 5)
	w.box(Vector3(0.006, 0.05, 0.030), Vector3(0.004, 0.128, 0.0), Art.STEEL, Vector3(0, 0, -0.5))
	# gears outside, the crank with its wooden knob
	w.rod(Vector3(0.045, 0.062, 0.044), Vector3(0.045, 0.062, 0.053), 0.036, Art.THREAD, 14, Art.GEAR)
	w.rod(Vector3(0.046, 0.127, 0.044), Vector3(0.046, 0.127, 0.053), 0.031, Art.THREAD, 14, Art.GEAR)
	w.rod(Vector3(0.045, 0.062, 0.03), Vector3(0.045, 0.062, 0.088), 0.008, Art.STEEL, 7, Art.STEEL)
	w.box(Vector3(0.024, 0.024, 0.014), Vector3(0.045, 0.062, 0.083), Art.STEEL)
	w.tube(Worn.bend([Vector3(0.045, 0.062, 0.084), Vector3(0.043, 0.125, 0.090), Vector3(0.032, 0.190, 0.098), Vector3(0.022, 0.248, 0.102)], 2), 0.0085, Art.STEEL, 5)
	var was := w.at
	w.at = was * w.along(Vector3(0.021, 0.248, 0.098), Vector3(0.018, 0.253, 0.168))
	w.lathe([[0.009, 0.070], [0.0165, 0.062], [0.0125, 0.032], [0.016, 0.009], [0.010, 0.0]], 8, Art.WOOD, Art.WOOD)
	w.at = was
	# the cable: black jacket in, bare copper out, the peel falling aside
	w.tube(Worn.bend([Vector3(0.235, 0.012, 0.07), Vector3(0.18, 0.030, 0.03), Vector3(0.12, 0.085, 0.004), Vector3(0.05, 0.0955, 0.0)], 3), 0.0085, Art.SHEATH, 6)
	w.tube(Worn.bend([Vector3(0.05, 0.0955, 0.0), Vector3(-0.03, 0.098, 0.0), Vector3(-0.075, 0.075, -0.008), Vector3(-0.092, 0.02, -0.012), Vector3(-0.094, -0.075, -0.004)], 3), 0.0048, Art.COPPER, 5)
	var peel := []
	for r: float in [-0.005, 0.005]:
		var row := []
		for i in 9:
			var a := i * 0.75
			row.append(Vector3(0.012 - i * 0.006 - sin(a) * 0.012, 0.104 + i * 0.0015 + cos(a) * 0.013 - 0.0006 * i * i, -0.004 - i * 0.006 + r))
		peel.append(row)
	w.grid(peel, Art.SHEATH, Vector3.UP)
	return w.put(parent, _skin("stripper"))

# The electronics bench in the room: the same iron on its stand and the same loupe as in the dismantling view.
# `along` = where the stand is free to sit along the table, which differs from place to place.
static func solder_kit(parent: Node3D, along := -0.24) -> void:
	# a little over life size, or nobody would notice them from the door
	var stand := Bench.node(parent, Vector3(-0.15, 0, along))
	stand.rotation.y = -1.2
	stand.scale = Vector3.ONE * 1.4
	Bench.iron_stand(stand)
	var iron := Bench.tool_of(stand, "iron2")
	iron.transform = Bench._in_stand()
	Bench.loupe(parent, Transform3D(Basis(Vector3.UP, PI * 0.86).scaled(Vector3.ONE * 1.5), Vector3(0.10, 0, 0.52)), 1.45)
