# The words at the bottom of the picture when you stand at a thing (#680): a heading, details, a line of keys, in the game's own
# font. Drawn in a small see-through picture as coarse as the 3D one (retro_pass.gd), so letters and world share their pixels.
extends CanvasLayer

const GameData := preload("res://scripts/game_data.gd")
const PixelFont := preload("res://scripts/pixel_font.gd")
const WorldInk := preload("res://scripts/world_ink.gd")
const RetroPass := preload("res://scripts/retro_pass.gd")

var lines: Array[Label] = []   # heading, details, bottom line
var _said := ["", "", ""]
var _vp: SubViewport
var _cfg: Dictionary           # pixelEvery, bottom

func setup(cfg: Dictionary) -> void:
	_cfg = cfg
	layer = 3
	_vp = SubViewport.new()
	_vp.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF  # this small scene is moved per drawn frame (#701)
	_vp.transparent_bg = true
	_vp.disable_3d = true
	_vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(_vp)
	var view := TextureRect.new()
	view.texture = _vp.get_texture()
	view.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	view.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	view.set_anchors_preset(Control.PRESET_FULL_RECT)
	view.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(view)
	for i in 3:
		var l := Label.new()
		l.add_theme_font_override("font", PixelFont.heading() if i == 0 else PixelFont.body())
		l.add_theme_color_override("font_color", Palette.PAPER if i == 2 else Palette.TEXT_PAPER)
		l.add_theme_color_override("font_outline_color", Palette.NEAR_BLACK)
		l.add_theme_constant_override("outline_size", 1)  # the font brings its own drawn outline
		l.add_theme_constant_override("line_spacing", 0)
		l.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		_vp.add_child(l)
		lines.append(l)
	get_window().size_changed.connect(_fit)
	_fit()

func write(head: String, body: String, foot: String) -> void:
	_said = [head, body, foot]
	_place()

func _fit() -> void:
	var win := Vector2(get_window().size)
	if win.y < 2.0:
		return
	var h := RetroPass.small_height(win.y, GameData.load_data("retro")["RETRO"]) if bool(Engine.get_meta("retro_on", true)) else int(win.y)
	_vp.size = Vector2i(int(roundf(win.x * h / win.y)), h)
	for l in lines:
		l.add_theme_font_size_override("font_size", PixelFont.size_of(l.get_theme_font("font"), maxi(1, roundi(h / float(_cfg["pixelEvery"])))))
	_place()

func _place() -> void:
	var y := _vp.size.y * (1.0 - float(_cfg["bottom"]))
	for i: int in [2, 1, 0]:
		var l := lines[i]
		var letter := l.get_theme_font("font").get_string_size("M", HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
		l.text = "\n".join(Array(String(_said[i]).split("\n")).map(func(t: String) -> String: return WorldInk.wrap_words(t, int(_vp.size.x * 0.94 / letter))))
		l.visible = l.text != ""
		if not l.visible:
			continue
		l.size.x = floorf(_vp.size.x * 0.94)
		l.size.y = l.get_line_count() * l.get_theme_font("font").get_height(l.get_theme_font_size("font_size"))
		y -= l.size.y
		l.position = Vector2(floorf((_vp.size.x - l.size.x) * 0.5), floorf(y))
