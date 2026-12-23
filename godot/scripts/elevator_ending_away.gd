# The finale for somebody who is not on the allotments when the lever goes down (#1037): on a raid, on its waiting screen,
# anywhere. His own place is not touched: a second copy of the allotments is built in a viewport of its own (own picture and
# physics), the film (elevator_ending.gd) plays in it over his screen, and the copy is thrown away. The copy has a bare head
# instead of a player and no echo node, so it cannot write to his health, his save or the sound of his place.
extends CanvasLayer

const Pal := preload("res://scripts/palette.gd")
const Ending := preload("res://scripts/elevator_ending.gd")
const PLOTS := "res://scenes/places/plots.tscn"
const LAYER := 44                        # over the game's screen, under the film's words (45)
const EYES := 1.62                       # the player's eyes over his feet
const STANDS := Vector3(0.25, 0.0, 1.7)  # in front of the lever, in its own frame

var film: Node3D
var _room: Node
var _picture: Control
var _was_paused := false
var _was_no_3d := false

static func start(net_state: Node) -> CanvasLayer:
	var a: CanvasLayer = new()
	a._room = net_state
	a.name = "EndingAway"
	a.layer = LAYER
	a.process_mode = Node.PROCESS_MODE_ALWAYS
	net_state.get_tree().root.add_child(a)
	return a

func _ready() -> void:
	var tree := get_tree()
	_was_paused = tree.paused
	_was_no_3d = tree.root.disable_3d
	if _room.in_raid():
		tree.paused = true  # at once: nothing may happen to him while the copy is built
	var black := ColorRect.new()
	black.color = Pal.NEAR_BLACK
	black.mouse_filter = Control.MOUSE_FILTER_IGNORE
	black.set_anchors_preset(Control.PRESET_FULL_RECT)
	_picture = black
	add_child(black)
	await tree.process_frame  # the black is on the screen before the second or two of loading
	await tree.process_frame
	_build()

func _build() -> void:
	var place: Node3D = (load(PLOTS) as PackedScene).instantiate()
	for title: String in ["Acoustics", "Player"]:
		var n := place.get_node(title)
		place.remove_child(n)
		n.free()
	var body := Node3D.new()
	body.name = "Player"
	body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF  # placed once, by hand
	var head := Node3D.new()
	head.name = "Head"
	head.position.y = EYES
	body.add_child(head)
	var eyes := Camera3D.new()
	eyes.name = "Camera3D"
	head.add_child(eyes)
	place.add_child(body)
	var view := SubViewport.new()
	view.own_world_3d = true
	view.size = get_tree().root.size
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	view.add_child(place)
	get_tree().root.disable_3d = true  # his own place is not drawn twice under the film
	var el := place.get_node("ElevatorSite") as Node3D
	var lever := el.get_node("Lever") as Node3D
	lever.call("stand_up")
	body.global_position = lever.to_global(STANDS)
	var to := lever.to_global(Vector3(0, 0.9, 0)) - head.global_position
	body.global_rotation.y = atan2(-to.x, -to.z)
	head.rotation.x = atan2(to.y, Vector2(to.x, to.z).length())
	eyes.make_current()
	var shown := TextureRect.new()
	shown.texture = view.get_texture()
	shown.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	shown.mouse_filter = Control.MOUSE_FILTER_IGNORE
	shown.set_anchors_preset(Control.PRESET_FULL_RECT)
	_picture.queue_free()
	_picture = shown
	add_child(shown)
	film = Ending.start(el, _room, self)
	lever.call("pull_down")
	el.call("refresh")  # the mast whole again, as before the launch
	film.connect("phase_changed", _on_phase)
	film.connect("finished", _close)

# The last fade comes up on his own place, as he left it.
func _on_phase(id: String) -> void:
	if id == "fadein":
		_picture.visible = false
		get_tree().root.disable_3d = _was_no_3d

func _close() -> void:
	queue_free()

func _exit_tree() -> void:
	get_tree().root.disable_3d = _was_no_3d
	get_tree().paused = _was_paused

# No key reaches the game under the film (a viewport of its own hears none by itself).
func _input(event: InputEvent) -> void:
	if event is InputEventKey and (film == null or (is_instance_valid(film) and film.call("take_key", event))):
		get_viewport().set_input_as_handled()
