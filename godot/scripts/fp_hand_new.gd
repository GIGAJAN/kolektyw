# Puts the new hands and torch (#837, look sample) in the place of the old ones: data/player.json HANDS.model "old" (as before) or "new".
# The pack's rig (fp_arms.gd, fp_left_hand.gd) still decides where everything is: the torch, its lens, the fists and the arms stay where
# they were, only the model and the paint change. New are the right hand with the torch, the left hand with the bandage and the left hand
# empty (dropping away after a throw); the left hand's other grips and the hand that pushes doors are still the pack's.
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const HandMesh := preload("res://scripts/fp_hand_mesh.gd")
const TorchNew := preload("res://scripts/fp_torch_new.gd")
const SHEETS := {"right": "res://materials/hands/hand_right.png", "left": "res://materials/hands/hand_left.png"}
const LAYER := 1 << 19             # only the hands camera (player.gd)
const OPEN_FROM := 0.7             # the thrown thing has left the fingers: from here on it is the empty hand

static func on() -> bool:
	return String(GameData.load_data("player")["HANDS"].get("model", "old")) == "new"

static func pose(id: String) -> Dictionary:
	return (GameData.load_data("player")["HANDS"]["newHands"] as Dictionary).get(id, {})

static func skin(side: String) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(SHEETS[side]) as Texture2D
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR   # the frayed edge of the cuff
	m.roughness = 1.0
	m.metallic_specular = 0.0
	return m

static func _shown(mesh: Mesh, side: String) -> MeshInstance3D:
	var m := MeshInstance3D.new()
	m.name = "NewHand" + side.capitalize()
	m.mesh = mesh
	m.material_override = skin(side)
	m.layers = LAYER
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	return m

# ---- the torch hand ----

## Where the right hand is, in the skeleton's space, when it holds the torch lying at `centre` with its lens along `ahead` and the forearm
## comes from `from`. The hands are made as left ones: this one is mirrored.
static func right_at(centre: Vector3, ahead: Vector3, from: Vector3) -> Transform3D:
	var p := pose("torch")
	var mirror := Basis.from_scale(Vector3(-1, 1, 1))
	var along := mirror * HandMesh._v(p["along"]).normalized()
	var q := Basis(Quaternion(along, ahead))
	var arm := (q * mirror * HandMesh._v(p["arm"])).slide(ahead)
	q = Basis(ahead, arm.signed_angle_to(from.slide(ahead), ahead)) * q
	return Transform3D(q * mirror, centre - q * mirror * HandMesh._v(p["at"]))

## Swaps the hand and the torch of fp_arms.gd once it has placed them. Returns the new torch.
static func take_over_right(skel: Skeleton3D, torch: Node3D, axis: Array, from: Vector3) -> TorchNew:
	_without_right(skel)
	(skel.get_node("SleeveR") as Node3D).visible = false
	skel.add_child(_shown(HandMesh.mesh(pose("torch"), right_at(axis[0], axis[1], from)), "right"))
	(torch.get_node("Mesh") as Node3D).visible = false
	var t := TorchNew.new()
	torch.add_child(t)
	for m: MeshInstance3D in t.find_children("*", "MeshInstance3D", true, false):
		m.layers = LAYER
	return t

# The pack's arms are one mesh and its left one still pushes doors: only the right one's triangles go.
static func _without_right(skel: Skeleton3D) -> void:
	var mi := skel.find_children("*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	var arr := mi.mesh.surface_get_arrays(0)
	var bones: PackedInt32Array = arr[Mesh.ARRAY_BONES]
	var weights: PackedFloat32Array = arr[Mesh.ARRAY_WEIGHTS]
	var n := bones.size() / (arr[Mesh.ARRAY_VERTEX] as PackedVector3Array).size()
	var right := func(v: int) -> bool:
		var most := 0
		for k in n:
			if weights[v * n + k] > weights[v * n + most]:
				most = k
		var bind := bones[v * n + most]
		var b := mi.skin.get_bind_bone(bind)
		return String(skel.get_bone_name(b) if b >= 0 else mi.skin.get_bind_name(bind)).ends_with(".R")
	var tris: PackedInt32Array = arr[Mesh.ARRAY_INDEX]
	var kept := PackedInt32Array()
	for i in range(0, tris.size(), 3):
		if not right.call(tris[i]):
			kept.append_array([tris[i], tris[i + 1], tris[i + 2]])
	arr[Mesh.ARRAY_INDEX] = kept
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	mi.mesh = m

# ---- the second hand ----

var _hands := {}                   # what it holds ("open" = nothing) -> its mesh
var _old: Array[Node] = []

## Beside the pack's left hand; `skel` its skeleton.
func build_left(skel: Skeleton3D) -> void:
	_old = skel.find_children("*", "MeshInstance3D", true, false)
	for id: String in ["open", "bandage"]:
		var m := _shown(HandMesh.mesh(pose(id)), "left")
		m.visible = false
		skel.add_child(m)
		_hands[id] = m

## The hand holds `id` ("" = nothing), `open` 0..1 let go; `frame`: fp_left_hand.gd hand_frame().
func show_left(id: String, open: float, frame: Transform3D) -> void:
	var now := "open" if id == "" or open > OPEN_FROM else id
	for k: String in _hands:
		_hands[k].visible = k == now
		_hands[k].transform = frame
	for m: Node in _old:
		(m as MeshInstance3D).visible = not _hands.has(now)
