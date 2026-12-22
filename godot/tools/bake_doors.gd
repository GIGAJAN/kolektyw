# Bakes the door leaves the player can open (depot 6): wood and steel. Re-runnable, deterministic.
#   godot --headless --path godot -s res://tools/bake_doors.gd
# Writes materials/doors/door_wood.png and door_steel.png; afterwards run `godot --headless --path godot --import`.
# Picture rule: left half = front face, right half = back face; in each half the hinge is on the LEFT, top = top of the leaf.
# The first EDGE px of each half are plain: the mesh samples them for the leaf's narrow edges. The handle is real geometry,
# so here is only the wear round it (1.0 m above the floor, 0.1 m from the free edge).
extends SceneTree

const Art := preload("res://scripts/title_stairwell_art.gd")
const DIR := "res://materials/doors/"
const PPM := 96.0
const W := 1.0
const H := 208.0 / 96.0
const EDGE := 4
const HAND := Vector2(0.9, H - 1.0)

func _initialize() -> void:
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(DIR))
	_save("door_wood", _wood(false), _wood(true), [Palette.WOOD_DARK, Palette.WOOD])
	_save("door_steel", _steel(false), _steel(true), [Palette.GUARD_GREEN_DARK, Palette.STEEL_DARK])
	print("BAKE_DOORS OK")
	quit()

func _save(file: String, front: Art.Sheet, back: Art.Sheet, edge: Array) -> void:
	var img := Image.create(front.w * 2, front.h, false, Image.FORMAT_RGB8)
	for k in 2:
		var s := front if k == 0 else back
		var n := s.noise(0.3, 90)
		for y in s.h:
			# Same tone across the strip, slow change up and down: plain, but not dead flat
			var e: Color = (edge[0] as Color).lerp(edge[1], snappedf(n[y * s.w], 0.2) * 0.6)
			for x in s.w:
				img.set_pixel(k * s.w + x, y, e if x < EDGE else s.p[y * s.w + x])
	img.save_png(ProjectSettings.globalize_path(DIR + file + ".png"))

# Wood grain along the board: long thin streaks of a darker and a lighter tone in a rectangle (metres).
func _grain_in(s: Art.Sheet, r: Rect2, upright: bool, off: int, a: float) -> void:
	var n := s.noise(0.3, off, Vector2(0.07, 2.2) if upright else Vector2(2.2, 0.07), 3)
	for y in range(int(r.position.y * PPM), int(r.end.y * PPM)):
		for x in range(int(r.position.x * PPM), int(r.end.x * PPM)):
			var v := n[clampi(y, 0, s.h - 1) * s.w + clampi(x, 0, s.w - 1)]
			if v > 0.6:
				s.mix(x, y, Palette.WOOD_DARK, a)
			elif v < 0.38:
				s.mix(x, y, Palette.VARNISH, a * 0.8)

# Grease and polish of thousands of hands round the handle, reaching along the free edge where the door is pushed.
func _hands(s: Art.Sheet, grease: Color, bare: Color, n: int) -> void:
	s.wash(grease, 0.75, func(x: float, y: float) -> float:
		return 1.15 - Vector2((x * W - HAND.x) / 0.2, (y * H - HAND.y + 0.03) / 0.36).length())
	# Rubbed bare in the middle of it: hard dithered pixels, taller than wide
	s.wash(bare, 0.5, func(x: float, y: float) -> float:
		return 0.75 - Vector2((x * W - HAND.x - 0.03) / 0.1, (y * H - HAND.y) / 0.2).length())
	for i in n:  # rings, keys and nails
		var o := HAND + Vector2(s.rng.randf_range(-0.16, 0.04), s.rng.randfn(0.06, 0.09))
		s.line(o, o + Vector2(s.rng.randf_range(0.01, 0.05), s.rng.randf_range(-0.012, 0.012)), 0.0, bare, 0.5)

# A split along the grain: it runs straight down and steps aside a pixel now and then.
func _split(s: Art.Sheet, xm: float, ym: float, len_m: float) -> void:
	var x := int(xm * PPM)
	for y in range(int(ym * PPM), int((ym + len_m) * PPM)):
		if s.rng.randf() < 0.07:
			x += 1 if s.rng.randf() < 0.5 else -1
		s.mix(x, y, Palette.FOG_CELLAR, 0.85)
		s.mix(x + 1, y, Palette.VARNISH_LIGHT, 0.3)

# Paint gone down to the wood: the bare places get the grain back, grey where the wet stands.
func _bare_wood(s: Art.Sheet, sites: Array) -> void:
	var before := s.p.duplicate()
	var dry := Palette.VARNISH_LIGHT.lerp(Palette.CONCRETE_DARK, 0.3)
	s.worn(sites, [Palette.VARNISH, dry, Palette.VARNISH_LIGHT.lerp(Palette.CONCRETE_DARK, 0.6)], 0.0, H, 60, 3)
	var n := s.noise(0.2, 61, Vector2(0.07, 2.4), 3)
	for i in s.p.size():
		if s.p[i] != before[i]:
			if n[i] > 0.55:
				s.mix(i % s.w, i / s.w, Palette.WOOD_DARK, 0.6)
			elif n[i] < 0.4:
				s.mix(i % s.w, i / s.w, Palette.STRAW, 0.35)

func _wood(back: bool) -> Art.Sheet:
	var s := Art.Sheet.new(W, H, PPM, 7302 if back else 7301)
	var coat := Palette.WOOD.lerp(Palette.VARNISH, 0.2)
	s.base([Palette.WOOD, coat, Palette.WOOD.lerp(Palette.WOOD_DARK, 0.35)], 0.5)
	# Frame of stiles and rails round three sunk panels: tall, narrow lock panel, square kick panel
	var panels: Array[Rect2] = [Rect2(0.15, 0.14, 0.7, 0.8), Rect2(0.15, 1.05, 0.7, 0.22), Rect2(0.15, 1.39, 0.7, 0.57)]
	_grain_in(s, Rect2(0, 0, W, H), true, 4, 0.4)
	for y: Vector2 in [Vector2(0.0, 0.14), Vector2(0.94, 0.11), Vector2(1.27, 0.12), Vector2(1.96, 0.21)]:
		var r := Rect2(0.13, y.x, 0.74, y.y)
		s.rect(r.position.x, r.position.y, r.size.x, r.size.y, coat, 0.6)
		_grain_in(s, r, false, 5 + int(y.x * 10.0), 0.4)
		for jx: float in [0.13, 0.86]:  # joints of rail and stile, opened up by drying
			s.rect(jx, y.x, 0.011, y.y, Palette.PANEL_DARK, 0.7)
	for i in panels.size():
		var r := panels[i]
		s.rect(r.position.x, r.position.y, r.size.x, r.size.y, [Palette.WOOD_DARK, Palette.VARNISH, Palette.WOOD_DARK][i], 0.3)
		s.lip(r.position.x, r.position.y, r.size.x, r.size.y, Palette.VARNISH_LIGHT, Palette.FOG_CELLAR, 0.9, false)
		s.lip(r.position.x + 0.011, r.position.y + 0.011, r.size.x - 0.022, r.size.y - 0.022, Palette.VARNISH_LIGHT, Palette.PANEL_DARK, 0.6, false)
		s.lip(r.position.x + 0.05, r.position.y + 0.05, r.size.x - 0.1, r.size.y - 0.1, Palette.VARNISH_LIGHT, Palette.PANEL_DARK, 0.45)
		s.rect(r.position.x + 0.011, r.position.y + 0.02, r.size.x - 0.022, 0.03, Palette.FOG_CELLAR, 0.3)  # shadow of the rail
	# Oil paint gone to bare grey-yellow wood: kicked bottom, pushing hand, one place on the hinge side
	if back:
		_bare_wood(s, [[0.72, 2.0, 0.5, 0.34, 0.95], [0.97, 1.12, 0.12, 0.42, 0.85], [0.2, 0.55, 0.12, 0.45, 0.6], [0.1, 1.5, 0.1, 0.4, 0.6]])
	else:
		_bare_wood(s, [[0.3, 2.02, 0.55, 0.36, 1.0], [0.95, 1.2, 0.13, 0.36, 0.95], [0.95, 0.1, 0.12, 0.3, 0.75], [0.62, 1.62, 0.3, 0.2, 0.6]])
	_hands(s, Palette.PANEL_DARK, Palette.VARNISH_LIGHT, 8 if back else 14)
	if back:
		# A board somebody nailed over the split bottom panel
		s.rect(0.09, 1.62, 0.83, 0.19, Palette.FLOORBOARDS)
		_grain_in(s, Rect2(0.09, 1.62, 0.83, 0.19), false, 31, 0.6)
		s.lip(0.09, 1.62, 0.83, 0.19, Palette.STRAW, Palette.FOG_CELLAR, 0.8)
		s.rect(0.1, 1.81, 0.83, 0.015, Palette.FOG_CELLAR, 0.7)
		for q: Vector2 in [Vector2(0.13, 1.66), Vector2(0.14, 1.77), Vector2(0.87, 1.65), Vector2(0.88, 1.76), Vector2(0.5, 1.7)]:
			s.run(q.x, q.y, 0.07, 0.012, Palette.RUST, 0.8)
			s.disc(q.x, q.y, 0.007, Palette.STEEL_DARK)
		_split(s, 0.42, 1.46, 0.16)
		_split(s, 0.61, 0.32, 0.6)
	else:
		# Thick paint that ran before it dried
		for q: Vector3 in [Vector3(0.36, 0.95, 0.075), Vector3(0.395, 0.95, 0.045), Vector3(0.3, 0.19, 0.3), Vector3(0.7, 0.19, 0.12)]:
			s.run(q.x + 0.011, q.y, q.z, 0.011, Palette.FOG_CELLAR, 0.6)
			s.line(Vector2(q.x, q.y), Vector2(q.x, q.y + q.z), 0.0, Palette.VARNISH_LIGHT, 0.75)
			s.disc(q.x, q.y + q.z, 0.012, Palette.VARNISH_LIGHT, 0.8)
		s.scratches(0.1, 1.4, 0.75, 0.5, 14, Palette.STRAW, 0.55, 0.14)
		_split(s, 0.63, 1.42, 0.5)
	# Water drawn up from the floor: a dark ragged tide with a paler salt line on top
	var tide := s.noise(0.5, 70, Vector2.ONE, 5)
	for x in s.w:
		var top := H - (0.12 if back else 0.2) - tide[40 * s.w + x] * (0.2 if back else 0.24) - s.rng.randf() * 0.02
		var y0 := int(top * PPM)
		for y in range(y0, s.h):
			s.mix(x, y, Palette.MUD, 0.38 + 0.4 * float(y - y0) / (s.h - y0))
		s.mix(x, y0, Palette.WALLPAPER_DARK, 0.45)
	for i in 26:  # boots
		var o := Vector2(s.rng.randf_range(0.25, 0.95), s.rng.randf_range(1.85, 2.13))
		s.line(o, o + Vector2(s.rng.randf_range(0.03, 0.1), s.rng.randf_range(-0.02, 0.02)), 0.0, Palette.COAL if i % 3 else Palette.STRAW, 0.6)
	s.wash(Palette.SOOT, 0.4, func(_x: float, y: float) -> float: return 1.0 - y * 7.0)
	s.edge_wear(Palette.STRAW, 0.5, 0.02, 51)
	s.grain(0.05)
	return s

func _steel(back: bool) -> Art.Sheet:
	var s := Art.Sheet.new(W, H, PPM, 7304 if back else 7303)
	var green := Palette.GUARD_GREEN
	s.base([green, green.lerp(Palette.PAINT_GREEN_FADED, 0.16), green.lerp(Palette.GUARD_GREEN_DARK, 0.7)], 0.6)
	# Faded where the light falls on the upper half
	s.wash(Palette.PAINT_GREEN_FADED, 0.3, func(x: float, y: float) -> float: return 1.0 - Vector2(x - (0.35 if back else 0.6), (y - 0.3) * 2.0).length() * 1.6)
	var hi := Palette.PAINT_GREEN_FADED
	var lo := Palette.FOG_CELLAR
	if back:
		# The inside: a welded frame of angle iron with three ribs and a diagonal, the sheet lies deeper
		s.rect(0.09, 0.09, W - 0.18, H - 0.18, Palette.STEEL_DARK, 0.4)
		s.line(Vector2(0.12, 1.4), Vector2(0.88, 0.82), 0.034, lo, 0.75, 0.0, 0.0)
		s.line(Vector2(0.12, 1.385), Vector2(0.88, 0.805), 0.028, green, 1.0, 0.0, 0.0)
		s.line(Vector2(0.12, 1.36), Vector2(0.88, 0.78), 0.0, hi, 0.7)
		for y: float in [0.72, 1.42]:
			s.rect(0.09, y + 0.07, W - 0.18, 0.025, lo, 0.6)
			s.rect(0.09, y, W - 0.18, 0.07, green)
			s.rect(0.09, y, W - 0.18, 0.011, hi, 0.8)
		s.lip(0.09, 0.09, W - 0.18, H - 0.18, hi, lo, 0.9, false)
		s.rect(0.1, 0.1, W - 0.2, 0.03, lo, 0.5)
		for q: Vector2 in [Vector2(0.09, 0.755), Vector2(0.91, 0.755), Vector2(0.09, 1.455), Vector2(0.91, 1.455), Vector2(0.14, 1.36), Vector2(0.86, 0.84)]:
			for i in 7:  # lumpy weld beads, burnt and rusting
				s.disc(q.x + s.rng.randf_range(-0.012, 0.012), q.y - 0.035 + i * 0.012, 0.009, Palette.RUST if i % 2 else Palette.STEEL_DARK, 0.9)
	else:
		# The outside: folded rim, two long pressed swages across, a welded lock plate behind the handle
		s.lip(0.05, 0.05, W - 0.1, H - 0.1, hi, lo, 0.75, false)
		s.lip(0.075, 0.075, W - 0.15, H - 0.15, hi, lo, 0.7)
		for y: float in [0.56, 1.62]:
			s.rect(0.15, y, 0.7, 0.05, green.lerp(hi, 0.25))
			s.lip(0.15, y, 0.7, 0.05, hi, lo, 0.95)
			s.rect(0.16, y + 0.05, 0.7, 0.012, lo, 0.45)
		s.rect(0.76, 0.96, 0.16, 0.42, Palette.GUARD_GREEN_DARK)
		s.lip(0.76, 0.96, 0.16, 0.42, hi, lo, 0.8)
	# Paint chipped to primer and rust: slammed free edge, bottom, corners. The big sheets follow the edges
	var under := [Palette.RUST_BRIGHT.lerp(Palette.RUST, 0.6), Palette.RUST, Palette.RUST.lerp(Palette.STEEL_DARK, 0.5)]
	if back:
		s.worn([[0.3, 2.14, 0.7, 0.2, 1.1], [1.0, 1.75, 0.13, 0.5, 1.0], [0.03, 0.04, 0.3, 0.12, 0.8], [0.6, 1.45, 0.35, 0.06, 0.6]], under, 0.0, H, 60, 3)
	else:
		s.worn([[0.65, 2.14, 0.75, 0.3, 1.1], [1.0, 1.1, 0.12, 0.6, 1.0], [0.99, 0.02, 0.45, 0.1, 0.85], [0.07, 1.3, 0.09, 0.4, 0.65]], under, 0.0, H, 60, 3)
	# A few knocks through the paint, each with its own short rust tear
	for i in 7:
		var o := Vector2(s.rng.randf_range(0.2, 0.75), s.rng.randf_range(0.65, 1.55))
		s.run(o.x, o.y, s.rng.randf_range(0.04, 0.16), 0.011, Palette.RUST, 0.6)
		s.disc(o.x, o.y, s.rng.randf_range(0.01, 0.022), Palette.RUST, 0.95, 0.6)
	# Hinges weep rust down the hinge side; seams and swages a little
	for y: float in [0.27, 1.08, 1.87]:
		var l := s.rng.randf_range(0.3, 0.5)
		s.disc(0.05, y, 0.045, Palette.RUST, 0.75, 0.5)
		s.run(0.06, y, l, 0.045, Palette.RUST, 0.75)
		s.run(0.075, y + 0.02, l * 0.7, 0.018, Palette.RUST_BRIGHT, 0.7)
		s.run(0.12, y + 0.03, l * 0.5, 0.012, Palette.RUST, 0.6)
	var seams: Array = [[0.77, 0.27], [1.49, 0.3]] if back else [[0.61, 0.38], [1.67, 0.25]]
	for q: Array in seams:
		for i in 5:
			s.run(s.rng.randf_range(0.18, 0.84), q[0], s.rng.randf_range(0.08, q[1]), 0.012, Palette.RUST_BRIGHT if i % 2 else Palette.RUST, 0.65)
	# Dents: a dark hollow with a lit lower lip
	var dents: Array = [Vector3(0.3, 1.9, 0.05)] if back else [Vector3(0.44, 1.86, 0.075), Vector3(0.62, 1.93, 0.045), Vector3(0.28, 0.86, 0.04)]
	for d: Vector3 in dents:
		s.disc(d.x, d.y, d.z, lo, 0.3, 0.15)
		s.disc(d.x + 0.008, d.y + d.z * 0.35, d.z * 0.75, hi, 0.22, 0.2)
	_hands(s, Palette.STEEL_DARK, Palette.FENCE_GREY, 10 if back else 16)
	s.scratches(0.15, 1.7, 0.75, 0.4, 14, Palette.ALUMINIUM, 0.3, 0.09)
	s.scratches(0.6, 0.9, 0.36, 0.5, 6, Palette.CONCRETE, 0.35, 0.08)
	s.dirt(Palette.MUD, 0.6, 0.16, 44, 0.5, func(_x: float, y: float) -> float: return clampf((y - 0.72) * 3.0, 0.0, 0.85))
	s.edge_wear(Palette.RUST, 0.85, 0.028, 51)
	s.grain(0.05)
	return s
