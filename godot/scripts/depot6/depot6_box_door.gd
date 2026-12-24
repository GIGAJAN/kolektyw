# The sliding door of the depot 6 box wagons (#616), drawn into the wagon's one mesh by Depot6BoxWagon.
# The old export painted a barn door with an X brace onto the side picture; a real PKP Gags-type covered wagon has a pressed-steel leaf
# with vertical ribs hanging from rollers on a top rail, a bottom guide rail, a vertical locking bar with a lever on its leading edge.
# Frame: z along the wagon, x across, y above the rail top; the wagon floor is at FL = 1.2.
# Everything stays inside the body width (|x| <= HW), so the one wagon collider is unchanged. Detail (ribs, rust, worn paint) comes
# from the photo look (Depot6RollingLook kind "door", shaders/rolling_wear.gdshader) in this same frame. UV2 = (paint family, part): part 1
# = the leaf, 2 = the hardware.
class_name Depot6BoxDoor
extends RefCounted

const FL := 1.2      # wagon floor above the rail top
const HW := 1.57     # the widest thing of the wagon: the door's rails, just in front of the posts (Depot6BoxWagon.POST_X)
const HB := 1.48     # the leaf hangs in front of the boards (1.49)
const LEAF := Vector4(-0.95, FL + 0.1, 0.95, FL + 2.75)  # z0, y0, z1, y1
const RAIL_Z := Vector2(-2.9, 1.0)  # the rails run on past the opening on the side the leaf slides to (-z), as the old ones did
const LEVER := Vector2(0.75, FL + 1.1)  # z, y of the lever
const SHOE := 0.7  # rollers and guide shoes at z = +-this

const Pen := preload("res://scripts/depot6/depot6_wagon_pen.gd")

# Tells a rolling_wear material where the door is (the leaf's own one and the wagon side's).
static func place(m: ShaderMaterial) -> void:
	m.set_shader_parameter("door_box", LEAF)
	m.set_shader_parameter("door_rail", Vector3(RAIL_Z.x, RAIL_Z.y, FL + 2.8))
	m.set_shader_parameter("door_lever", LEVER)
	m.set_shader_parameter("door_shoe", SHOE)

# Draws the door on both sides. Pen.letters: the leaf carries the lettering of its side, on the same map as the boards.
static func add(p: Depot6WagonPen) -> void:
	for sg: float in [-1.0, 1.0]:
		p.paint("red", Pen.LEAF)
		p.letters = true
		_box(p, sg, LEAF.x, LEAF.z, HB, HW - 0.025, LEAF.y, LEAF.w)
		p.letters = false
		# hardware (rusty steel): leaf edge stiles, top and bottom rail, two roller hangers, locking bar + lever
		p.paint("steel", Pen.HARDWARE)
		_box(p, sg, -0.98, -0.92, HB, HW - 0.005, LEAF.y, LEAF.w)
		_box(p, sg, 0.92, 0.98, HB, HW - 0.005, LEAF.y, LEAF.w)
		_box(p, sg, RAIL_Z.x, RAIL_Z.y, HB, HW - 0.003, FL + 2.8, FL + 2.88)
		_box(p, sg, RAIL_Z.x, RAIL_Z.y, HB, HW - 0.005, FL + 0.02, FL + 0.08)
		for hz: float in [-SHOE, SHOE]:
			_box(p, sg, hz - 0.07, hz + 0.07, HW - 0.035, HW, FL + 2.70, FL + 2.9)
		_box(p, sg, 0.86, 0.90, HW - 0.03, HW, FL + 0.2, FL + 2.65)
		_box(p, sg, 0.61, 0.86, HW - 0.03, HW - 0.004, FL + 1.08, FL + 1.13)

# Box between z0..z1, |x| = c0..c1 on side sg, y0..y1. The face against the body is skipped.
static func _box(p: Depot6WagonPen, sg: float, z0: float, z1: float, c0: float, c1: float, y0: float, y1: float) -> void:
	p.box(Vector3(minf(sg * c0, sg * c1), y0, z0), Vector3(maxf(sg * c0, sg * c1), y1, z1), "x" if sg > 0.0 else "X")
