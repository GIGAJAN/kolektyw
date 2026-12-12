# Paints OUR diffuse for the CC0 "PSX First Person Arms" model (godot/props/fp_arms/arms_rig.glb, see CREDITS.txt), on the pack's own UVs.
#   godot --headless --path godot -s res://tools/make_arms_texture.gd
# In : res://props/fp_arms/arms_01.png (the pack's bare hand-painted skin: its nails and finger creases are kept, graded dirty)
# Out: res://props/fp_arms/arms_grimy.png (512 px). UV layout (arms_uv.png): the hands are in the top 56 percent (back of the hand on the
#      left, palm on the right), the arm is the strip below it (u around, v from the wrist at the top to the shoulder at the bottom).
# Skin: darker, sun-tanned and grimy: soot smears, dirt in the creases and under the nails. Arm: tan wrist for a few cm, then a frayed cuff and
# a worn olive work-jacket sleeve (twill weave, faded brown patches, oil stains). Palette colours of docs/MOODBOARD.md. Seeded: same file every run.
extends SceneTree

const SRC := "res://props/fp_arms/arms_01.png"
const DST := "res://props/fp_arms/arms_grimy.png"
const STRIP_TOP := 290      # first row of the arm strip
const WRIST_ROWS := 40      # rows of bare skin at the wrist end of the strip before the cuff
const COAT := "#4a4f3f"
const COAT_DARK := "#3a3d36"
const CANVAS := "#7a7260"
const WOOD := "#5a4632"
const SOOT := "#2e2620"
const CREASE := "#5e4034"

var _rng := RandomNumberGenerator.new()

func _initialize() -> void:
	_rng.seed = 385
	var src := Image.load_from_file(ProjectSettings.globalize_path(SRC))
	if src == null:
		push_error("cannot read " + SRC)
		quit(1)
		return
	src.convert(Image.FORMAT_RGB8)
	var w := src.get_width()
	var h := src.get_height()
	var big := _noise(5)
	var mid := _noise(12)
	var fine := _noise(48)
	var out := Image.create(w, h, false, Image.FORMAT_RGB8)
	for y in h:
		for x in w:
			var u := float(x) / w
			var v := float(y) / h
			var c := src.get_pixel(x, y)
			# Grade the pack's skin: darker, browner, less pink.
			var lum := (c.r + c.g + c.b) / 3.0
			var skin := Color(c.r * 0.66, c.g * 0.60, c.b * 0.55).lerp(Color(lum, lum, lum) * 0.62, 0.18)
			# Soot smears and dirt blotches.
			var smear := clampf((float(mid.call(u * 1.4 + 0.2, v * 1.1)) - 0.58) * 3.0, 0.0, 0.6)
			skin = skin.lerp(Color(SOOT), smear)
			var dirt := clampf((float(big.call(u + 0.3, v * 1.6)) - 0.6) * 2.2, 0.0, 0.45)
			skin = skin.lerp(Color(CREASE), dirt)
			skin = skin.darkened((float(fine.call(u, v)) - 0.5) * 0.14)
			var px := skin
			if y >= STRIP_TOP:
				var t := float(y - STRIP_TOP - WRIST_ROWS) / float(h - STRIP_TOP - WRIST_ROWS)
				# Ragged cuff edge: the boundary wobbles with noise.
				var edge := WRIST_ROWS + (float(fine.call(u * 3.0, 0.3)) - 0.5) * 16.0
				var d := float(y - STRIP_TOP) - edge
				if d > 0.0:
					px = _sleeve_pixel(x, y, u, v, big, mid, fine)
					if d < 7.0:  # frayed threads along the cuff
						var hsh := float(((x * 73856093) ^ (y * 19349663)) & 1023) / 1023.0
						px = Color(CANVAS) if hsh < 0.5 else px.darkened(0.25)
				elif d > -6.0:
					px = px.lerp(Color(SOOT), 0.35)  # grimy wrist just above the cuff
			elif y < 40:
				# Dirt under the nails and on the fingertips (the top of the finger islands).
				var nail := clampf((40.0 - y) / 40.0, 0.0, 1.0) * float(fine.call(u * 2.0, v * 3.0))
				px = px.lerp(Color(SOOT), nail * 0.5)
			out.set_pixel(x, y, px)
	out.save_png(ProjectSettings.globalize_path(DST))
	print("ARMS TEXTURE OK: ", DST)
	quit(0)

func _sleeve_pixel(x: int, y: int, u: float, v: float, big: Callable, mid: Callable, fine: Callable) -> Color:
	var twill := 1.0 + (0.06 if ((x + y) % 4) < 2 else -0.06)
	var c := Color(COAT_DARK).lerp(Color(COAT), clampf(float(big.call(u, v)) * 1.5, 0.0, 1.0)) * twill
	c = c.lerp(Color(WOOD), clampf((float(big.call(u + 0.5, v * 0.8 + 0.2)) - 0.62) * 3.0, 0.0, 0.7))
	c = c.lerp(Color(SOOT), clampf((float(mid.call(u * 1.3, v * 1.9 + 0.5)) - 0.66) * 3.0, 0.0, 0.6))
	return c.darkened((float(fine.call(u, v)) - 0.5) * 0.12)

# Smooth value noise, `cells` cells across, wrapping.
func _noise(cells: int) -> Callable:
	var grid: Array[float] = []
	for i in cells * cells:
		grid.append(_rng.randf())
	return func(u: float, v: float) -> float:
		var fx: float = u * cells
		var fy: float = v * cells
		var x0: int = int(floor(fx)) % cells
		var y0: int = int(floor(fy)) % cells
		var x1: int = (x0 + 1) % cells
		var y1: int = (y0 + 1) % cells
		var tx: float = fx - floor(fx)
		var ty: float = fy - floor(fy)
		tx = tx * tx * (3.0 - 2.0 * tx)
		ty = ty * ty * (3.0 - 2.0 * ty)
		var a: float = lerpf(grid[y0 * cells + x0], grid[y0 * cells + x1], tx)
		var b: float = lerpf(grid[y1 * cells + x0], grid[y1 * cells + x1], tx)
		return lerpf(a, b, ty)
