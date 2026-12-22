# The second box under the settings cabinet (#672): the comfort settings (against motion sickness) as more block electrics.
# A cockerel knob over a dial whose black wedge grows (head bob), a clamp on a notched brass bar (field of view), five breakers
# (right = on, their lamp burns). Its flap falls open when you come down to it. Pictures: title_cabinet_more_art.gd.
# Local space: the middle of the box's back is 0, x right, y up, z out of the wall.
extends "res://scripts/title_cabinet_part.gd"

const Art := preload("res://scripts/title_cabinet_more_art.gd")
const KNOB := Vector3(-0.13, 0.156, 0.032)       # middle of the dial's face
const BAR := Vector3(0.212, 0.126, 0.05)         # middle of the notched bar
const BREAKERS := {"tilt": -0.022, "sprintFov": -0.071, "landDip": -0.12, "dot": -0.169, "fullscreen": -0.218}  # heights
const BREAKER_X := -0.186
const THROW := 0.0205                            # the lever goes this far to each side
const TAG := Vector3(-0.292, 0.12, 0.15)
const PLATES := {  # middles of the labels
	"headBob": Vector3(-0.13, 0.0375, 0.036), "fov": Vector3(0.066, 0.0525, 0.036), "tilt": Vector3(0.0655, -0.022, 0.03),
	"sprintFov": Vector3(0.06, -0.071, 0.031), "landDip": Vector3(0.0625, -0.12, 0.03), "dot": Vector3(0.045, -0.169, 0.031),
	"fullscreen": Vector3(0.05, -0.218, 0.03),
}

var _inside: Node3D    # not drawn while the flap is shut
var _flap: Node3D
var _tag: Node3D
var _knob: Node3D
var _clamp: Node3D
var _levers := {}
var _lamps := {}
var _dark: Material
var _lit: Material

func build(from: Node3D) -> void:
	_set = from
	_dark = _set._glow(Palette.EYE_VEIN_DARK.darkened(0.45))
	_lit = _set._glow(Palette.FIRE)
	_inside = Node3D.new()
	add_child(_inside)
	_set._quad("cmf_in", Vector3(-0.25, 0.25, 0.02), Vector3(0.5, 0, 0), Vector3(0, -0.5, 0), _inside)
	for x: float in [-0.25, 0.25]:
		_set._box("cab_side", Vector3(x, 0.0, 0.065), Vector3(0.012, 0.51, 0.13), self)
	for y: float in [-0.25, 0.25]:
		_set._box("cab_side", Vector3(0.0, y, 0.065), Vector3(0.51, 0.012, 0.13), self, Rect2(0, 0.3, 1, 0.2))
	_head_bob()
	_view_angle()
	var i := 0
	for id: String in BREAKERS:
		_breaker(id, i)
		i += 1
	for id: String in PLATES:
		_plate("cmf_labels", Art.LABELS[id], Art.LABEL_SHEET, PLATES[id], _inside, {"headBob": -1.1, "fov": 1.4, "tilt": 0.5, "sprintFov": -0.6, "landDip": 0.4, "dot": -0.9, "fullscreen": 0.7}[id])
	_flap = Node3D.new()  # hinged at the bottom
	_flap.position = Vector3(0.0, -0.25, 0.134)
	add_child(_flap)
	_set._box("cab_door", Vector3(0.0, 0.25, 0.005), Vector3(0.5, 0.5, 0.01), _flap, Rect2(0, 0.28, 1, 0.71))
	_set._quad("cmf_flap_in", Vector3(-0.25, 0.0, -0.0015), Vector3(0.5, 0, 0), Vector3(0, 0.5, 0), _flap)  # reads right way up once it hangs open
	_tag = Node3D.new()  # hangs on a nail in the side of the box
	_tag.position = TAG
	add_child(_tag)
	var r: Rect2 = Art.LABELS["back"]
	_set._bar("steel", Vector3(-0.25, TAG.y + 0.028, 0.115), Vector3(-0.292, TAG.y + 0.03, 0.15), 0.004, 0.004, self)
	_set._bar("tag", Vector3(0.0, 0.03, 0.0), Vector3(0.0, -0.008, 0.0), 0.0025, 0.0025, _tag)
	_set._quad("cmf_labels", Vector3(-r.size.x * 0.5, 0.0, 0.002), Vector3(r.size.x, 0, 0), Vector3(0, -r.size.y, 0), _tag, _part(Art.LABEL_SHEET, r))
	_tag.rotation_degrees.z = -3.0
	open(0.0)

# 0 = the flap is shut, 1 = it hangs down.
func open(k: float) -> void:
	_flap.rotation_degrees.x = 174.0 * k * k
	_tag.visible = k > 0.0
	_inside.visible = k > 0.0

func _pose(id: String) -> void:
	var t: float = _shown[id]
	match id:
		"headBob": _knob.rotation_degrees.z = lerpf(Art.KNOB["swing"], -Art.KNOB["swing"], t)
		"fov": _clamp.position.y = BAR.y + lerpf(-Art.RUN, Art.RUN, t)
		_:
			_levers[id].position.x = BREAKER_X + lerpf(-THROW, THROW, t)
			var on := t > 0.9
			_lamps[id][0].material_override = _lit if on else _dark
			_lamps[id][1].visible = on

func controls() -> Array:
	var dial := PackedVector3Array()
	for i in 25:
		var a := deg_to_rad(lerpf(-Art.KNOB["swing"], Art.KNOB["swing"], i / 24.0))
		dial.append(_out(KNOB + Vector3(sin(a) * 0.055, cos(a) * 0.055, 0.02)))
	var list := [
		{"id": "headBob", "kind": "dial", "at": KNOB + Vector3(0, -0.03, 0.01), "half": Vector2(0.1, 0.115), "track": dial, "grab": 0.06},
		{"id": "fov", "kind": "dial", "at": Vector3(0.12, BAR.y, 0.05), "half": Vector2(0.12, 0.115), "grab": 0.06,
			"track": PackedVector3Array([_out(BAR + Vector3(0, -Art.RUN, 0.02)), _out(BAR + Vector3(0, Art.RUN, 0.02))])},
	]
	for id: String in BREAKERS:
		list.append({"id": id, "kind": "toggle", "at": Vector3(0.0, BREAKERS[id], 0.05), "half": Vector2(0.24, 0.024), "aim": _out(Vector3(-0.15, BREAKERS[id], 0.05))})
	list.append({"id": "back", "kind": "button", "at": TAG + Vector3(0, -0.04, 0), "half": Vector2(0.04, 0.045)})
	return _finish_list(list, PLATES, Art.LABELS, {"back": _out(TAG + Vector3(0, -0.044, 0.002))})

# ---- the things ----

func _head_bob() -> void:
	_set._quad("cmf_dial", KNOB + Vector3(-0.085, 0.085, 0.0), Vector3(0.17, 0, 0), Vector3(0, -0.17, 0), _inside)
	_set._cyl(0.03, 0.016, _set._mat("cab_bake"), KNOB + Vector3(0, 0, 0.008), _inside).rotation_degrees.x = 90.0
	_knob = Node3D.new()
	_knob.position = KNOB + Vector3(0, 0, 0.024)
	_inside.add_child(_knob)
	_set._box("cmf_knob", Vector3(0.0, 0.006, 0.0), Vector3(0.022, 0.06, 0.022), _knob)
	var st: SurfaceTool = _set._st()  # the pointed end
	for p: Vector3 in [Vector3(-0.011, 0.036, 0.011), Vector3(0.0, 0.047, 0.002), Vector3(0.011, 0.036, 0.011)]:
		st.set_normal(Vector3.BACK)
		st.set_uv(Vector2(0.1, 0.5))
		st.add_vertex(p)
	_set._mesh(st, _set._mat("cmf_knob"), _knob)
	st = _set._st()  # the red mark that says where it stands, as on the slider above
	_set._face(st, Vector3(-0.0022, 0.036, 0.0115), Vector3(0.0044, 0, 0), Vector3(0, -0.03, 0))
	_set._mesh(st, _set._glow(Palette.EYE_VEIN), _knob)

func _view_angle() -> void:
	# A choke somebody wound new, its taps led to the bar
	_set._box("cmf_core", Vector3(0.068, 0.17, 0.05), Vector3(0.118, 0.1, 0.05), _inside)
	_set._quad("cmf_scale", Vector3(0.143, BAR.y + 0.118, 0.052), Vector3(0.056, 0, 0), Vector3(0, -0.236, 0), _inside)
	for y: float in [-0.112, 0.112]:
		_set._box("cab_bake", Vector3(BAR.x, BAR.y + y, 0.036), Vector3(0.026, 0.014, 0.034), _inside)
	_set._box("cmf_bar", BAR, Vector3(0.013, 0.236, 0.007), _inside)
	_clamp = Node3D.new()
	_clamp.position = BAR
	_inside.add_child(_clamp)
	_set._box("cab_copper", Vector3(0.002, 0.0, 0.01), Vector3(0.034, 0.024, 0.024), _clamp)
	_set._quad("cab_copper", Vector3(-0.031, 0.0045, 0.012), Vector3(0.018, 0, 0), Vector3(0, -0.009, 0), _clamp)
	var st: SurfaceTool = _set._st()  # and its red mark
	_set._face(st, Vector3(-0.031, 0.0014, 0.0226), Vector3(0.053, 0, 0), Vector3(0, -0.0032, 0))
	_set._mesh(st, _set._glow(Palette.EYE_VEIN), _clamp)

func _breaker(id: String, i: int) -> void:
	var y: float = BREAKERS[id]
	_set._box("cmf_breaker", Vector3(BREAKER_X, y, 0.036), Vector3(0.1, 0.045, 0.032), self, Rect2(0, (i % 4) * 0.25, 1, 0.25))
	var l := Node3D.new()
	l.position = Vector3(BREAKER_X, y, 0.052)
	_inside.add_child(l)
	_set._box("cmf_lever", Vector3(0, 0, 0.009), Vector3(0.018, 0.034, 0.02), l, Rect2((i % 4) * 0.25, 0, 0.25, 1))
	_levers[id] = l
	var lamp: MeshInstance3D = _set._cyl(0.0075, 0.012, null, Vector3(-0.123, y + 0.01, 0.044), _inside)
	lamp.rotation_degrees.x = 90.0
	lamp.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var glow := OmniLight3D.new()
	glow.light_color = Palette.FIRE
	glow.light_energy = 0.1
	glow.omni_range = 0.09
	glow.light_specular = 0.0
	glow.position = Vector3(-0.123, y + 0.01, 0.07)
	_inside.add_child(glow)
	_lamps[id] = [lamp, glow]
