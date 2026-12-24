# The props of the depot 6 halls wear photo surfaces (#499, #648): drums, benches, shelves, wheels, jacks, cans, beams...
# The builders say what a piece is ("drum side", "bench top" = a part of data/obj_sheets.json) and Depot6Merge gives every face its
# size, the place of each corner on it and the prop's own seed; shaders/prop_photo.gdshader lays photo states of wear over it.
# So all props share ONE material, and two drums side by side never look the same.
# Pictures: tools/bake_photo_props.py (props_*), bake_photo_rolling.py (rolling_*), bake_photo_gallery.py (gallery_*).
class_name Depot6PropPhoto
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const OBJ := "obj:hall_props"
const TEX := "res://textures/photo/"
const PIC := 256  # px of one picture, four in each file

static var _cfg := {}
static var _parts := {}  # part name -> number
static var _fams := {}   # picture name -> number
static var _own := PackedByteArray()  # 1 = the part wears the paint of its prop, not its own
static var _depot := PackedByteArray()  # 1 = everyday metal of the depot (#896), not a hall prop
static var _mat: ShaderMaterial

static func cfg() -> Dictionary:
	if _cfg.is_empty():
		_cfg = GameData.load_data("obj_sheets")
		for f: String in _cfg["pictures"]:
			_fams[f] = _fams.size()
		for p: String in _cfg["parts"]:
			_parts[p] = _parts.size()
			_own.append(1 if _cfg["parts"][p].get("paint", false) else 0)
			_depot.append(1 if _cfg["parts"][p].get("depot", false) else 0)
	return _cfg

static func part(name: String) -> int:
	cfg()
	if not _parts.has(name):
		push_error("Depot6PropPhoto: no part '%s' in obj_sheets.json" % name)
		return 0
	return _parts[name]

# Palette name -> "prop:<part>" for everything in the depot that brings no look of its own (#896).
static func depot() -> Dictionary:
	return cfg()["depot"]

static func is_depot(p: int) -> bool:
	return _depot[p] == 1

# Number of the prop's paint if this part wears it, else -1 (the shader then takes the part's own picture).
static func family(p: int, paint: String) -> float:
	cfg()
	return float(_fams[paint]) if paint != "" and _own[p] == 1 else -1.0

# Paint of a prop from its palette colour in the data, or one of the kind's own ("" = the parts decide).
static func paint_of(kind: String, colour: String, seed_01: float) -> String:
	var by: Dictionary = cfg()["paintByColour"]
	if by.has(colour):
		return String(by[colour])
	var l: Array = cfg()["paintByKind"].get(kind, [])
	return "" if l.is_empty() else String(l[mini(int(seed_01 * l.size()), l.size() - 1)])

static func material() -> ShaderMaterial:
	if _mat != null:
		return _mat
	cfg()
	_mat = load("res://materials/obj/hall_props.tres") as ShaderMaterial
	var imgs: Array[Image] = []
	for f: String in _cfg["pictures"]:
		var img := (load(TEX + f + ".png") as Texture2D).get_image()
		img.clear_mipmaps()
		for i in 4:
			var one := img.get_region(Rect2i((i % 2) * PIC, i / 2 * PIC, PIC, PIC))
			one.convert(Image.FORMAT_RGB8)
			one.generate_mipmaps()
			imgs.append(one)
	var stack := Texture2DArray.new()
	stack.create_from_images(imgs)
	_mat.set_shader_parameter("pics", stack)
	_mat.set_shader_parameter("masks", load(TEX + "wall_masks.png"))
	_mat.set_shader_parameter("marks", load(TEX + "props_marks.png"))
	var nums: Array[Vector4] = []
	var more: Array[Vector4] = []
	for p: String in _cfg["parts"]:
		var d: Dictionary = _cfg["parts"][p]
		nums.append(Vector4((_cfg["draws"] as Array).find(d.get("draw", "plain")), _fams[d["pic"]], float(d.get("rust", 1.0)), float(d.get("dirt", 0.0))))
		more.append(Vector4(float(d.get("size", 1.0)), float(d.get("pale", 0.0)), 1.0 if d.get("whole", false) else 0.0, 0.0))
	_mat.set_shader_parameter("part_a", nums)
	_mat.set_shader_parameter("part_b", more)
	for k: String in _cfg["wear"]:
		_mat.set_shader_parameter(k, float(_cfg["wear"][k]))
	return _mat
