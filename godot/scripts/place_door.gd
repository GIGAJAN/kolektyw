# A door between two places: look at it from close by, press E, fade out, load the other place.
# The other place starts the player at its own Spawn marker (in front of the matching door), like the JS game's goTo().
# Placed by bake_place.gd from data/place_setup.json under <place id>/"doors": {position, text, target, maxDistance}.
# Position = the middle of the door leaf.
extends Node3D

@export var target_place := ""
@export var prompt_text := ""
@export var max_distance := 2.6
@export var look_cone_deg := 35.0   # the door must be this close to the middle of the view
@export var fade_seconds := 0.25

const PaletteScript := preload("res://scripts/palette.gd")

var _label: Label
var _fade: ColorRect
var _busy := false

func _ready() -> void:
	# The prompt and the fade live in their own layers, above the retro pass (layer 1), so they stay crisp.
	var hud := CanvasLayer.new()
	hud.layer = 2
	add_child(hud)
	_label = Label.new()
	_label.text = "[E]  " + prompt_text
	_label.add_theme_color_override("font_color", PaletteScript.TEXT_PAPER)
	_label.add_theme_color_override("font_outline_color", PaletteScript.PANEL_DARK)
	_label.add_theme_constant_override("outline_size", 6)
	_label.add_theme_font_size_override("font_size", 22)
	_label.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	_label.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_label.position.y = -140.0
	_label.visible = false
	hud.add_child(_label)
	var top := CanvasLayer.new()
	top.layer = 100
	add_child(top)
	_fade = ColorRect.new()
	_fade.color = PaletteScript.PANEL_DARK
	_fade.modulate.a = 0.0
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(_fade)

func _process(_delta: float) -> void:
	_label.visible = not _busy and can_use()

# Close enough and roughly in the middle of the view.
func can_use() -> bool:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return false
	var to_door := global_position - cam.global_position
	if to_door.length() > max_distance:
		return false
	var forward := -cam.global_transform.basis.z
	return forward.angle_to(to_door) <= deg_to_rad(look_cone_deg)

func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.physical_keycode == KEY_E and not _busy and can_use():
			use()

# Fade to dark, then load the other place. target_place is a place id from the Places autoload (scripts/places.gd):
# it does the fade, the scene swap, the spawn and the save. Without it (a scene run on its own) load the scene directly.
func use() -> void:
	if _busy:
		return
	_busy = true
	_label.visible = false
	# The right hand pushes the door first (only if the player has hands, see player.gd).
	var player := get_tree().get_first_node_in_group("player")
	if player != null and player.has_method("hand_door_push") and player.hand_door_push():
		await get_tree().create_timer(0.35).timeout
	var places := get_node_or_null("/root/Places")
	if places != null:
		places.go(target_place)
		return
	var tween := create_tween()
	tween.tween_property(_fade, "modulate:a", 1.0, fade_seconds)
	tween.tween_callback(func() -> void: get_tree().change_scene_to_file("res://scenes/places/%s.tscn" % target_place))
