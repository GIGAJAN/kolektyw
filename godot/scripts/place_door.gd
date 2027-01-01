# A door between two places: look at it from close by, press E, fade out, load the other place.
# The other place starts the player at its own Spawn marker (in front of the matching door), like the JS game's goTo().
# Placed by bake_place.gd from data/place_setup.json under <place id>/"doors": {position, text, target, maxDistance}.
# Position = the middle of the door leaf. The "[E] ..." prompt and the look-at test come from an Interactable built here.
extends Node3D

@export var target_place := ""
@export var prompt_text := ""
@export var max_distance := 2.6
@export var fade_seconds := 0.25

const PaletteScript := preload("res://scripts/palette.gd")
const InteractableScript := preload("res://scripts/interactable.gd")
const Sfx := preload("res://scripts/sfx.gd")
const GameData := preload("res://scripts/game_data.gd")
const PlacesScript := preload("res://scripts/places.gd")  # home_id
# Generous box around the door leaf's middle, so it works whichever way the door faces.
const BOX_SIZE := Vector3(1.3, 2.2, 1.3)

var _interactable: InteractableScript
var _fade: ColorRect
var _busy := false
var _holding := false  # Places.fading is ours, during the hand push

func _ready() -> void:
	_interactable = InteractableScript.new()
	_interactable.name = "Interactable"
	_interactable.prompt_text = prompt_text
	_interactable.max_distance = max_distance
	_interactable.usable_cuffed = true  # a way out
	_interactable.add_box(BOX_SIZE)
	add_child(_interactable)
	_interactable.used.connect(use)
	# The fade lives in its own layer above everything.
	var top := CanvasLayer.new()
	top.layer = 100
	add_child(top)
	_fade = ColorRect.new()
	_fade.color = PaletteScript.PANEL_DARK
	_fade.modulate.a = 0.0
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top.add_child(_fade)

# True while the player's crosshair is on this door and it is close enough.
func can_use() -> bool:
	return not _busy and _interactable != null and _interactable.is_aimed

# Fade to dark, then load the other place. target_place is a place id from the Places autoload (scripts/places.gd):
# it does the fade, the scene swap, the spawn and the save. Without it (a scene run on its own) load the scene directly.
func use() -> void:
	var places := get_node_or_null("/root/Places")
	if _busy or (places != null and places.fading):
		return
	_busy = true
	Sfx.play("doorCreak", float(GameData.load_data("sfx")["SFX"]["doorCreakVolume"]))  # volume 0.7 as src/raid/doors.js
	# The right hand pushes the door first (only if the player has hands, see player.gd).
	var player := get_tree().get_first_node_in_group("player")
	var pushing: bool = player != null and player.has_method("hand_door_push") and player.hand_door_push()
	var scene := get_tree().current_scene
	var run := scene.get_node_or_null("RaidRun") if scene != null else null
	# A raid place: settled on E, before the push, so neither the dawn nor a closed window can take a share meanwhile (#1208).
	if run != null and run.leave_clean():  # stop the timer, the bag goes home as it is
		return  # ...but a joint raid keeps me on the waiting screen until my friends are done (net_raid.gd)
	if not pushing:
		_leave(run != null)
		return
	# The push is already part of the way out: hold the game as a fade does, so no Esc, bag or walking (#1208).
	if places != null:
		_holding = true
		places.fading = true
		places._set_player_active(false)
	# A connection, not an await: it just drops if the door is freed meanwhile.
	get_tree().create_timer(0.6).timeout.connect(_leave.bind(run != null))

func _leave(in_raid: bool) -> void:
	if not is_inside_tree():
		return
	var places := get_node_or_null("/root/Places")
	if places != null:
		_release()  # go() takes the hold again in this same step
		# A raid place's door is the way home, whatever its scene was baked with (#826).
		places.go(PlacesScript.home_id if in_raid else target_place)
		return
	var tween := create_tween()
	tween.tween_property(_fade, "modulate:a", 1.0, fade_seconds)
	tween.tween_callback(func() -> void: get_tree().change_scene_to_file("res://scenes/places/%s.tscn" % target_place))

# Somebody else may move us while the door holds (a friend's trip swaps the scene): never leave the game stuck.
func _exit_tree() -> void:
	_release()

func _release() -> void:
	if not _holding:
		return
	_holding = false
	var places := get_node_or_null("/root/Places")
	if places != null:
		places.fading = false
		places._set_player_active(true)
