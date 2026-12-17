# The coat of the three non-kaban guards and the things on the belt (#534), ported 1:1 from
# buildCoatDetail(), addCuffs() and addHolster() in src/raid/guardModel.js.
class_name GuardCoat
extends RefCounted

const G := preload("res://scripts/npc/guard_gfx.gd")

# A quilted black work jacket (bushlat) on a zip, the kind issued to every guard and stoker in the country:
# fake-fur collar, stitched quilting, a cheap yellow-on-black OKHRANA patch, collar tabs (one of them gone)
# and a knitted sweater at the neck.
static func detail(body: Node3D, v: Dictionary) -> void:
	var tw: float = v.torso[0]
	var th: float = v.torso[1]
	var td: float = v.torso[2]
	var torso_y: float = v.torsoY
	var hip_y: float = v.hipY
	var front := td / 2.0 + 0.006
	var top := torso_y + th / 2.0
	var tidy: bool = v.get("tidy", false)

	# Horizontal quilting all the way round.
	for i in range(1, 5):
		body.add_child(G.at(G.box(tw * 1.008, 0.009, td * 1.008, Palette.GUARD_QUILT), 0.0, torso_y - th / 2.0 + (th * i) / 5.0, 0.0))
	# Zip down the front, a little off centre, open at the throat.
	body.add_child(G.at(G.box(0.012, th * 0.82, 0.008, Palette.GUARD_ZIP), 0.018, torso_y - th * 0.07, front))
	body.add_child(G.at(G.box(0.016, 0.028, 0.010, Palette.GUARD_ZIP), 0.018, top - th * 0.17, front + 0.004))   # the pull

	# Knitted sweater collar round the neck, and the fur collar of the jacket over it.
	var neck_r: float = v.neckR
	body.add_child(G.at(G.cyl(neck_r * 1.45, neck_r * 1.6, 0.06, Palette.GUARD_SWEATER, 9), 0.0, top + 0.02, 0.01))
	body.add_child(G.at(G.box(tw * 0.92, 0.048, td * 0.96, Palette.GUARD_COLLAR_FUR), 0.0, top - 0.004, -0.004))
	for s in [-1.0, 1.0]:
		var lap := G.at(G.box(tw * 0.16, 0.10, 0.022, Palette.GUARD_COLLAR_FUR), s * tw * 0.15, top - 0.05, front + 0.004)   # collar points, falling forward
		lap.rotation.z = s * 0.35
		body.add_child(lap)
	# Collar tabs with the hammer-and-wrench pin. The right one fell off years ago.
	var tab := G.at(G.box(0.040, 0.026, 0.006, Palette.GUARD_COAT_DARK), -tw * 0.27, top - 0.09, front + 0.006)
	tab.rotation.z = 0.35
	body.add_child(tab)
	body.add_child(G.at(G.box(0.012, 0.012, 0.006, Palette.GUARD_BRASS), -tw * 0.27, top - 0.09, front + 0.010))
	if tidy:
		# Nothing has fallen off him yet: the second tab, with a shiny badge.
		var tab2 := G.at(G.box(0.040, 0.026, 0.006, Palette.GUARD_COAT_DARK), tw * 0.27, top - 0.09, front + 0.006)
		tab2.rotation.z = -0.35
		body.add_child(tab2)
		body.add_child(G.at(G.box(0.012, 0.012, 0.006, Palette.GUARD_PATCH_TEXT), tw * 0.27, top - 0.09, front + 0.010))

	# OKHRANA patch on the left chest: black, with a yellow line where the letters are.
	body.add_child(G.at(G.box(tw * 0.30, 0.050, 0.006, Palette.GUARD_PATCH), -tw * 0.24, torso_y + th * 0.18, front))
	body.add_child(G.at(G.box(tw * 0.24, 0.014, 0.004, Palette.GUARD_PATCH_TEXT), -tw * 0.24, torso_y + th * 0.18, front + 0.004))
	# A veteran-of-labour pin below it, crooked. The real medals are in a drawer at home.
	var ribbon := G.at(G.box(0.022, 0.030, 0.006, Palette.GUARD_RIBBON), -tw * 0.30, torso_y + th * 0.06, front)
	ribbon.rotation.z = 0.25
	body.add_child(ribbon)
	body.add_child(G.at(G.cyl(0.012, 0.012, 0.006, Palette.GUARD_BRASS, 7), -tw * 0.30, torso_y + th * 0.02, front))

	# Two lower patch pockets; the right flap torn and hanging.
	for s in [-1.0, 1.0]:
		body.add_child(G.at(G.box(tw * 0.26, th * 0.22, 0.010, Palette.GUARD_COAT_DARK), s * tw * 0.26, torso_y - th * 0.26, front))
		var flap := G.at(G.box(tw * 0.27, 0.030, 0.014, Palette.GUARD_COAT), s * tw * 0.26, torso_y - th * 0.14, front + 0.004)
		if s > 0.0 and not tidy:
			flap.rotation.z = -0.45   # the tidy one's flaps are pressed
		body.add_child(flap)

	# Keys on the belt. He jingles before you ever see him.
	var keys := G.at(Node3D.new(), tw * 0.30, hip_y - 0.02, front - 0.01)
	keys.add_child(G.cyl(0.020, 0.020, 0.005, Palette.GUARD_BRASS))
	for i in 3:
		var k := G.at(G.box(0.008, 0.055, 0.003, Palette.GUARD_ZIP), -0.008 + i * 0.008, -0.034, 0.002)
		k.rotation.z = (i - 1) * 0.22
		keys.add_child(k)
	body.add_child(keys)

	# A whistle he never blows, on a cord round the neck.
	var cord := G.at(G.box(0.006, 0.16, 0.006, Palette.GUARD_BELT), -0.05, top - 0.09, front - 0.004)
	cord.rotation.z = 0.2
	body.add_child(cord)
	var whistle := G.at(G.cyl(0.011, 0.011, 0.05, Palette.GUARD_TORCH, 6), -0.075, top - 0.175, front + 0.004)
	whistle.rotation.x = PI / 2.0
	body.add_child(whistle)

	# The hem, worn through.
	body.add_child(G.at(G.box(tw * 1.01, 0.03, td * 1.01, Palette.GUARD_COAT_DARK), 0.0, torso_y - th / 2.0 + 0.012, 0.0))

# Handcuffs: two steel rings and a short chain. Built once for the belt (left hip) and once for the hand.
static func cuffs() -> Node3D:
	var g := Node3D.new()
	for dx in [-0.035, 0.035]:
		g.add_child(G.at(G.torus(0.03, 0.007, 5, 10, Palette.GUARD_CUFF_STEEL), dx, -0.04, 0.0))
	g.add_child(G.at(G.box(0.07, 0.010, 0.010, Palette.GUARD_CUFF_STEEL), 0.0, -0.01, 0.0))
	return g

# Handcuffs hanging off the belt at the left hip. The cuffing pose hides them while he holds a pair in his hand.
static func hip_cuffs(body: Node3D, v: Dictionary) -> Node3D:
	var g := cuffs()
	g.name = "hipCuffs"
	g.position = Vector3(-float(v.torso[0]) * 0.30, float(v.hipY) - 0.02, float(v.torso[2]) / 2.0 + 0.02)
	body.add_child(g)
	return g

# A leather holster on the right hip with the revolver's grip sticking up out of it.
static func holster(body: Node3D, v: Dictionary) -> void:
	var g := Node3D.new()
	g.position = Vector3(float(v.torso[0]) / 2.0 + 0.03, float(v.hipY) - 0.04, 0.03)
	g.add_child(G.box(0.05, 0.16, 0.09, Palette.GUARD_HOLSTER))
	g.add_child(G.at(G.box(0.026, 0.07, 0.04, Palette.GUARD_REVOLVER_GRIP), 0.0, 0.10, -0.01))
	body.add_child(g)
