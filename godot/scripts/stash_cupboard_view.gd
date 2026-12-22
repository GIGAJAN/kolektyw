# Standing in front of the open wardrobe (#679): while the stash is open this walks the view up to it in the live cellar, with
# world_screen.gd, opens the doors, carries the torch that is the cursor, and writes the captions in the game's own font.
# It knows nothing about storage: stash_panel.gd gives it the heaps with their texts. Numbers: data/stash_view.json.
extends Node

const WorldScreen := preload("res://scripts/world_screen.gd")
const PixelFont := preload("res://scripts/pixel_font.gd")

signal used(id: String)   # a thing or the sack was picked (click or Enter)
signal done     # stepped back, everything is as before

var walk: WorldScreen
var mouse_on := true  # the picture tool switches it off, so the real mouse does not steer the torch

var _set: Node3D
var _cfg: Dictionary
var _camera: Camera3D
var _eyes: Camera3D             # the player's own camera, given back at the end
var _home := {}
var _there := {}
var _torch: SpotLight3D
var _aim := Vector3.ZERO
var _lean := 0.35                # where the head is: 0 = down at the bottom shelf, 1 = up at the top one
var _lean_to := 0.35
var _texts := {}                # id -> [name, about]
var _rest: Array = ["", ""]     # what stands there when nothing is lit
var _total := ""
var _note := ""                # why the lit thing stayed where it is; gone when the light moves on
var _hidden: Array = []         # screens and lights of the player that wait until we are done
var _layer: CanvasLayer
var _name: Label
var _about: Label
var _sum: Label
var _t := 0.0

func setup(cupboard: Node3D, cfg: Dictionary) -> void:
	_set = cupboard
	_cfg = cfg

func _ready() -> void:
	_eyes = get_viewport().get_camera_3d()
	_hide_the_rest()
	_camera = Camera3D.new()
	_camera.near = 0.05
	_camera.cull_mask = _eyes.cull_mask if _eyes != null else 0xfffff
	_set.add_child(_camera)
	_layer = CanvasLayer.new()
	_layer.layer = 40  # above the HUDs, under the menu (50)
	add_child(_layer)
	_name = _label(PixelFont.heading(), HORIZONTAL_ALIGNMENT_LEFT, Palette.TEXT_PAPER)
	_about = _label(PixelFont.body(), HORIZONTAL_ALIGNMENT_LEFT, Palette.PAPER)
	_sum = _label(PixelFont.body(), HORIZONTAL_ALIGNMENT_RIGHT, Palette.PAPER)
	_layer.visible = false
	_pose()
	_home = {"wide": 0.0}
	_track_home()
	walk = WorldScreen.new()
	add_child(walk)
	walk.setup(_camera, _home, _cfg["walk"], _layer)
	walk.focus_changed.connect(_on_focus)
	walk.pressed.connect(func(id: String) -> void: used.emit(id))
	walk.arrived.connect(func() -> void: _layer.visible = true)
	walk.left.connect(_finish)
	_camera.make_current()
	_lights()
	get_window().size_changed.connect(_resized)
	walk.enter(_there, [])
	_aim = walk.goal

func _lights() -> void:
	var t: Dictionary = _cfg["torch"]
	_torch = SpotLight3D.new()
	_torch.light_color = Palette.TORCH_BULB
	_torch.light_energy = 0.0
	_torch.spot_range = float(t["range"])
	_torch.spot_angle = float(t["angle"])
	_torch.spot_attenuation = float(t["attenuation"])
	_torch.spot_angle_attenuation = 0.35
	_torch.light_projector = load("res://materials/title/beam_spot.png")  # the same cheap hand torch as on the title screen
	_torch.light_specular = 0.0
	_torch.shadow_enabled = true
	_torch.shadow_bias = 0.015
	_torch.shadow_blur = 0.4
	_torch.position = _at(t["offset"])
	_camera.add_child(_torch)
	var spill := OmniLight3D.new()  # what the beam throws around it: keeps the other shelves guessable
	spill.light_color = Palette.TORCH_BULB
	spill.light_energy = float(_cfg["spill"])
	spill.omni_range = 2.8
	spill.light_specular = 0.0
	_camera.add_child(spill)

static func _at(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

# The hands, the bars and the tapes on the screen, and the torch in the hand: put away while we stand at the shelves.
func _hide_the_rest() -> void:
	for l: CanvasLayer in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if l.visible and l.layer < 40 and not l.is_in_group("retro_pass"):
			_hidden.append(l)
	if _eyes != null:
		for l: Light3D in _eyes.get_parent().find_children("*", "Light3D", true, false):
			if l.visible:
				_hidden.append(l)
	for n: Node in _hidden:
		n.set("visible", false)

# ---- the walk ----

# The player's own eyes in the wardrobe's frame. Kept fresh, because he may already turn round while we step back.
func _track_home() -> void:
	if _eyes == null or not is_instance_valid(_eyes):
		_home.merge({"pos": _there["pos"], "rot": _there["rot"], "fov": _there["fov"]}, true)
		return
	var m := (_set.global_transform.affine_inverse() * _eyes.global_transform).orthonormalized()
	_home["pos"] = m.origin
	_home["rot"] = m.basis.get_euler() * (180.0 / PI)
	_home["fov"] = _eyes.fov

# The head goes up and down with the torch, so the bottom shelf and the top one are both seen into.
func _pose() -> void:
	var c: Dictionary = _cfg["camera"]
	var eye := Vector3(c["x"], lerpf(c["low"]["y"], c["high"]["y"], _lean), c["z"])
	var look := Vector3(c["x"], lerpf(c["low"]["look"], c["high"]["look"], _lean), c["lookZ"])
	_there["pos"] = eye
	_there["rot"] = Basis.looking_at(look - eye).get_euler() * (180.0 / PI)
	_there["look"] = _set.to_global(look)
	_there["fov"] = float(c["fov"])
	_there["wide"] = float(c["wide"])

func leave() -> void:
	_layer.visible = false
	_set.want_open = false
	_set.chosen = ""
	if walk.k <= 0.0:  # shut again before the first step
		_finish()
	else:
		walk.leave()

func _finish() -> void:
	_put_back()
	done.emit()

func _put_back() -> void:
	for n: Variant in _hidden:
		if is_instance_valid(n):
			(n as Node).set("visible", true)
	_hidden = []
	if _eyes != null and is_instance_valid(_eyes) and _eyes.is_inside_tree():
		_eyes.make_current()
	if _camera != null and is_instance_valid(_camera):
		_camera.queue_free()
	_camera = null

func _exit_tree() -> void:
	if _camera != null:
		_put_back()

func _process(delta: float) -> void:
	if _camera == null:
		return
	_t += delta
	_track_home()
	_lean = lerpf(_lean, _lean_to, 1.0 - exp(-float(_cfg["camera"]["ease"]) * delta))
	_pose()
	walk.place()
	if walk.is_open() and walk.k >= float(_cfg["doors"]["from"]):
		_set.want_open = true
	var t: Dictionary = _cfg["torch"]
	_aim = _aim.lerp(walk.goal, 1.0 - exp(-float(t["ease"]) * delta))
	var shake := Vector3(sin(_t * 1.3) + sin(_t * 3.1) * 0.4, sin(_t * 1.7 + 1.0), 0.0) * float(t["sway"])
	_torch.look_at(_aim + shake)
	_torch.light_energy = lerpf(_torch.light_energy, float(t["energy"]) if walk.is_open() else 0.0, 1.0 - exp(-7.0 * delta))

# ---- what stash_panel.gd tells it ----

# texts: id -> [name, about]; rest: the same for "nothing lit"; total: the line on the right.
func show_things(texts: Dictionary, rest: Array, total: String) -> void:
	if walk.k < 1.0 and _set.heaps.has("bag"):  # look down first: there stands the sack
		_lean = 0.0
		_lean_to = 0.0
	_texts = texts
	_rest = rest
	_total = total
	_note = ""
	var list := []
	for id: String in _set.heaps:
		var h: Dictionary = _set.heaps[id]
		var mid: Vector3 = _set.to_global(h["at"])
		list.append({"id": id, "kind": "button", "at": mid, "half": h["half"] * 0.85})
	# The arrow keys go shelf by shelf, from the top, left to right
	list.sort_custom(func(a: Dictionary, b: Dictionary) -> bool:
		var p: Vector3 = _set.place_of(a["id"])
		var q: Vector3 = _set.place_of(b["id"])
		var row := _row(p.y) - _row(q.y)
		return row > 0 if row != 0 else p.x < q.x)
	walk.controls = list
	walk.focus("")

func _row(y: float) -> int:
	var n := 0
	for s: float in _cfg["shelves"]:
		n += 1 if y >= s else 0
	return n + (1 if y > 1.9 else 0)

func _on_focus(id: String) -> void:
	_set.chosen = id
	_note = ""
	_write()

func say(note: String) -> void:
	_note = note
	_write()

# ---- mouse and keys ----

func choose(id: String) -> void:
	walk.focus(id)
	var p: Vector3 = _set.place_of(id)
	_lean_to = clampf((p.y - 0.3) / 1.3, 0.0, 1.0)

# The torch at a point of the picture (0..1), as if the mouse were there.
func look_at_picture(part: Vector2) -> void:
	var e := InputEventMouseMotion.new()
	_point(e, part * get_viewport().get_visible_rect().size)

func _point(event: InputEventMouse, p: Vector2) -> void:
	walk.point(event, p)
	_lean_to = clampf(1.15 - 1.3 * p.y / get_viewport().get_visible_rect().size.y, 0.0, 1.0)

# True = the event was for us.
func handle(event: InputEvent) -> bool:
	if event is InputEventMouse:
		if mouse_on:
			_point(event, (event as InputEventMouse).position)
		return true
	var step := 0
	if event.is_action_pressed("ui_right", true) or event.is_action_pressed("ui_down", true):
		step = 1
	elif event.is_action_pressed("ui_left", true) or event.is_action_pressed("ui_up", true):
		step = -1
	if step == 0:
		return walk.key(event)
	if walk.k >= 1.0 and not walk.controls.is_empty():
		var ids := walk.controls.map(func(c: Dictionary) -> String: return c["id"])
		choose(ids[posmod(ids.find(walk.focused) + step, ids.size())] if walk.focused != "" else ids[0])
	return true

# ---- captions ----

func _label(f: FontFile, side: HorizontalAlignment, ink: Color) -> Label:
	var l := Label.new()
	l.add_theme_font_override("font", f)
	l.add_theme_color_override("font_color", ink)
	l.add_theme_color_override("font_outline_color", Palette.NEAR_BLACK)
	l.add_theme_constant_override("outline_size", 1)
	l.texture_filter = CanvasItem.TEXTURE_FILTER_NEAREST
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.horizontal_alignment = side
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_layer.add_child(l)
	return l

# What is written now: [name, about, total] (for the test too).
func captions() -> Array:
	var now: Array = _texts.get(walk.focused, _rest)
	return [now[0], _note if _note != "" else now[1], _total]

func _resized() -> void:
	if _camera != null:
		_write()

func _write() -> void:
	var c: Dictionary = _cfg["caption"]
	var pic := get_viewport().get_visible_rect().size
	var k := maxi(1, roundi(pic.y / float(c["pixelEvery"])))  # the letters' pixels are whole ones
	var side := floorf(pic.x * float(c["side"]))
	var now := captions()
	_name.text = now[0]
	_about.text = now[1]
	_sum.text = now[2]
	var sum_w := 0.0
	for line: String in String(now[2]).split("\n"):
		sum_w = maxf(sum_w, PixelFont.ADVANCE * k * (line.length() + 1))
	var low := floorf(pic.y * (1.0 - float(c["bottom"])))
	for l: Label in [_sum, _about, _name]:
		var fs := PixelFont.size_of(l.get_theme_font("font"), k)
		l.add_theme_font_size_override("font_size", fs)
		l.size.x = sum_w if l == _sum else pic.x - side * 3.0 - sum_w
		l.size.y = l.get_line_count() * l.get_theme_font("font").get_height(fs)
		var y := low - l.size.y - (_about.size.y + 2 * k if l == _name else 0.0)
		l.position = Vector2(pic.x - side - sum_w if l == _sum else side, floorf(y))
