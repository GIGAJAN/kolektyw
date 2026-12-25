# The railway worker's body (#1102): a 1:1 port of createWorker in src/raid/workerModel.js. Boxes, cylinders and balls in
# flat colours, glued into one mesh per moving part (GuardGfx.merge_parts). The head is worker_face.gd.
# Built looking along +Z. "L" is the side at -X, as in JS: that is his RIGHT hand and leg.
# Empty hands on purpose: nothing he carries may read as a weapon.
class_name WorkerBody
extends RefCounted

const G := preload("res://scripts/npc/guard_gfx.gd")

const ANKLE := 0.115       # ankle joint above the floor
const SOLE_W := 0.154
const REST := 0.14         # knees a little bent when standing, radians
const HEAD_R := 0.113
const ARM_R := 0.052
const WIDTH := {"thin": 0.40, "average": 0.44, "belly": 0.47}   # jacket: broad shoulders
const DEPTH := {"thin": 0.23, "average": 0.26, "belly": 0.32}   # the belly is simply a deeper jacket

## Builds him under `model` and returns the joints (body, upper, legL/R, kneeL/R, footL/R, armL/R, head: Node3D)
## and "drop", the hip-to-ankle height the poses need.
static func build(model: Node3D, look: Dictionary) -> Dictionary:
	var h: float = look.height
	var hip := 0.51 * h                     # about half the body: a normal adult
	var body := Node3D.new()
	body.name = "body"
	model.add_child(body)
	var upper := Node3D.new()               # bends at the hips
	upper.name = "upper"
	upper.position.y = hip
	body.add_child(upper)
	var trunk := Node3D.new()               # cancels the hip height, so shapes below use heights above the floor
	trunk.position.y = -hip
	upper.add_child(trunk)
	var parts := {"body": body, "upper": upper}
	var sy: float = 1.12 * look.head_length
	var head_y := h - 0.20
	var top := head_y - HEAD_R * sy - 0.03   # the shoulders' height
	_legs(body, hip, parts)
	_jacket(trunk, look, hip - 0.07, top, head_y - HEAD_R * sy - 0.005)
	_vest(trunk, look, hip + 0.10, top)
	_arms(trunk, look, hip, top - 0.055, parts)
	var head := Node3D.new()
	head.name = "head"
	head.position = Vector3(0.0, head_y, 0.02)
	trunk.add_child(head)
	parts["head"] = head
	var shape := Node3D.new()               # the narrow / wide head is baked in, so the joint itself is never squashed
	shape.scale.x = look.head_width
	head.add_child(shape)
	WorkerFace.build(shape, HEAD_R, sy, look)
	G.merge_parts(model, parts.values())
	parts["drop"] = hip - ANKLE
	return parts

# Baggy quilted trousers (thick thigh, slimmer shin) over chunky boots. The thigh leans forward by REST and the shin back
# by the same, so the lengths are stretched by its cosine and the ankle ends up exactly ANKLE above the floor.
static func _legs(body: Node3D, hip: float, parts: Dictionary) -> void:
	var seg := (hip - ANKLE) / (2.0 * cos(REST))
	var cloth := Palette.WORKER_TROUSERS
	for side in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.position = Vector3(side * 0.115, hip, 0.0)
		leg.add_child(G.at(G.cyl(0.125, 0.10, seg, cloth), 0.0, -seg / 2.0, 0.0))
		for f in [0.3, 0.62]:   # quilting: a touch wider than the thigh there, or it hides inside
			var r: float = 0.131 - f * 0.025
			leg.add_child(G.at(G.cyl(r, r, 0.012, Palette.WORKER_QUILT), 0.0, -seg * f, 0.0))
		var knee := Node3D.new()
		knee.position.y = -seg
		leg.add_child(knee)
		knee.add_child(G.at(WorkerFace.ball(0.105, cloth), 0.0, 0.0, 0.01))   # baggy knee
		knee.add_child(G.at(G.cyl(0.098, 0.088, seg, cloth), 0.0, -seg / 2.0, 0.0))
		knee.add_child(G.at(G.cyl(0.104, 0.10, 0.20, Palette.WORKER_BOOTS), 0.0, -seg + 0.10, 0.0))   # boot shaft
		knee.add_child(G.at(G.cyl(0.118, 0.108, 0.07, cloth), 0.0, -seg + 0.215, 0.0))   # trousers bunched over the top
		var foot := Node3D.new()   # kept level with the floor by the pose
		foot.position.y = -seg
		knee.add_child(foot)
		foot.add_child(G.at(G.box(0.15, 0.09, 0.32, Palette.WORKER_BOOTS), 0.0, -0.055, 0.06))
		foot.add_child(G.at(G.box(SOLE_W, 0.028, 0.325, Palette.WORKER_BOOT_SOLE), 0.0, -ANKLE + 0.014, 0.06))
		body.add_child(leg)
		var tag := "L" if side < 0.0 else "R"
		parts["leg" + tag] = leg
		parts["knee" + tag] = knee
		parts["foot" + tag] = foot

static func _jacket(trunk: Node3D, look: Dictionary, bot: float, top: float, neck_y: float) -> void:
	var w: float = WIDTH[look.build]
	var d: float = DEPTH[look.build]
	var chest_h := top - bot - 0.12
	trunk.add_child(G.at(G.box(w + 0.03, 0.16, d + 0.03, Palette.WORKER_COAT), 0.0, bot + 0.08, 0.0))   # the hem flares a little
	trunk.add_child(G.at(G.box(w, chest_h, d, Palette.WORKER_COAT), 0.0, bot + 0.12 + chest_h / 2.0, 0.0))
	# Quilt lines show on the sides only. Front and back are under the vest, so they stay inside the chest there:
	# if they poked out they would flicker through the vest at a distance.
	var y := bot + 0.2
	while y < top - 0.03:
		trunk.add_child(G.at(G.box(w + 0.008, 0.012, d - 0.01, Palette.WORKER_QUILT), 0.0, y, 0.0))
		y += 0.09
	trunk.add_child(G.at(G.cyl(0.05, 0.052, 0.10, look.skin_shade, 7), 0.0, neck_y, 0.01))
	trunk.add_child(G.at(G.cyl(0.085, 0.10, 0.055, Palette.WORKER_COAT), 0.0, top + 0.012, 0.0))   # collar

# The hi-vis vest over it: front and back panels, shoulder straps, two dull stripes round and two braces up.
# Each layer stands a few mm proud of the one under it: faces in the same plane flicker.
static func _vest(trunk: Node3D, look: Dictionary, bot: float, torso_top: float) -> void:
	var w: float = WIDTH[look.build]
	var d: float = DEPTH[look.build]
	var top := torso_top + 0.005
	var h := top - bot
	var mid := bot + h / 2.0
	for back in [-1.0, 1.0]:
		var z: float = back * (d / 2.0 + 0.012)
		trunk.add_child(G.at(G.box(w + 0.012, h, 0.02, Palette.WORKER_VEST), 0.0, mid, z))
		for f in [0.30, 0.72]:
			trunk.add_child(G.at(G.box(w + 0.016, 0.042, 0.012, Palette.WORKER_REFLECT), 0.0, bot + h * f, z + back * 0.009))
		for s in [-1.0, 1.0]:
			trunk.add_child(G.at(G.box(0.045, h, 0.012, Palette.WORKER_REFLECT), s * w * 0.27, mid, z + back * 0.005))
	for s in [-1.0, 1.0]:
		trunk.add_child(G.at(G.box(0.07, 0.02, d + 0.05, Palette.WORKER_VEST), s * w * 0.27, top, 0.0))   # shoulder strap
		trunk.add_child(G.at(G.box(0.012, h * 0.35, d * 0.9, Palette.WORKER_VEST_DARK), s * (w / 2.0 + 0.006), bot + h * 0.2, 0.0))   # side seam
	trunk.add_child(G.at(G.box(0.012, h, 0.012, Palette.WORKER_VEST_DARK), 0.0, mid, d / 2.0 + 0.027))   # zip
	if look.notebook:   # a notebook and a pen in the chest pocket: he is the one who writes things down
		var x := -w * 0.22
		trunk.add_child(G.at(G.box(0.09, 0.075, 0.016, Palette.WORKER_VEST_DARK), x, torso_top - 0.17, d / 2.0 + 0.028))
		trunk.add_child(G.at(G.box(0.065, 0.05, 0.012, Palette.WORKER_NOTEBOOK), x, torso_top - 0.15, d / 2.0 + 0.034))
		trunk.add_child(G.at(G.cyl(0.006, 0.006, 0.07, Palette.GUARD_ARMBAND, 5), x + 0.03, torso_top - 0.14, d / 2.0 + 0.036))

static func _arms(trunk: Node3D, look: Dictionary, hip: float, shoulder: float, parts: Dictionary) -> void:
	var length := shoulder - hip + 0.04
	var skin: Color = Palette.WORKER_GLOVE if look.gloves else look.skin
	for side in [-1.0, 1.0]:
		var arm := Node3D.new()
		arm.position = Vector3(side * (float(WIDTH[look.build]) / 2.0 + 0.075), shoulder, 0.0)
		arm.add_child(G.at(G.cyl(ARM_R, ARM_R * 0.9, length, Palette.WORKER_COAT), 0.0, -length / 2.0, 0.0))
		var y := 0.1
		while y < length - 0.05:
			arm.add_child(G.at(G.cyl(ARM_R * 1.05, ARM_R * 1.05, 0.012, Palette.WORKER_QUILT), 0.0, -y, 0.0))
			y += 0.1
		arm.add_child(G.at(G.cyl(ARM_R * 1.04, ARM_R * 1.04, 0.05, Palette.WORKER_QUILT), 0.0, -length + 0.03, 0.0))   # knitted cuff
		arm.add_child(G.at(G.box(0.075, 0.095, 0.05, skin), 0.0, -length - 0.04, 0.0))
		arm.add_child(G.at(G.box(0.02, 0.05, 0.035, skin), -side * 0.03, -length - 0.03, 0.03))   # thumb
		trunk.add_child(arm)
		parts["arm" + ("L" if side < 0.0 else "R")] = arm
