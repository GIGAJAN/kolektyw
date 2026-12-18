# The guard's face (#534), ported 1:1 from buildFace() in src/raid/guardModel.js.
# A drinker's face spelled out in small flat shapes: yellowed half-shut eyes under heavy lids and brows,
# bags, a bulbous red nose with nostrils, a moustache, a slack mouth, stubble, grey hair at the temples.
# Nothing here is subtle, because in fog at night subtle is invisible. Positions are in units of the head
# radius R, and every feature is set onto the curved surface of the head, so nothing floats or sinks.
class_name GuardFace
extends RefCounted

const G := preload("res://scripts/npc/guard_gfx.gd")

static func build(parent: Node3D, v: Dictionary) -> void:
	var R: float = v.headR
	var sy: float = v.headStretch
	var skin: Color = v.skin
	var shade: Color = v.skinShade
	var young: bool = v.get("young", false)
	var hollow: bool = v.hollow
	var sly: bool = v.get("slyEyes", false)
	var stubble_days: int = v.get("stubbleDays", 0)
	var brow_tilt: float = v.browTilt

	var surf := func(x: float, y: float) -> float:
		return 0.95 * R * sqrt(maxf(0.05, 1.0 - pow(x / R, 2.0) - pow(y / (R * sy), 2.0)))
	# Sets a feature on the head surface at (xr, yr) in head radii, `lift` further out.
	var put := func(mesh: Node3D, xr: float, yr: float, lift := 0.0) -> Node3D:
		var x := xr * R
		var y := yr * R * sy
		mesh.position = Vector3(x, y, surf.call(x, y) + lift * R)
		mesh.rotation.y += asin(clampf(xr, -0.9, 0.9)) * 0.6   # follow the curve
		parent.add_child(mesh)
		return mesh
	var b := func(w: float, h: float, d: float, color: Color) -> Node3D:
		return G.box(w * R, h * R, d * R, color)
	var ball := func(r: float, color: Color, w := 8, h := 6) -> Node3D:
		return G.ball(r * R, color, w, h)

	# --- eyes, lids, bags, brows ---
	# sly: small, narrow, cunning eyes (MUSOR): a tiny socket, a sliver of white, a pupil that looks
	# sideways, the lid pulled low. The others have the big tired drinker's eyes.
	for s in [-1.0, 1.0]:
		put.call(b.call(0.32, 0.17, 0.10, shade) if sly else b.call(0.46, 0.28, 0.10, shade), s * 0.38, 0.13 if sly else 0.15)   # the socket, in shadow
		put.call(b.call(0.19, 0.06, 0.06, Palette.GUARD_EYE_WHITE) if sly else b.call(0.30, 0.12, 0.06, Palette.GUARD_EYE_WHITE),
			s * 0.38, 0.125 if sly else 0.14, 0.04)   # yellowed white
		put.call(b.call(0.08, 0.06, 0.04, Palette.GUARD_EYE) if sly else b.call(0.12, 0.11, 0.04, Palette.GUARD_EYE),
			s * (0.40 if sly else 0.35), 0.125 if sly else 0.135, 0.075)   # pupil: sly ones look aside
		put.call(b.call(0.30, 0.09, 0.08, skin) if sly else b.call(0.36, 0.09, 0.08, skin), s * 0.38, 0.17 if sly else 0.215, 0.06)   # heavy lid
		if sly:
			put.call(b.call(0.26, 0.05, 0.07, skin), s * 0.38, 0.085, 0.06)   # the lower lid pushed up: a slit
		if not young:
			put.call(b.call(0.36, 0.09, 0.08, shade), s * 0.38, 0.03, 0.04)         # the bag underneath
			put.call(b.call(0.28, 0.03, 0.04, Palette.GUARD_MOUTH), s * 0.38, -0.02, 0.07)   # ...and its fold
		# Brows: knitted down on the swollen one (angry), lifted inward on the dried one (sad).
		var brow: Node3D = put.call(b.call(0.44, 0.10, 0.12, Palette.GUARD_BROW), s * 0.40, 0.28 if sly else 0.33, 0.06)
		brow.rotation.z = s * brow_tilt
		# Crow's feet at the outer corners.
		if not young:
			for k in [-1.0, 1.0]:
				var line: Node3D = put.call(b.call(0.16, 0.025, 0.03, Palette.GUARD_MOUTH), s * 0.70, 0.14 + k * 0.06, 0.01)
				line.rotation.z = s * k * 0.35
		# Ears, too big and sticking out, with a shaded hollow. The cap rests on them.
		parent.add_child(G.at(G.box(R * 0.12, R * 0.36, R * 0.24, skin), s * R * 1.0, R * 0.02 * sy, 0.0))
		parent.add_child(G.at(G.box(R * 0.04, R * 0.22, R * 0.14, shade), s * R * 1.06, R * 0.02 * sy, R * 0.01))
		# Grey hair at the temples, sticking out under the cap.
		parent.add_child(G.at(G.box(R * 0.14, R * 0.32, R * 0.50, Palette.GUARD_STUBBLE if young else Palette.GUARD_HAIR),
			s * R * 0.93, R * 0.30 * sy, -R * 0.12))
	if not hollow and not young:
		# Two vertical frown lines between the brows.
		for s in [-1.0, 1.0]:
			put.call(b.call(0.03, 0.13, 0.04, Palette.GUARD_MOUTH), s * 0.07, 0.28, 0.05)

	# --- nose: bridge, bulb, red tip, wings and nostrils ---
	var n: float = v.noseScale
	put.call(b.call(0.16 * n, 0.30, 0.16, skin), 0.0, 0.14, 0.06)
	put.call(ball.call(0.25 * n, Palette.GUARD_NOSE), 0.0, -0.06, 0.14 * n)
	put.call(ball.call(0.19 * n, Palette.GUARD_NOSE if young else Palette.GUARD_NOSE_TIP, 7, 5), 0.0, -0.12, 0.24 * n)
	for s in [-1.0, 1.0]:
		put.call(ball.call(0.12 * n, Palette.GUARD_NOSE, 6, 5), s * 0.15 * n, -0.15, 0.10)
		put.call(b.call(0.07, 0.04, 0.05, Palette.GUARD_NOSTRIL), s * 0.08, -0.29, 0.17 * n)

	# --- cheeks: burst veins on the swollen one, hollows under a cheekbone on the dried one ---
	for s in [-1.0, 1.0]:
		if hollow:
			put.call(b.call(0.30, 0.46, 0.08, shade), s * 0.58, -0.14, 0.0)
			put.call(b.call(0.30, 0.08, 0.08, skin), s * 0.56, 0.10, 0.03)
		elif not young and stubble_days == 0:   # (the stubbly one has a pale, tired face instead of a drinker's red one)
			put.call(b.call(0.40, 0.28, 0.06, Palette.GUARD_CAPILLARIES), s * 0.58, -0.08, 0.0)
			for d in [[0.0, 0.04], [0.10, -0.06], [-0.08, -0.10], [0.06, -0.16]]:
				put.call(b.call(0.06, 0.04, 0.03, Palette.GUARD_VEINS), s * (0.58 + d[0]), -0.08 + d[1], 0.04)

	# --- three days of stubble: a grey-black shadow over the cheeks, the lip, the chin and the throat ---
	if stubble_days > 0:
		for s in [-1.0, 1.0]:
			put.call(b.call(0.26, 0.20, 0.04, Palette.GUARD_STUBBLE), s * 0.50, -0.27, 0.02)
			put.call(b.call(0.10, 0.22, 0.04, Palette.GUARD_STUBBLE), s * 0.80, -0.16, -0.02)   # sideburns down to the jaw
		put.call(b.call(0.56, 0.10, 0.06, Palette.GUARD_STUBBLE), 0.0, -0.31, 0.10)
		put.call(b.call(0.46, 0.18, 0.06, Palette.GUARD_STUBBLE), 0.0, -0.64, 0.04)

	# --- moustache ---
	if v.moustache == "walrus":
		put.call(b.call(0.62, 0.15, 0.14, Palette.GUARD_MOUSTACHE), 0.0, -0.33, 0.10)
		for s in [-1.0, 1.0]:
			var end: Node3D = put.call(b.call(0.13, 0.28, 0.12, Palette.GUARD_MOUSTACHE), s * 0.30, -0.45, 0.06)
			end.rotation.z = s * 0.18
	elif v.moustache != "none":
		put.call(b.call(0.46, 0.05, 0.07, Palette.GUARD_MOUSTACHE), 0.0, -0.32, 0.08)

	# --- mouth: the dried one's jaw hangs open, and there is a gold tooth in it ---
	var gold: bool = v.goldTooth
	var mouth_h := 0.11 if gold else (0.035 if young else 0.06)
	put.call(b.call(0.42, mouth_h, 0.06, Palette.GUARD_MOUTH), 0.0, -0.45, 0.02)
	if not young:
		put.call(b.call(0.34, 0.06, 0.06, Palette.GUARD_LIP), 0.0, -0.45 - mouth_h / 2.0 - 0.03, 0.04)   # lower lip, thick and slack
	for s in [-1.0, 1.0]:
		var corner: Node3D = put.call(b.call(0.08, 0.035, 0.05, Palette.GUARD_MOUTH), s * 0.23, -0.49, 0.02)
		corner.rotation.z = -s * 0.6   # turned down
	if gold:
		put.call(b.call(0.08, 0.07, 0.03, Palette.GUARD_GOLD_TOOTH), 0.08, -0.44, 0.05)

	# --- stubble over the jaw, a double chin, and the back of the head ---
	if not young:
		var jaw: Node3D = ball.call(0.72, Palette.GUARD_STUBBLE, 9, 6)
		jaw.scale = Vector3(1.0, 0.42, 0.72)
		parent.add_child(G.at(jaw, 0.0, -R * 0.60 * sy, R * 0.30))
	if v.doubleChin:
		var chin: Node3D = ball.call(0.60, shade)
		chin.scale = Vector3(1.05, 0.42, 0.75)
		parent.add_child(G.at(chin, 0.0, -R * 0.86, R * 0.28))
		# Rolls of neck at the back, under the cap.
		for i in 2:
			parent.add_child(G.at(G.box(R * (1.1 - i * 0.15), R * 0.14, R * 0.30, shade if i == 1 else skin),
				0.0, -R * (0.70 + i * 0.16), -R * 0.62))
	# Grey hair across the back, so from behind he is still somebody.
	parent.add_child(G.at(G.box(R * 1.5, R * 0.40, R * 0.40, Palette.GUARD_STUBBLE if young else Palette.GUARD_HAIR),
		0.0, R * 0.22 * sy, -R * 0.84))
