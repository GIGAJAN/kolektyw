# Bakes the typewriter font (#670) into materials/ui/typewriter_*.png. Re-runnable, deterministic.
#   godot --headless --path godot -s res://tools/bake_pixel_font.gd
# afterwards run `godot --headless --path godot --import`, then test/pixel_font.gd.
# A specimen picture of every letter (needs a real window, NOT --headless):
#   godot --path godot -s res://tools/bake_pixel_font.gd -- specimen out.png
extends SceneTree

const PixelFont := preload("res://scripts/pixel_font.gd")
const Art := preload("res://scripts/pixel_font_art.gd")
const SAMPLES := ["Zażółć gęślą jaźń 0123456789", "ПОДВАЛ КЛЮЧИ ЖИЛЬЦЫ"]
const WIDE := 26   # letters of the heading in one row

var _vp: SubViewport
var _frames := 0

func _initialize() -> void:
	root.get_node("Places").autostart = false
	var a := OS.get_cmdline_user_args()
	if a.size() == 2 and a[0] == "specimen":
		_specimen()
		return
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(PixelFont.DIR))
	Art.paint(1).save_png(ProjectSettings.globalize_path(PixelFont.DIR + "typewriter_body.png"))
	Art.paint(2).save_png(ProjectSettings.globalize_path(PixelFont.DIR + "typewriter_heading.png"))
	print("BAKE_PIXEL_FONT OK")
	quit()

func _specimen() -> void:
	_vp = SubViewport.new()
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	var bg := ColorRect.new()
	bg.color = Palette.NEAR_BLACK
	_vp.add_child(bg)
	var y := 8
	for f: FontFile in [PixelFont.heading(), PixelFont.body()]:
		var n := WIDE if f == PixelFont.heading() else WIDE * 2
		var lines := SAMPLES.duplicate()
		for i in range(1, PixelFont.ORDER.length(), n):
			lines.append(PixelFont.ORDER.substr(i, n))
		for t: String in lines:
			var l := Label.new()
			l.text = t
			l.add_theme_font_override("font", f)
			l.add_theme_font_size_override("font_size", PixelFont.size_of(f, 1))
			l.add_theme_color_override("font_color", Palette.TEXT_PAPER)
			l.position = Vector2(8, y)
			_vp.add_child(l)
			y += f.fixed_size + 4
		y += 12
	_vp.size = Vector2i(WIDE * PixelFont.ADVANCE * 2 + 60, y)
	bg.size = _vp.size
	root.add_child(_vp)

func _process(_d: float) -> bool:
	_frames += 1
	if _vp != null and _frames == 20:
		var img := _vp.get_texture().get_image()
		img.resize(img.get_width() * 2, img.get_height() * 2, Image.INTERPOLATE_NEAREST)
		img.save_png(OS.get_cmdline_user_args()[1])
		print("SPECIMEN saved")
		quit()
	return false
