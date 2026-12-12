# A sheet of torn paper held to the wall by two bits of tape: the "page" behind settings and credits.
# The texture is made when the size is known, so any content fits. Look rules: docs/MOODBOARD.md "Menus".
extends PanelContainer

const MenuArt := preload("res://scripts/menu_art.gd")

var rnd_seed := 1
var _tex: ImageTexture
var _tape: Array = []

func _ready() -> void:
	var e := StyleBoxEmpty.new()
	e.content_margin_left = 40
	e.content_margin_right = 36
	e.content_margin_top = 34
	e.content_margin_bottom = 28
	add_theme_stylebox_override("panel", e)
	for i in 2:
		_tape.append(MenuArt.scrap("tape", 76, 28, rnd_seed + 20 + i)["tex"])

func _notification(what: int) -> void:
	if what == NOTIFICATION_RESIZED and size.x > 20.0 and size.y > 20.0:
		_tex = MenuArt.scrap("paper", int(size.x), int(size.y), rnd_seed)["tex"]
		queue_redraw()

func _draw() -> void:
	if _tex == null:
		return
	draw_texture(_tex, Vector2.ZERO)
	var sx := _tex.get_size().x
	for i in _tape.size():  # tape at the top corners, crooked
		var t: ImageTexture = _tape[i]
		draw_set_transform(Vector2(sx * (0.12 if i == 0 else 0.86), 6.0), (-0.35 if i == 0 else 0.22), Vector2.ONE)
		draw_texture(t, -t.get_size() * 0.5)
	draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
