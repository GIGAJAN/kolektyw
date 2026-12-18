# The guard's headgear (#534), ported 1:1 from buildCap() and buildUshanka() in src/raid/guardModel.js.
class_name GuardHats
extends RefCounted

const G := preload("res://scripts/npc/guard_gfx.gd")

# Late-Soviet railway cap, the 1980s pattern: a LOW crown with a slight saddle, black band, black lacquered
# peak pointing down, gilt chin cord, the railway wings on the crown and an oval cockade. Nothing tall or
# flared: that read as a toy soldier (moodboard, "What we avoid").
static func cap(v: Dictionary) -> Node3D:
	var hat := Node3D.new()
	var R: float = v.capR

	var crown := G.at(G.cyl(R * 1.17, R * 1.0, 0.085, v.capCrown, 14), 0.0, 0.030, -0.006)
	crown.rotation.x = -0.07   # front lifted a little: the saddle
	hat.add_child(crown)
	var top := G.at(G.cyl(R * 1.17, R * 1.17, 0.010, v.capTop, 14), 0.0, 0.074, -0.004)
	top.rotation.x = -0.07
	hat.add_child(top)

	hat.add_child(G.at(G.cyl(R * 1.02, R * 1.02, 0.046, Palette.GUARD_CAP_BAND, 14), 0.0, -0.022, 0.0))

	var peak := G.at(G.cyl(R * 1.05, R * 1.05, 0.014, Palette.GUARD_CAP_PEAK, 14), 0.0, -0.052, R * 0.50)
	peak.scale.z = 0.62
	peak.rotation.x = 0.30   # pulled down over the eyes
	hat.add_child(peak)

	# Gilt chin cord across the band, the one bit of shine left on him.
	var cord := G.cyl(0.006, 0.006, R * 1.6, Palette.GUARD_BRASS, 5)
	cord.rotation.z = PI / 2.0
	hat.add_child(G.at(cord, 0.0, -0.036, R * 0.99))
	for s in [-1.0, 1.0]:
		hat.add_child(G.at(G.box(0.016, 0.016, 0.008, Palette.GUARD_BRASS), s * R * 0.80, -0.036, R * 0.74))

	# Oval cockade on the band: brass rim, green centre.
	var rim := G.cyl(0.022, 0.022, 0.008, Palette.GUARD_BRASS, 8)
	rim.rotation.x = PI / 2.0
	rim.scale = Vector3(1.0, 1.0, 1.25)
	hat.add_child(G.at(rim, 0.0, -0.012, R * 1.03))
	var centre := G.cyl(0.013, 0.013, 0.010, Palette.GUARD_COCKADE, 8)
	centre.rotation.x = PI / 2.0
	hat.add_child(G.at(centre, 0.0, -0.012, R * 1.04))
	# The railway wings on the front of the crown.
	for s in [-1.0, 1.0]:
		var wing := G.at(G.box(0.040, 0.010, 0.004, Palette.GUARD_BRASS), s * 0.022, 0.040, R * 1.08)
		wing.rotation.z = s * 0.25
		hat.add_child(wing)
	return hat

# A fur ushanka, flaps tied up on top: the winter night-shift hat of every watchman from 1975 to 2005.
# Fake fur, a dark leatherette crown and a small cockade pinned on the front.
static func ushanka(v: Dictionary) -> Node3D:
	var hat := Node3D.new()
	var R: float = v.headR
	var sy: float = v.headStretch

	hat.add_child(G.at(G.cyl(R * 1.12, R * 1.16, 0.13, Palette.GUARD_HAT_TOP, 12), 0.0, R * sy * 0.66, -R * 0.02))

	# Turned-up fur front, a little lopsided.
	var front := G.at(G.box(R * 2.45, 0.110, 0.075, Palette.GUARD_FUR), 0.0, R * sy * 0.50, R * 1.00)
	front.rotation.x = -0.22
	front.rotation.z = 0.04
	hat.add_child(front)
	# Ear flaps folded up along the sides, and the back flap.
	for s in [-1.0, 1.0]:
		var flap := G.at(G.box(0.070, 0.125, R * 1.95, Palette.GUARD_FUR), s * R * 1.16, R * sy * 0.55, -R * 0.05)
		flap.rotation.z = s * 0.10
		hat.add_child(flap)
	hat.add_child(G.at(G.box(R * 2.30, 0.120, 0.070, Palette.GUARD_FUR), 0.0, R * sy * 0.52, -R * 1.08))
	# The tie strings, knotted on top where the flaps meet.
	hat.add_child(G.at(G.box(R * 1.5, 0.008, 0.012, Palette.GUARD_FUR_DARK), 0.0, R * sy * 0.66 + 0.067, -R * 0.02))
	hat.add_child(G.at(G.box(0.024, 0.018, 0.024, Palette.GUARD_FUR_DARK), 0.0, R * sy * 0.66 + 0.074, -R * 0.02))

	# Small cockade on the fur front.
	var badge := G.cyl(0.016, 0.016, 0.008, Palette.GUARD_BRASS, 8)
	badge.rotation.x = PI / 2.0 - 0.22
	hat.add_child(G.at(badge, 0.0, R * sy * 0.52, R * 1.09))
	var dot := G.cyl(0.009, 0.009, 0.010, Palette.GUARD_COCKADE, 8)
	dot.rotation.x = PI / 2.0 - 0.22
	hat.add_child(G.at(dot, 0.0, R * sy * 0.52, R * 1.10))
	return hat
