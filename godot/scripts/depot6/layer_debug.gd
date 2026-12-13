# Debug builds only (#481): F10 in depot 6 cycles the brick wall look A -> B -> C -> D -> E live and names it for ~2 s.
# It swaps texture and numbers on the one shared wall material (LayerVariants.apply); no rebuild.
extends Node

const PaletteScript := preload("res://scripts/palette.gd")

var _label: Label
var _left := 0.0

func _ready() -> void:
	if not OS.is_debug_build():
		set_process_input(false)
		return
	var hud := CanvasLayer.new()
	hud.add_to_group("debug_hud")  # the menu hides it while open
	hud.layer = 2  # above the retro pass, so the text stays crisp
	add_child(hud)
	_label = Label.new()
	_label.add_theme_color_override("font_color", PaletteScript.TEXT_PAPER)
	_label.add_theme_color_override("font_outline_color", PaletteScript.PANEL_DARK)
	_label.add_theme_constant_override("outline_size", 6)
	_label.add_theme_font_size_override("font_size", 16)
	_label.position = Vector2(16, 12)
	_label.visible = false
	hud.add_child(_label)

func _input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var k := event as InputEventKey
	if k.pressed and not k.echo and k.physical_keycode == KEY_F10:
		cycle()

func cycle() -> String:
	var live := Depot6Merge.material("layer:brick_wall") as ShaderMaterial
	var next := LayerVariants.next_name(String(live.get_meta("layer_name", LayerVariants.active_name())))
	LayerVariants.apply(live, next)
	if _label != null:
		_label.text = "CEGŁA %s   [F10 = następna]" % LayerVariants.title(next)
		_label.visible = true
		_left = 2.0
	return next

func _process(d: float) -> void:
	if _left > 0.0:
		_left -= d
		if _left <= 0.0 and _label != null:
			_label.visible = false
