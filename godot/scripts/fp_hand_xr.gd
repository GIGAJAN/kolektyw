# Look sample (#837): the right hand on an external CC0 model (props/fp_hand_xr/, see CREDITS.txt there), shown instead of the pack's right
# hand when data/player.json HANDS.rightModel is "xr" ("old" = as before, nothing of this exists then). fp_arms.gd still decides where the
# torch, its lens and the light are; this only puts another fist and sleeve round the torch. The model comes with an open hand: the fist is
# made here by turning its bones, all numbers in HANDS.xrFist. Paint: tools/make_xr_hand_texture.gd.
# The hand's own space (metres): fingers to -z, thumb to y, the back of the hand to x.
extends Node3D

const GameData := preload("res://scripts/game_data.gd")
const Sleeve := preload("res://scripts/fp_sleeve.gd")
const MODEL := "res://props/fp_hand_xr/Hand_Nails_low_R.gltf"
const SHEET := "res://props/fp_hand_xr/hand_grimy.png"
const FINGERS := ["Index", "Middle", "Ring", "Little"]
const JOINTS := ["Proximal", "Intermediate", "Distal"]
const THUMB_BENDS := Vector3(-0.97010, 0.0, 0.24273)    # the thumb's joints turn about this (in their bone's space), the fingers' about z
const THUMB_ASIDE := Vector3(0.23115, 0.30509, 0.92384) # out of the thumb nail

var skel: Skeleton3D
var skin: MeshInstance3D

static func on() -> bool:
	return String(GameData.load_data("player")["HANDS"].get("rightModel", "old")) == "xr"

static func fist() -> Dictionary:
	return GameData.load_data("player")["HANDS"]["xrFist"]

static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

## Swaps the right hand of fp_arms.gd once it has placed it. `axis`: its [grip point, lens direction, ..] in the skeleton's space; `cloth`: the sheet with the sleeve on it.
func take_over(arms: Skeleton3D, axis: Array, cloth: Material, layer: int) -> void:
	name = "HandXr"
	arms.add_child(self)
	_without_right(arms)
	(arms.get_node("SleeveR") as Node3D).visible = false
	build(cloth)
	transform = place(axis[0], axis[1], Basis(Vector3.UP, PI))   # the pack's model looks the other way
	for m: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		m.layers = layer
		m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

## The posed hand and its sleeve, in the hand's own space.
func build(cloth: Material) -> void:
	var p := fist()
	var model := (load(MODEL) as PackedScene).instantiate()
	add_child(model)
	model.scale = Vector3.ONE * float(p["scale"])
	skel = model.find_children("*", "Skeleton3D", true, false)[0] as Skeleton3D
	skin = model.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var mat := StandardMaterial3D.new()   # the same as the pack's arms (fp_arms.gd)
	mat.albedo_texture = load(SHEET) as Texture2D
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	mat.roughness = 1.0
	mat.metallic_specular = 0.0
	skin.material_override = mat
	for i in 4:
		for j in 3:
			var q := Quaternion(Vector3.BACK, deg_to_rad(p["fingers"][i][j]))
			if j == 0:
				q = Quaternion(Vector3.RIGHT, deg_to_rad(p["splay"][i])) * q
			_turn(FINGERS[i] + "_" + JOINTS[j], q)
	var t: Array = p["thumb"]
	var bends := THUMB_BENDS.normalized()
	_turn("Thumb_Metacarpal", Quaternion(Vector3.UP, deg_to_rad(t[2])) * Quaternion(bends, deg_to_rad(t[1])) * Quaternion(THUMB_ASIDE.normalized(), deg_to_rad(t[0])))
	_turn("Thumb_Proximal", Quaternion(bends, deg_to_rad(t[3])))
	_turn("Thumb_Distal", Quaternion(bends, deg_to_rad(t[4])))
	var s: Dictionary = p["sleeve"]
	var m := MeshInstance3D.new()
	m.name = "SleeveXr"
	m.mesh = Sleeve.fitted(_v(s["wrist"]), _v(s["arm"]).normalized(), s["rings"], _v(s["size"]))
	m.material_override = cloth
	add_child(m)

func _turn(bone: String, by: Quaternion) -> void:
	var b := skel.find_bone(bone + "_R")
	skel.set_bone_pose_rotation(b, skel.get_bone_rest(b).basis.get_rotation_quaternion() * by)

## The hand's space -> the space `centre` and `ahead` are in: the torch lies in the fist with its grip point at `centre` and its lens along
## `ahead`, and the hand is rolled round it until the wrist points to xrFist.from; `view` turns that direction from view into this space.
static func place(centre: Vector3, ahead: Vector3, view := Basis.IDENTITY) -> Transform3D:
	var p := fist()
	var from := view * _v(p["from"])
	var along := _v(p["along"]).normalized()
	var q := Basis(Quaternion(along, ahead.normalized()))
	q = Basis(ahead.normalized(), (q * Vector3.BACK).slide(ahead.normalized()).signed_angle_to(from.slide(ahead.normalized()), ahead.normalized())) * q
	return Transform3D(q, centre - q * (_v(p["at"]) - along * float(p["slid"])))

# The pack's arms are one mesh and its left one still pushes doors: only the right one's triangles go.
static func _without_right(arms: Skeleton3D) -> void:
	var mi := arms.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var arr := mi.mesh.surface_get_arrays(0)
	var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var n := bones.size() / (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var tris: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var kept := PackedInt32Array()
	for i in range(0, tris.size(), 3):
		var most := 0
		for k in n:
			if weights[tris[i] * n + k] > weights[tris[i] * n + most]:
				most = k
		var bind := bones[tris[i] * n + most]
		var b := mi.skin.get_bind_bone(bind)
		if not String(arms.get_bone_name(b) if b >= 0 else mi.skin.get_bind_name(bind)).ends_with(".R"):
			kept.append_array([tris[i], tris[i + 1], tris[i + 2]])
	arr[Mesh.ARRAY_INDEX] = kept
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mi.mesh = m
