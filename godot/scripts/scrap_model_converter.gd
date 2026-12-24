# The catalytic converter at the anvil (#865, looks #1050): whole it is the can you cut from under the car, dented, its welded seam
# blued by the heat, a stub of sawn pipe at each end; opened it is the two halves of the shell with the grey ceramic core knocked out
# in lumps and crumbs. Apart from scrap_model.gd so the anvil's own art can change without touching it. One mesh each, on the scrap
# sheet (scrap_art.gd CAT, CORE...). Metres; a thing stands on y = 0 at its own origin.
extends RefCounted

const M := preload("res://scripts/dismantle_model.gd")
const Worn := preload("res://scripts/worn_mesh.gd")
const Art := preload("res://scripts/scrap_art.gd")
const Model := preload("res://scripts/scrap_model.gd")

const ITEM := "catalytic_converter"
# (radius, x along the can) of the shell, as bag_sack_items.gd draws it: fat, pushed in in the middle, narrowing to the pipes.
const PROFILE := [[0.03, -0.17], [0.07, -0.14], [0.085, -0.1], [0.086, -0.04], [0.072, 0.01], [0.085, 0.06], [0.084, 0.11], [0.068, 0.14], [0.03, 0.17]]
const FLAT := 0.65
const ROUND := 7   # faces round half the shell

static func whole(parent: Node3D) -> Node3D:
	var n := M.node(parent)
	var w := Worn.new(512, 8650)
	w.at = Transform3D(Basis.from_scale(Vector3.ONE * 0.9), Vector3(0, 0.052, 0))
	for upper: bool in [false, true]:
		_shell(w, upper, 1.0, Art.CAT, 1.0)
	_seam(w, 0.0035, 1.0, Art.STEEL_B)
	_pipes(w)
	w.put(n, Model._skin("scrap"))
	return n

# The ones waiting to be broken open, two at most to be seen.
static func heap(parent: Node3D, count: int) -> Node3D:
	var n := M.node(parent)
	for i in mini(count, 2):
		var can := whole(n)
		can.scale = Vector3.ONE * 0.75
		can.position = Vector3(i * 0.05 - 0.02, 0.0, -i * 0.11)
		can.rotation.y = i * 0.4 - 0.15
	return n

static func opened(parent: Node3D) -> Node3D:
	var n := M.node(parent)
	var w := Worn.new(512, 8651)
	# the lower half stays on the face, its mouth up; the upper one is flung back, inside showing
	for half: Transform3D in [Transform3D(Basis.IDENTITY, Vector3(-0.02, 0.054, 0.015)), Transform3D(Basis.from_euler(Vector3(-0.7, 0.18, 0.0)), Vector3(0.0, 0.035, -0.13))]:
		w.at = half
		_shell(w, false, 1.0, Art.CAT, 1.0)
		_shell(w, false, 0.93, Art.CAT_IN, -1.0)
		_seam(w, 0.005, 0.965, Art.STEEL_B)
	w.at = Transform3D(Basis.IDENTITY, Vector3(-0.02, 0.054, 0.015))
	_pipes(w)
	w.wob = 0.007
	# a piece of the core still sits in its half; the others were knocked out towards you: broken lumps, the honeycomb on their ends
	for l: Array in [[Vector3(0.066, 0.036, 0.075), Vector3(-0.095, 0.034, 0.010), Vector3(0.05, 0.10, 0.10)], [Vector3(0.046, 0.030, 0.040), Vector3(0.052, 0.026, -0.004), Vector3(0.4, 0.7, 0.2)],
		[Vector3(0.042, 0.028, 0.034), Vector3(-0.150, 0.014, 0.080), Vector3(0.1, 0.5, 0.1)], [Vector3(0.056, 0.030, 0.036), Vector3(0.004, 0.015, 0.088), Vector3(-0.15, -0.6, 0.05)],
		[Vector3(0.034, 0.024, 0.030), Vector3(0.112, 0.012, 0.080), Vector3(0.0, 1.1, 0.2)], [Vector3(0.026, 0.018, 0.026), Vector3(-0.072, 0.009, 0.092), Vector3(0.3, 0.2, 0.0)],
		[Vector3(0.028, 0.020, 0.024), Vector3(-0.022, 0.022, 0.020), Vector3(-0.4, 0.3, 0.5)]]:
		w.box(l[0], l[1], {"left": Art.CORE_END, "right": Art.CORE_END, "front": Art.CORE_END, "all": Art.CORE}, l[2], 1000.0, 0.8)
	w.wob = 0.0025
	for i in 58:  # crumbs over the face, and the ones that went to the floor, thickest under the edge
		var at := Vector3(w.rng.randf_range(-0.2, 0.17), 0.003, w.rng.randf_range(0.02, 0.095))
		var s := w.rng.randf_range(0.004, 0.012)
		if i >= 32:
			var out := w.rng.randf()
			at = Vector3(w.rng.randfn(0.02, 0.13), -0.55 + 0.004, 0.19 + 0.17 * out * out)
			s = w.rng.randf_range(0.006, 0.020)
		w.box(Vector3(s * w.rng.randf_range(0.8, 1.7), s * 0.7, s), at, Art.CORE if i % 5 else Art.CORE_END, Vector3(0, w.rng.randf() * TAU, 0), 1000.0, 0.7)
	w.put(n, Model._skin("scrap"))
	return n

# Half the shell, split along the seam at y = 0; `side` 1 = seen from outside, -1 = from inside. Beaten: every knot a little off.
static func _shell(w: Worn, upper: bool, share: float, sheet: Rect2, side: float) -> void:
	var up := 1.0 if upper else -1.0
	var net := []
	for i in PROFILE.size():
		var row := []
		for k in ROUND + 1:
			var a := PI * k / ROUND
			var r := float(PROFILE[i][0]) * share * (1.0 + 0.055 * sin(i * 2.3 + k * 1.9 + up) * sin(a))
			if i == 3 and (k == 4 or k == 5):
				r *= 0.86  # where it met a kerb
			row.append(Vector3(PROFILE[i][1], up * sin(a) * r * FLAT, cos(a) * r))
		net.append(row)
	var step := sheet.size / Vector2(PROFILE.size() - 1, ROUND)
	for i in PROFILE.size() - 1:
		for k in ROUND:
			var a := PI * (k + 0.5) / ROUND
			var piece := Rect2(sheet.position + step * Vector2(i, k), step).grow(0.5)
			w.quad(net[i][k], net[i + 1][k], net[i + 1][k + 1], net[i][k + 1], piece, Vector3(0, up * sin(a), cos(a)) * side)

# The weld, or after the torch the rough cut edge, down both sides.
static func _seam(w: Worn, radius: float, share: float, sheet: Rect2) -> void:
	for s: float in [-1.0, 1.0]:
		var line := []
		for q: Array in PROFILE:
			line.append(Vector3(q[1], 0.0015 * sin(float(q[1]) * 90.0), s * float(q[0]) * share))
		w.tube(line, radius, sheet, 4)

# The pipe on both sides, sawn off by hand: a collar, a stub a little out of line, a dark mouth.
static func _pipes(w: Worn) -> void:
	for s: float in [-1.0, 1.0]:
		w.rod(Vector3(s * 0.150, 0, 0), Vector3(s * 0.172, 0, 0), 0.041, Art.STEEL_B, 9, Art.RUST, 0.036)
		w.rod(Vector3(s * 0.165, 0, 0), Vector3(s * 0.232, 0.006 * s, 0.007), 0.025, Art.RUST, 9, Art.DARK, 0.0275)
