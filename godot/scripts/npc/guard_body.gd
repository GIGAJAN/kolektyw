# Builds the railway guard from boxes and cylinders only (#534), ported 1:1 from createGuard() in
# src/raid/guardModel.js. Built in the JS frame (the face looks along +Z); RailwayGuard turns the whole
# model 180 degrees once, so the guard faces -Z (Godot's forward) and Node3D.look_at works on him.
#
# Hierarchy:  model -> body (walk bob, sway) -> legs (hip pivot -> knee pivot)
#                                            -> upper (hip bend) -> trunk (torso, arms, head)
# `trunk` is shifted down by the hip height, so everything inside keeps the absolute JS coordinates
# while `upper` turns round the hips.
class_name GuardBody
extends RefCounted

const G := preload("res://scripts/npc/guard_gfx.gd")

# Resting angle of the torch arm: held out in front so the beam leads the way (the JS TORCH_ARM).
const TORCH_ARM := -0.38
# The torch is tilted in the fist so that, with the arm out, the beam lands a few metres ahead.
const TORCH_TILT := 0.55
# The baton hangs down and forward from the fist.
const BATON_TILT := 1.1

## Builds the guard into `model` and returns the parts the animation drives (see RailwayGuard).
static func build(model: Node3D, v: Dictionary, beam: Dictionary) -> Dictionary:
	var hip_y: float = v.hipY
	var parts := {}
	var body := Node3D.new()
	body.name = "body"
	model.add_child(body)
	var upper := Node3D.new()
	upper.name = "upper"
	upper.position.y = hip_y
	body.add_child(upper)
	var trunk := Node3D.new()
	trunk.name = "trunk"
	trunk.position.y = -hip_y
	upper.add_child(trunk)
	parts["body"] = body
	parts["upper"] = upper

	_legs(body, v, parts)

	# --- torso: the coat ---
	if v.has("jacket"):
		# Kaban: the jacket hangs open over his belly (guard_jacket.gd).
		GuardJacket.new(v.jacket).build(trunk, v)
	else:
		_torso(trunk, v, parts)

	_left_arm(trunk, v, beam, parts)
	_right_arm(trunk, v, parts)
	_head(trunk, v, parts)
	_merge(model, trunk, parts)
	return parts

# One mesh per moving part (#594). Every node in `parts` is something the poses move or hide; the lens stays on its
# own because it switches on and off (the light and its material are not meshes).
static func _merge(model: Node3D, trunk: Node3D, parts: Dictionary) -> void:
	var pivots: Array = [trunk]
	for p in parts.values():
		if p is Node3D and p != parts.lens and not p is Light3D:
			pivots.append(p)
	G.merge_parts(model, pivots, [parts.lens])

# Legs (tracksuit bottoms, not regulation). The JS legs are one straight limb; here each is a thigh and a
# shin on a knee pivot, so the crouch can bend them. Straight, they are the same shape as in JS.
static func _legs(body: Node3D, v: Dictionary, parts: Dictionary) -> void:
	var len_: float = v.legLen
	var half := len_ / 2.0
	var r: float = v.legR
	var cloth: Color = v.get("trousers", Palette.GUARD_TRACKSUIT)
	var boot: Array = v.boot
	for side in [-1.0, 1.0]:
		var leg := Node3D.new()
		leg.name = "legL" if side < 0.0 else "legR"
		leg.position = Vector3(side * float(v.legSpread), float(v.hipY), 0.0)
		leg.add_child(G.at(G.cyl(r, r * 0.94, half, cloth, 8), 0.0, -half / 2.0, 0.0))
		var knee := Node3D.new()
		knee.name = "knee"
		knee.position.y = -half
		leg.add_child(knee)
		knee.add_child(G.at(G.cyl(r * 0.94, r * 0.88, half, cloth, 8), 0.0, -half / 2.0, 0.0))
		# Two white side stripes: tracksuit bottoms, because they are the only trousers he has left.
		# (Two, not three: three is a real brand's mark, and we keep real brands out of our art.)
		if not v.has("trousers"):
			var stripe_h := half - 0.04 * len_
			for k in [-0.5, 0.5]:
				leg.add_child(G.at(G.box(0.010, stripe_h, 0.008, Palette.GUARD_STRIPE), side * r * 0.97, -0.04 * len_ - stripe_h / 2.0, k * 0.022))
				knee.add_child(G.at(G.box(0.010, stripe_h, 0.008, Palette.GUARD_STRIPE), side * r * 0.90, -stripe_h / 2.0, k * 0.022))
		# The hem bunches over the boot.
		knee.add_child(G.at(G.cyl(r * 1.22, r * 1.1, 0.07, cloth, 8), 0.0, -half + 0.04, 0.0))
		# The foot turns at the ankle, so a crouch can keep the boot flat on the floor.
		var foot := Node3D.new()
		foot.name = "foot"
		foot.position.y = -half
		knee.add_child(foot)
		foot.add_child(G.at(G.box(boot[0], boot[1], boot[2], Palette.GUARD_BOOTS), 0.0, -float(boot[1]) / 2.0 + 0.02, 0.04))   # toes forward
		# Boot tongue flapping: unlaced, as always.
		foot.add_child(G.at(G.box(float(boot[0]) * 0.5, 0.05, 0.02, Palette.GUARD_STUBBLE), 0.0, -0.01, 0.04 + float(boot[2]) / 2.0))
		body.add_child(leg)
		var tag := "L" if side < 0.0 else "R"
		parts["leg" + tag] = leg
		parts["knee" + tag] = knee
		parts["foot" + tag] = foot

# The coat of the three non-kaban guards: a box torso with belt, buckle and the coat details.
static func _torso(trunk: Node3D, v: Dictionary, parts: Dictionary) -> void:
	var tw: float = v.torso[0]
	var th: float = v.torso[1]
	var td: float = v.torso[2]
	var hip_y: float = v.hipY
	trunk.add_child(G.at(G.box(tw, th, td, v.coatColor), 0.0, v.torsoY, 0.0))
	trunk.add_child(G.at(G.box(tw * 1.02, 0.07, td * 1.02, v.belt), 0.0, hip_y + 0.06, 0.0))
	trunk.add_child(G.at(G.box(0.07, 0.055, 0.02, Palette.GUARD_BUCKLE), 0.0, hip_y + 0.06, td / 2.0 + 0.01))
	trunk.add_child(G.at(G.torus(0.022, 0.006, 5, 10, Palette.GUARD_BRASS), -tw / 2.0 - 0.006, hip_y + 0.06, 0.05))   # the ring for a dog's lead
	GuardCoat.detail(trunk, v)
	if v.has("belly"):
		# An old man's belly over the belt: one soft shape, wider than deep, hiding the buckle.
		var belly := G.ball(1.0, v.coatColor, 10, 8)
		belly.scale = Vector3(tw * 0.50, th * 0.34, v.belly)
		trunk.add_child(G.at(belly, 0.0, hip_y + 0.20, td / 2.0 - 0.06))
	if v.get("cuffs", false):
		parts["hipCuffs"] = GuardCoat.hip_cuffs(trunk, v)
	if v.get("holster", false):
		GuardCoat.holster(trunk, v)
	# The bottle in the coat pocket (the tidy young one and the old militiaman have none).
	if not v.get("tidy", false) and not v.get("old", false):
		var bottle := G.cyl(0.035, 0.035, 0.18, Palette.GUARD_BOTTLE, 7)
		bottle.position = Vector3(tw / 2.0 - 0.08, hip_y + 0.20, td / 2.0 - 0.02)
		bottle.rotation.z = 0.12
		trunk.add_child(bottle)

# A closed fist at the end of an arm, with the knuckles on the outside (side = -1 for the left hand, +1 for
# the right) and the thumb wrapped over the top. Whatever he holds is added to the returned group and runs
# straight through the middle of the fist.
static func _fist(arm: Node3D, v: Dictionary, side: float) -> Node3D:
	var ar: float = v.armR
	var g := Node3D.new()
	g.position.y = -float(v.armLen) - 0.035
	g.add_child(G.box(ar * 2.0, 0.09, ar * 2.1, v.skin))
	g.add_child(G.at(G.box(0.026, 0.085, ar * 2.0, v.skinShade), side * ar * 1.05, 0.0, 0.0))
	g.add_child(G.at(G.box(ar * 1.2, 0.024, 0.04, v.skin), -side * ar * 0.2, 0.05, ar * 0.75))
	arm.add_child(g)
	return g

# Left arm: the torch.
static func _left_arm(trunk: Node3D, v: Dictionary, beam: Dictionary, parts: Dictionary) -> void:
	var ar: float = v.armR
	var al: float = v.armLen
	var arm := G.limb(ar, al, v.coatColor)
	arm.name = "armL"
	arm.position = Vector3(-float(v.shoulderX), float(v.shoulderY), 0.0)
	arm.rotation.x = TORCH_ARM
	# The OKT armband, worn on the left sleeve.
	arm.add_child(G.at(G.cyl(ar * 1.14, ar * 1.14, 0.09, Palette.GUARD_ARMBAND), 0.0, -al * 0.30, 0.0))
	arm.add_child(G.at(G.cyl(ar * 1.16, ar * 1.16, 0.014, Palette.GUARD_PATCH_TEXT), 0.0, -al * 0.30, 0.0))
	arm.add_child(G.at(G.cyl(ar * 1.1, ar * 1.1, 0.045, Palette.GUARD_CUFF), 0.0, -al + 0.03, 0.0))
	var hand := _fist(arm, v, -1.0)
	trunk.add_child(arm)

	# The torch runs through the fist and points forward. The light comes out of the lens, not the chest.
	var torch := Node3D.new()
	torch.name = "torch"
	torch.rotation.x = TORCH_TILT
	hand.add_child(torch)
	torch.add_child(G.at(G.rod(0.026, 0.026, 0.22, Palette.GUARD_TORCH, 7), 0.0, 0.0, 0.01))     # barrel
	torch.add_child(G.at(G.rod(0.044, 0.030, 0.08, Palette.GUARD_TORCH, 9), 0.0, 0.0, 0.155))    # head, wider at the front
	torch.add_child(G.at(G.rod(0.020, 0.020, 0.02, Palette.GUARD_BELT, 6), 0.0, 0.0, -0.105))                # end cap
	var lens := G.cyl(0.038, 0.038, 0.006, Palette.GUARD_LENS, 9)
	var lens_mat := G.glow_mat(Palette.GUARD_LENS)   # own material: it switches
	lens.material_override = lens_mat
	lens.rotation.x = PI / 2.0
	torch.add_child(G.at(lens, 0.0, 0.0, 0.197))

	# The beam sits on the lens. A SpotLight3D shines along its own -Z, and the model looks along +Z,
	# so the light is turned half a circle: after RailwayGuard turns the model it shines forward.
	var light := SpotLight3D.new()
	light.name = "Beam"
	light.light_color = Palette.FLASHLIGHT
	light.light_energy = beam.energy
	light.spot_range = beam.range
	light.spot_angle = beam.angle_deg
	light.shadow_enabled = false   # perf: no shadow map per guard (measure first, CLAUDE.md)
	light.position = Vector3(0.0, 0.0, 0.2)
	light.rotation.y = PI
	torch.add_child(light)
	parts["armL"] = arm
	parts["handL"] = hand
	parts["torch"] = torch
	parts["lens"] = lens
	parts["lens_mat"] = lens_mat
	parts["beam"] = light

# Right arm: the baton (black rubber; the militiaman has a white one with a side handle).
static func _right_arm(trunk: Node3D, v: Dictionary, parts: Dictionary) -> void:
	var ar: float = v.armR
	var al: float = v.armLen
	var arm := G.limb(ar, al, v.coatColor)
	arm.name = "armR"
	arm.position = Vector3(float(v.shoulderX), float(v.shoulderY), 0.0)
	arm.add_child(G.at(G.cyl(ar * 1.1, ar * 1.1, 0.045, Palette.GUARD_CUFF), 0.0, -al + 0.03, 0.0))
	var hand := _fist(arm, v, 1.0)
	trunk.add_child(arm)

	# Black rubber baton. At rest it hangs down and forward from the fist.
	var baton := Node3D.new()
	baton.name = "baton"
	baton.rotation.x = BATON_TILT
	hand.add_child(baton)
	var white: bool = v.get("whiteBaton", false)
	var shaft_c: Color = Palette.GUARD_BATON_WHITE if white else Palette.GUARD_BATON
	var grip_c: Color = Palette.GUARD_BATON_WHITE_GRIP if white else Palette.GUARD_BATON_GRIP
	baton.add_child(G.at(G.rod(0.019, 0.019, 0.46, shaft_c, 7), 0.0, 0.0, 0.21))      # shaft
	baton.add_child(G.at(G.rod(0.023, 0.023, 0.13, grip_c, 7), 0.0, 0.0, -0.03))      # ribbed grip
	if white:
		# PR-73: a short side handle on the grip, and a thicker tip.
		var side := G.cyl(0.014, 0.014, 0.12, grip_c, 6)
		side.rotation.z = PI / 2.0
		baton.add_child(G.at(side, 0.05, 0.0, 0.05))
		baton.add_child(G.at(G.rod(0.026, 0.026, 0.06, shaft_c, 7), 0.0, 0.0, 0.43))
	baton.add_child(G.at(G.rod(0.030, 0.030, 0.012, Palette.GUARD_BATON_GRIP, 8), 0.0, 0.0, 0.04))   # guard ring
	baton.add_child(G.at(G.rod(0.016, 0.016, 0.04, Palette.GUARD_BELT, 6), 0.0, 0.0, -0.11))                     # pommel

	# The cuffs he holds out while cuffing: hidden until the cuff pose shows them.
	var hand_cuffs := GuardCoat.cuffs()
	hand_cuffs.name = "handCuffs"
	hand_cuffs.position = Vector3(0.0, -0.07, 0.06)
	hand_cuffs.visible = false
	hand.add_child(hand_cuffs)
	parts["armR"] = arm
	parts["handR"] = hand
	parts["baton"] = baton
	parts["handCuffs"] = hand_cuffs

# Neck and head: forward head, rounded shoulders. He never stands straight.
static func _head(trunk: Node3D, v: Dictionary, parts: Dictionary) -> void:
	var neck := G.at(G.cyl(v.neckR, v.neckR, v.neckH, v.skinShade, 7), 0.0, v.neckY, 0.01)
	trunk.add_child(neck)
	var pivot := Node3D.new()
	pivot.name = "head"
	pivot.position = Vector3(0.0, v.headY, 0.03)
	pivot.rotation.x = 0.16   # head carried forward
	var head := G.ball(v.headR, v.skin, 14, 10)
	head.scale = Vector3(1.0, v.headStretch, 0.95)
	pivot.add_child(head)
	GuardFace.build(pivot, v)
	if v.hat == "ushanka":
		var hat := GuardHats.ushanka(v)
		hat.rotation.z = v.capTilt
		pivot.add_child(hat)
	else:
		var cap := GuardHats.cap(v)
		cap.position.y = float(v.headR) * float(v.headStretch) * 0.80
		cap.rotation.z = v.capTilt
		cap.rotation.y = 0.08
		pivot.add_child(cap)
	trunk.add_child(pivot)
	parts["head"] = pivot
