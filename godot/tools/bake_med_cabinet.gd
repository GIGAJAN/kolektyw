# Paints the sheet of the depot 6 first-aid cabinet (#789): the whole object in one picture, two looks (two cabinets).
#   godot --headless --path godot -s res://tools/bake_med_cabinet.gd ; then --import
# Hard pixels, only palette colours, nothing mixed. The places of the faces: MED in depot6_office_parts.gd. Seeded: same picture every time.
extends SceneTree

const Parts := preload("res://scripts/depot6/depot6_office_parts.gd")
const OUT := "res://materials/depot6_props/med_cabinet.png"

var _img: Image
var _rng := RandomNumberGenerator.new()
var _n := FastNoiseLite.new()
var _o: Vector2i  # corner of the face being painted
var _s: Vector2i  # its size in pixels

func _initialize() -> void:
	_img = Image.create_empty(int(Parts.MED_SHEET.x), int(Parts.MED_SHEET.y), false, Image.FORMAT_RGB8)
	_img.fill(Palette.SILICATE_DARK)
	_n.noise_type = FastNoiseLite.TYPE_SIMPLEX_SMOOTH
	for look in 2:
		for part: String in Parts.MED:
			var m: Array = Parts.MED[part]
			_o = Vector2i(int(m[0]), int(m[1]) + look * int(Parts.MED_LOOK_Y))
			_s = Vector2i(ceili(float(m[2]) * Parts.MED_PX), ceili(float(m[3]) * Parts.MED_PX))
			_rng.seed = hash("med789|%s|%d" % [part, look])
			_n.seed = _rng.randi() & 0xffff
			_face(part, look)
	_img.save_png(ProjectSettings.globalize_path(OUT))
	var seen := {}
	for y in _img.get_height():
		for x in _img.get_width():
			seen[_img.get_pixel(x, y).to_html(false)] = true
	print("BAKE_MED_CABINET OK: %d colours" % seen.size())
	quit()

func _put(x: int, y: int, c: Color) -> void:
	if x >= 0 and y >= 0 and x < _s.x and y < _s.y:
		_img.set_pixel(_o.x + x, _o.y + y, c)

# Noise 0..1, `size` = about how many pixels a blotch is wide.
func _noise(x: float, y: float, size: float, off: float) -> float:
	_n.frequency = 1.0
	return clampf(0.5 + 0.6 * _n.get_noise_2d(x / size + off * 31.7, y / size + off * 17.3), 0.0, 1.0)

func _face(part: String, look: int) -> void:
	if part == "steel" or part == "glass":
		for y in _s.y:
			for x in _s.x:
				var q := _noise(x, y, 5.0, 1.0) + _rng.randf_range(-0.12, 0.12)
				if part == "steel":
					_put(x, y, Palette.STEEL_DARK if q < 0.38 else (Palette.RUST if q < 0.68 else (Palette.RUST_BRIGHT if q < 0.8 else Palette.DIRT)))
				else:
					_put(x, y, Palette.GLASS_DIRTY if q < 0.6 else (Palette.CONCRETE_DARK if q < 0.8 else Palette.GLASS_BLOCK))
		return
	var inside := part in ["back", "inL", "inR", "roof", "shelf", "doorBack"]
	_enamel(inside, part in ["shelf", "top", "under", "roof"])
	if part == "door":
		_cross(look)
	if part == "back":
		_old_shelf()
	_edges(part, inside)
	var chips := {"door": 8, "back": 5, "shelf": 5, "sideL": 4, "sideR": 4, "doorBack": 4}
	for i in int(chips.get(part, 2)):
		_chip(Vector2(_rng.randf() * _s.x, _rng.randf() * _s.y), _rng.randf_range(0.8, 3.0), part != "shelf" and part != "top")
	match part:
		"door":  # the big knocks: by the hinge that tore off, round the pull, and the lower corner the door drags on
			_chip(Vector2(3, 12 + look * 3), 5.0, true)
			_chip(Vector2(_s.x - 5, 38), 4.0, true)
			_chip(Vector2(_s.x - 4, _s.y - 5), 5.0, false)
			_chip(Vector2(2, _s.y - 22), 3.0, true)
			_chip(Vector2(12 + look * 48, 49), 3.6 - look, true)
			for sc in [Vector2(6, 5), Vector2(_s.x - 7, 5)]:
				_screw(sc)
		"back":
			_screw(Vector2(14, 10))
			_screw(Vector2(_s.x - 15, 11))
		"sideL", "sideR":
			_chip(Vector2(_s.x * 0.5, _s.y - 3), 4.5, false)

# Old enamel: off-white gone yellow and grey, dirt thickening downwards and in the lower corners.
func _enamel(inside: bool, flat: bool) -> void:
	for y in _s.y:
		for x in _s.x:
			var big := _noise(x, y * 0.7, 26.0, 1.0)
			var fine := _noise(x, y, 5.0, 2.0)
			var j := _rng.randf_range(-0.05, 0.05)
			var q := big * 0.65 + fine * 0.35 + j
			var c := Palette.SILICATE_DARK  # greys of this depth, not whitewash: the torch burns a paler one out to pure white
			if q < 0.38:
				c = Palette.CONCRETE_DARK
			elif q > 0.72:
				c = Palette.WHITEWASH_DARK
			elif q > 0.56:
				c = Palette.SILICATE
			if _noise(x, y * 0.5, 20.0, 3.0) + j * 1.6 > 0.6:  # yellowed fields
				c = Palette.WALLPAPER if q > 0.56 else Palette.WALLPAPER_DARK
			var down := float(y) / _s.y
			var side := absf(float(x) / _s.x - 0.5) * 2.0
			var g := (0.35 if flat else smoothstep(0.5, 1.0, down) * 0.62 + smoothstep(0.55, 1.0, down) * side * side * 0.35)
			if inside:
				g += 0.22
			g += (_noise(x, y, 9.0, 4.0) - 0.5) * 0.75 + (fine - 0.5) * 0.3 + j * 1.5
			if g > 0.66:
				c = Palette.GUARD_STUBBLE
			elif g > 0.52:
				c = Palette.DIRT
			elif g > 0.4:
				c = Palette.WOOD
			elif g > 0.32:
				c = Palette.CONCRETE_DARK
			_put(x, y, c)

# Painted by hand with a wide brush: crooked, off the middle, thin where the brush ran dry and where hands wiped it.
func _cross(look: int) -> void:
	var mid := Vector2(35.0 if look == 0 else 41.0, 26.0 if look == 0 else 28.0)
	var turn := deg_to_rad(-4.0 if look == 0 else 5.5)
	for y in range(4, 53):
		for x in _s.x:
			var p := (Vector2(x, y) - mid).rotated(turn)
			var wob := (_noise(x, y, 4.0, 5.0) - 0.5) * 2.0
			var up := absf(p.x + sin(p.y * 0.2) * 0.8) < 5.6 + wob and p.y > -17.5 + wob and p.y < 16.0 + wob * 1.5
			var bar := absf(p.y - 0.8 + p.x * 0.03) < 5.4 + wob and p.x > -16.0 + wob and p.x < 17.5 + wob
			if not (up or bar):
				continue
			var along := p.y if up and not bar else p.x  # brush hairs run along the stroke
			var across := p.x if up and not bar else p.y
			var worn := _noise(along, across * 5.0, 14.0, 6.0) * 0.45 + _noise(x, y, 9.0, 7.0) * 0.55 + _rng.randf_range(-0.06, 0.06)
			if worn > 0.6:
				continue
			_put(x, y, Palette.OXIDE_RED if worn > 0.5 else (Palette.GUARD_RIBBON if worn > 0.3 else Palette.EYE_VEIN_DARK))

func _old_shelf() -> void:  # where the upper shelf was torn out: a rusty line, clean enamel above it
	for x in range(3, _s.x - 3):
		var y := 40 + int(_noise(x, 0, 12.0, 8.0) * 2.0)
		if _noise(x, 3, 4.0, 9.0) < 0.62:
			_put(x, y, Palette.RUST)
			_put(x, y + 1, Palette.GUARD_STUBBLE)
		if x % 23 == 9:
			_run(x, y + 2, 14)

# Enamel gone along the edges: in patches, wider at the corners, never a drawn frame.
func _edges(part: String, inside: bool) -> void:
	for y in _s.y:
		for x in _s.x:
			var ex := mini(x, _s.x - 1 - x)
			var ey := mini(y, _s.y - 1 - y)
			var e := minf(ex, ey) + 0.25 * minf(maxf(ex, ey), 14.0)
			var lim := (_noise(x, y, 8.0, 10.0) - 0.42) * (9.0 if inside else 15.0) + _rng.randf_range(-0.5, 0.5)
			if e < lim - 1.6:
				_put(x, y, Palette.STEEL_DARK if _noise(x, y, 4.0, 11.0) < 0.5 else Palette.RUST)
			elif e < lim:
				_put(x, y, Palette.RUST if _rng.randf() < 0.6 else Palette.RUST_BRIGHT)
			elif e < lim + 0.9:
				_put(x, y, Palette.WALLPAPER_DARK)
	if part == "door":  # and round the empty pane
		for x in range(6, _s.x - 6):
			var up := int(_noise(x, 50, 6.0, 12.0) * 5.0 - 1.2)
			for k in up:
				_put(x, 53 - k, Palette.RUST if k < up - 1 else Palette.RUST_BRIGHT)

# Struck enamel: bare dark steel, a ring of rust, and what the rain and the damp washed out of it.
func _chip(at: Vector2, r: float, runs: bool) -> void:
	var sq := _rng.randf_range(0.7, 1.3)
	for y in range(int(at.y - r * 2.0), int(at.y + r * 2.0) + 1):
		for x in range(int(at.x - r * 2.0), int(at.x + r * 2.0) + 1):
			var q := Vector2((x - at.x) * sq, y - at.y).length() + (_noise(x, y, 2.6, 13.0) - 0.5) * r * 1.3
			if q < r * 0.55:
				_put(x, y, Palette.STEEL_DARK)
			elif q < r:
				_put(x, y, Palette.RUST)
			elif q < r + 0.7:
				_put(x, y, Palette.RUST_BRIGHT)
	if runs:
		for k in maxi(1, int(r * 0.8)):
			_run(int(at.x + _rng.randf_range(-r, r) * 0.7), int(at.y + r * 0.7), int(r * _rng.randf_range(4.0, 9.0)))

func _run(x: int, y: int, length: int) -> void:
	for k in length:
		var f := float(k) / length
		if _rng.randf() < f * f * 0.8:
			continue
		_put(x, y + k, Palette.RUST if f < 0.3 else (Palette.RUST_BRIGHT if f < 0.62 else Palette.WALLPAPER_DARK))
		if f < 0.35 and _rng.randf() < 0.5:
			_put(x + 1, y + k, Palette.RUST_BRIGHT)
		if _rng.randf() < 0.04:
			x += 1

func _screw(at: Vector2) -> void:
	_chip(at, 1.7, false)
	_put(int(at.x), int(at.y), Palette.FENCE_GREY)
	_put(int(at.x) + 1, int(at.y), Palette.SOOT)
	_run(int(at.x), int(at.y) + 2, _rng.randi_range(12, 24))
