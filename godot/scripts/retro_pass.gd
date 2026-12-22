# The PS1 screen effect for every place (port of src/ui/retroPass.js). Add this node to a place scene
# (bake_place.gd does it): it makes the 3D picture small, then retro.gdshader blows it up with hard pixels + dither.
# Menus and the HUD (CanvasLayers above this one) stay crisp. F9 switches the effect off/on (debug, to compare).
# Numbers: data/retro.json (same as the JS game): scale of the window height, clamp in pixels, colour levels, dither.
# "places" there = other numbers for one place, by the name of its scene file (#660: depot 6 has fatter pixels).
extends CanvasLayer

const GameData := preload("res://scripts/game_data.gd")
const SHADER := preload("res://shaders/retro.gdshader")

var _cfg: Dictionary
var _rect: ColorRect
var _mat: ShaderMaterial
var _on := true

func _ready() -> void:
	add_to_group("retro_pass")
	_on = bool(Engine.get_meta("retro_on", true))  # menu setting
	layer = 1  # above the 3D picture; HUD layers must be 2 or higher
	_cfg = for_place(GameData.load_data("retro")["RETRO"], owner.scene_file_path.get_file().get_basename() if owner != null else "")
	_mat = ShaderMaterial.new()
	_mat.shader = SHADER
	_mat.set_shader_parameter("levels", float(_cfg["levels"]))
	_mat.set_shader_parameter("strength", float(_cfg["dither"]))
	_rect = ColorRect.new()
	_rect.name = "Screen"
	_rect.material = _mat
	_rect.set_anchors_preset(Control.PRESET_FULL_RECT)
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_rect)
	get_window().size_changed.connect(_apply)
	_apply()

func _exit_tree() -> void:
	# The next place may have no retro pass: leave the viewport as we found it.
	var vp := get_viewport()
	if vp != null:
		vp.scaling_3d_scale = 1.0

func set_user_enabled(on: bool) -> void:
	_on = on
	if _rect != null:
		_apply()

func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.physical_keycode == KEY_F9:
			_on = not _on
			_apply()

# The common numbers with the place's own ones on top.
static func for_place(cfg: Dictionary, place: String) -> Dictionary:
	return (cfg.get("places", {}) as Dictionary).get(place, {}).merged(cfg)

# Height of the small picture: a share of the window height, clamped, never more than the real pixels.
static func small_height(window_h: float, cfg: Dictionary) -> int:
	var base := minf(float(cfg["maxHeight"]), maxf(float(cfg["minHeight"]), window_h * float(cfg["scale"])))
	return int(maxf(2.0, roundf(minf(base, window_h))))

func _apply() -> void:
	var win := Vector2(get_window().size)
	if not _on or win.y < 2.0:
		_rect.visible = false
		get_viewport().scaling_3d_scale = 1.0
		return
	var h := small_height(win.y, _cfg)
	var s := float(h) / win.y
	get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_BILINEAR
	get_viewport().scaling_3d_scale = s
	_mat.set_shader_parameter("res", Vector2(roundf(win.x * s), float(h)))
	_rect.visible = true
