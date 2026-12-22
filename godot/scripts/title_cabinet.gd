# The fuse cabinet of the title stairwell and what is inside it (#671): the settings as 1990s block electrics. A voltmeter's
# needle (volume), the slider of a wire-wound rheostat (mouse), two knife switches (up = on), a push-button post (keys),
# a box of tablets against the swaying (comfort), a cardboard tag on the door (back). The list of keys is glued inside its door
# (title_cabinet_keys.gd), the comfort switches are in a second box under it (title_cabinet_comfort.gd, #672).
# Only the things and where they are; camera, picking and values: world_screen.gd. Pictures: title_cabinet_art.gd.
# Local space: the middle of the cabinet's back is 0, x right, y up, z out of the wall.
extends "res://scripts/title_cabinet_part.gd"

const Comfort := preload("res://scripts/title_cabinet_comfort.gd")
const Keys := preload("res://scripts/title_cabinet_keys.gd")
const Art := preload("res://scripts/title_cabinet_art.gd")
const VOLT := Vector3(-0.135, 0.238, 0.075)      # middle of the voltmeter's face
const COIL := Vector3(0.0, -0.03, 0.05)          # middle of the rheostat's tube
const RUN := 0.17                                # its slider goes this far to each side
const SWITCH := {"invertY": Vector3(-0.148, -0.178, 0.0), "retro": Vector3(0.148, -0.178, 0.0)}
const POST := Vector3(0.108, 0.285, 0.0)
const PILLS := Vector3(0.1, 0.148, 0.045)
const PLATES := {  # middles of the labels
	"volume": Vector3(-0.137, 0.098, 0.036), "keys": Vector3(0.099, 0.213, 0.036), "comfort": Vector3(0.1, 0.088, 0.036),
	"mouse": Vector3(-0.1, 0.03, 0.03), "invertY": Vector3(-0.142, -0.301, 0.03), "retro": Vector3(0.134, -0.301, 0.03),
}
const LATCH := -0.49   # on the free edge of the door
const AJAR := 48.0
const OPEN := 92.0

var comfort: Node3D    # the box below
var sheet: Node3D      # the list of keys, inside the door

var _door: Node3D
var _tag: Node3D
var _needle: Node3D
var _slide: Node3D
var _blades := {}
var _lamps := {}
var _string: Node3D    # holds the tag beside the door while you read the list of keys

func build(from: Node3D) -> void:
	_set = from
	_set._quad("cab_in", Vector3(-0.25, 0.35, 0.02), Vector3(0.5, 0, 0), Vector3(0, -0.7, 0), self)
	for x: float in [-0.25, 0.25]:
		_set._box("cab_side", Vector3(x, 0.0, 0.08), Vector3(0.012, 0.71, 0.16), self)
	for y: float in [-0.35, 0.35]:
		_set._box("cab_side", Vector3(0.0, y, 0.08), Vector3(0.51, 0.012, 0.16), self, Rect2(0, 0, 1, 0.2))
	_volume()
	_mouse()
	for id: String in SWITCH:
		_switch(id, SWITCH[id])
	_post()
	_pills()
	_fuses()
	for id: String in PLATES:
		_plate("cab_labels", Art.LABELS[id], Art.LABEL_SHEET, PLATES[id], self, {"volume": 0.8, "keys": -1.2, "comfort": 1.6, "mouse": -0.9, "invertY": 1.3, "retro": -1.0}[id])
	_set._quad("cab_web", Vector3(-0.243, 0.343, 0.1), Vector3(0.15, 0, -0.03), Vector3(0, -0.13, -0.03), self).cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_make_door()
	comfort = Comfort.new()
	comfort.position = Vector3(0.0, -0.615, 0.0)
	add_child(comfort)
	comfort.build(_set)
	open(0.0)

# How far you have walked up to it, 0..1: the door goes from ajar to fully open. `reading` 0..1: you turned to the list of keys.
func open(k: float, reading := 0.0) -> void:
	_door.rotation_degrees = Vector3(0, lerpf(AJAR, OPEN, smoothstep(0.0, 1.0, k)), lerpf(-1.6 + k, 0.0, reading))
	_tag.position.x = lerpf(LATCH, LATCH - 0.075, reading)
	_tag.rotation_degrees = Vector3(0, -_door.rotation_degrees.y + lerpf(4.0, -86.0, reading), 5.0)  # hangs free, so it keeps its face to you
	_tag.visible = k > 0.0
	_string.visible = reading > 0.0

func _pose(id: String) -> void:
	var t: float = _shown[id]
	match id:
		"volume": _needle.rotation_degrees.z = lerpf(Art.DIAL["swing"], -Art.DIAL["swing"], t)
		"mouse": _slide.position.x = COIL.x + lerpf(-RUN, RUN, t)
		_:
			_blades[id].rotation_degrees.x = lerpf(158.0, 0.0, t)
			var on := t > 0.9
			_lamps[id][0].material_override = _set._glow(Palette.FIRE if on else Palette.EYE_VEIN_DARK.darkened(0.45))
			_lamps[id][1].visible = on

# The controls as world_screen.gd wants them, in the order the arrows walk; the owner adds get, set, range and names.
func controls() -> Array:
	var dial := PackedVector3Array()
	for i in 13:
		var a := deg_to_rad(lerpf(-Art.DIAL["swing"], Art.DIAL["swing"], i / 12.0))
		dial.append(_out(_pivot() + Vector3(sin(a), cos(a), 0.0) * Art.DIAL["needle"] * 0.85))
	var s: float = global_basis.get_scale().x
	var ajar := _door.rotation_degrees.y
	open(1.0)  # the tag's place is where it hangs once you stand here
	var tag := _tag.to_global(Vector3(-0.018, -0.054, 0.002))
	open(inverse_lerp(AJAR, OPEN, ajar))  # the next frame opens it smoothly again
	var list := [
		{"id": "volume", "kind": "dial", "at": VOLT + Vector3(0, -0.04, 0), "half": Vector2(0.095, 0.13), "track": dial, "grab": 0.085},
		{"id": "keys", "kind": "button", "at": POST + Vector3(0, -0.035, 0.045), "half": Vector2(0.125, 0.075)},
		{"id": "comfort", "kind": "button", "at": PILLS + Vector3(0, -0.03, 0.02), "half": Vector2(0.07, 0.055)},
		{"id": "mouse", "kind": "dial", "at": COIL + Vector3(0, -0.005, 0.02), "half": Vector2(0.21, 0.05), "grab": 0.05,
			"track": PackedVector3Array([_out(COIL + Vector3(-RUN, 0, 0.04)), _out(COIL + Vector3(RUN, 0, 0.04))])},
		{"id": "invertY", "kind": "toggle", "at": SWITCH["invertY"] + Vector3(0, -0.04, 0.05), "half": Vector2(0.08, 0.11)},
		{"id": "retro", "kind": "toggle", "at": SWITCH["retro"] + Vector3(0, -0.04, 0.05), "half": Vector2(0.08, 0.11)},
		{"id": "back", "kind": "button", "at": to_local(tag), "half": Vector2(0.04, 0.05)},
	]
	return _finish_list(list, PLATES, Art.LABELS, {"back": tag})

# The list of keys and the tag as they are while you read them (the tag hangs in the air beside the door).
func keys_page(lines: Array, title: String, reset: String) -> Dictionary:
	var pose := [_door.transform, _tag.transform]
	open(1.0, 1.0)
	var page: Dictionary = sheet.written(lines, title, reset)
	var at := _tag.to_global(Vector3(-0.018, -0.054, 0.002))
	_door.transform = pose[0]
	_tag.transform = pose[1]
	var size := (Art.LABELS["back"] as Rect2).size * global_basis.get_scale().x
	page["controls"].append({"id": "back", "kind": "button", "at": at, "half": Vector2(0.04, 0.05), "plate": {"at": at, "half": size * 0.5 - Vector2(0.007, 0.001)}})
	return page

func _pivot() -> Vector3:
	var p: Vector2 = Art.DIAL["pivot"]
	return VOLT + Vector3(p.x - 0.09, 0.09 - p.y, 0.004)

# ---- the things ----

func _volume() -> void:
	_set._box("cab_volt", VOLT - Vector3(0, 0, 0.028), Vector3(0.18, 0.18, 0.056), self)
	_needle = Node3D.new()
	_needle.position = _pivot()
	add_child(_needle)
	var black: Material = _set._glow(Palette.NEAR_BLACK)
	var st: SurfaceTool = _set._st()
	var tip: float = Art.DIAL["needle"]
	for p: Vector3 in [Vector3(-0.0032, -0.004, 0), Vector3(0.0, tip, 0), Vector3(0.0032, -0.004, 0)]:
		st.set_normal(Vector3.BACK)
		st.add_vertex(p)
	_set._mesh(st, black, _needle)

func _mouse() -> void:
	# The tube: six flat sides, the wire picture wrapped round it once
	var st: SurfaceTool = _set._st()
	for i in 6:
		var a := Vector2.from_angle(PI * 0.5 - i * PI / 3.0 + PI / 6.0) * 0.024
		var b := Vector2.from_angle(PI * 0.5 - (i + 1) * PI / 3.0 + PI / 6.0) * 0.024
		_set._face(st, COIL + Vector3(-0.2, a.x, a.y), Vector3(0.4, 0, 0), Vector3(0, b.x - a.x, b.y - a.y), Rect2(0, i / 6.0, 1, 1 / 6.0))
	_set._mesh(st, _set._mat("cab_coil"), self)
	for x: float in [-0.205, 0.205]:  # its two tin feet, one bent
		_set._box("steel", COIL + Vector3(x, -0.004, -0.008), Vector3(0.01, 0.066, 0.07), self)
	_set._bar("steel", COIL + Vector3(-0.21, 0.026, 0.034), COIL + Vector3(0.21, 0.024, 0.034), 0.007, 0.007, self)  # rod of the slider
	_set._quad("cab_scale", Vector3(-0.2145, -0.057, 0.046), Vector3(0.42, 0.004, 0), Vector3(0, -0.036, 0.004), self)
	_slide = Node3D.new()
	_slide.position = COIL
	add_child(_slide)
	_set._box("cab_bake", Vector3(0, 0.012, 0.048), Vector3(0.042, 0.04, 0.034), _slide)
	_set._quad("cab_copper", Vector3(-0.0035, -0.006, 0.05), Vector3(0.007, 0, 0), Vector3(0, -0.029, 0), _slide)
	var red: Material = _set._glow(Palette.EYE_VEIN)  # the painted mark that says where it stands
	st = _set._st()
	_set._face(st, Vector3(-0.0022, 0.03, 0.0655), Vector3(0.0044, 0, 0), Vector3(0, -0.034, 0))
	_set._mesh(st, red, _slide)

func _switch(id: String, at: Vector3) -> void:
	_set._box("cab_switch", at + Vector3(0, 0, 0.032), Vector3(0.12, 0.15, 0.024), self)
	var x := at.x - 0.01  # the blade is left of the middle, the lamp beside it
	for y: float in [0.048, -0.002, -0.05]:  # clip, hinge, resting clip
		for s: float in [-0.011, 0.011]:
			_set._box("cab_copper", Vector3(x + s, at.y + y, 0.054), Vector3(0.005, 0.016, 0.022), self)
	var b := Node3D.new()
	b.position = Vector3(x, at.y - 0.002, 0.06)
	add_child(b)
	_set._box("cab_copper", Vector3(0, 0.026, 0), Vector3(0.013, 0.06, 0.006), b)
	_set._box("cab_bake", Vector3(0, 0.063, 0.004), Vector3(0.062, 0.022, 0.022), b)
	_blades[id] = b
	var lamp: MeshInstance3D = _set._cyl(0.011, 0.014, null, at + Vector3(0.04, 0.045, 0.05), self)
	lamp.rotation_degrees.x = 90.0
	lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var glow := OmniLight3D.new()
	glow.light_color = Palette.FIRE
	glow.light_energy = 0.12
	glow.omni_range = 0.13
	glow.light_specular = 0.0
	glow.position = at + Vector3(0.04, 0.045, 0.08)
	add_child(glow)
	_lamps[id] = [lamp, glow]

func _post() -> void:
	var sheet := Vector2(0.23, 0.13)
	_set._box("cab_buttons", POST + Vector3(0, 0, 0.035), Vector3(0.23, 0.085, 0.04), self, _part(sheet, Rect2(0, 0, 0.23, 0.085)))
	for i in 4:
		var deep := 0.012 if i != 1 else 0.005  # one is stuck pressed
		_set._box("cab_buttons", POST + Vector3(-0.081 + i * 0.054, -0.0025, 0.055 + deep * 0.5), Vector3(0.036, 0.036, deep), self, _part(sheet, Rect2(i * 0.05, 0.0865, 0.0445, 0.0435)))

func _pills() -> void:
	var sheet := Vector2(0.13, 0.095)
	_set._box("steel", PILLS + Vector3(0, -0.034, -0.005), Vector3(0.16, 0.007, 0.05), self)  # a rail somebody uses as a shelf
	var n := Node3D.new()
	n.position = PILLS
	n.rotation_degrees = Vector3(0, -9, -2)
	add_child(n)
	_set._box("cab_pills", Vector3.ZERO, Vector3(0.13, 0.06, 0.03), n, _part(sheet, Rect2(0, 0, 0.13, 0.06)))
	_set._quad("cab_pills", Vector3(-0.112, 0.012, 0.008), Vector3(0.1, -0.012, 0.0), Vector3(-0.004, -0.032, 0.002), n, _part(sheet, Rect2(0, 0.061, 0.13, 0.034)))

func _fuses() -> void:
	_set._box("cab_fuse", Vector3(0.002, -0.16, 0.036), Vector3(0.058, 0.058, 0.032), self, Rect2(0, 0, 0.5, 1))
	_set._box("cab_fuse", Vector3(-0.002, -0.246, 0.036), Vector3(0.06, 0.06, 0.032), self, Rect2(0.5, 0, 0.5, 1))
	# The fuse that burnt out, and what somebody put in instead: a bent nail
	_set._bar("cab_scale", Vector3(-0.012, -0.217, 0.054), Vector3(0.004, -0.244, 0.066), 0.0055, 0.0055, self)
	_set._bar("cab_scale", Vector3(0.004, -0.244, 0.066), Vector3(-0.003, -0.28, 0.054), 0.0055, 0.0055, self)
	_set._box("cab_scale", Vector3(-0.013, -0.215, 0.0535), Vector3(0.013, 0.004, 0.012), self)

func _make_door() -> void:
	_door = Node3D.new()
	_door.position = Vector3(0.25, 0.0, 0.165)
	add_child(_door)
	_set._box("cab_door", Vector3(-0.25, 0.0, 0.0), Vector3(0.5, 0.7, 0.014), _door)
	_set._quad("cab_door_in", Vector3(0.0, 0.35, -0.0085), Vector3(-0.5, 0, 0), Vector3(0, -0.7, 0), _door)
	sheet = Keys.new()
	sheet.position = Vector3(0.0, 0.0, -0.0105)
	sheet.rotation_degrees.y = 180.0  # its own x runs right as you read it
	_door.add_child(sheet)
	sheet.build(_set)
	_set._box("steel", Vector3(LATCH, -0.045, -0.018), Vector3(0.012, 0.05, 0.02), _door)  # the latch
	_tag = Node3D.new()  # a cardboard tag on a string, tied to the latch
	_tag.position = Vector3(LATCH, -0.03, -0.034)
	_door.add_child(_tag)
	_string = Node3D.new()
	_door.add_child(_string)
	_set._bar("tag", Vector3(LATCH, -0.028, -0.03), Vector3(LATCH - 0.075, -0.03, -0.034), 0.0025, 0.0025, _string)
	var r: Rect2 = Art.LABELS["back"]
	_set._bar("tag", Vector3(0.004, 0.0, 0), Vector3(-0.018, -0.02, 0), 0.0025, 0.0025, _tag)
	_set._quad("cab_labels", Vector3(-0.058, -0.0125, 0.002), Vector3(r.size.x, 0, 0), Vector3(0, -r.size.y, 0), _tag, _part(Art.LABEL_SHEET, r))
