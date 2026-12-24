# Photo surfaces inside the depot 6 office: oil paint and whitewash coming off the grey brick, tiles in the WC, boards, lino, concrete and
# ceilings. No new pictures: the ones of the wagon hall and of the old huts, with their shaders (shaders/hall_*_photo.gdshader).
# Only materials and flat quads, nothing solid. Numbers: office.json "skin".
class_name Depot6OfficeSkin
extends RefCounted

const TEX := "res://textures/photo/"
const WALL := preload("res://shaders/hall_wall_photo.gdshader")
const FLOOR := preload("res://shaders/hall_concrete_photo.gdshader")
const PLASTER := ["hall_plaster_pale", "hall_plaster_base", "hall_plaster_grime", "hall_plaster_soot", "hall_plaster_damp"]
const PAINT := ["hall_paint_clean", "hall_paint_worn", "hall_paint_dirty"]
const TILES := ["hall_plaster_pale", "hall_plaster_base", "hall_plaster_grime"]
const BRICK := ["wall_grey_clean", "wall_grey_soot1", "wall_grey_soot3", "wall_grey_damp1"]
const FLOORS := {  # the five states of the floor shader, dry to filthy; "name:n" = quarter n of a four-in-one picture
	"boards": ["old_floor:0", "old_floor:0", "old_floor:0", "old_floor:1", "old_floor:2"],
	"lino": ["old_felt:1", "old_felt:1", "old_felt:1", "old_felt:1", "old_felt:0"],
	"cloth": ["rolling_red:0", "rolling_red:0", "rolling_red:0", "rolling_red:0", "rolling_red:2"],  # sofas and rugs
	"concrete": ["hall_floor_dry", "hall_floor_dry", "hall_floor_base", "hall_floor_grime", "hall_floor_grime"],
}

static func setup(d: Dictionary) -> void:
	var k: Dictionary = d["skin"]
	_wall("office_wall", PAINT, k["wall"])
	_wall("office_tiles", TILES, k["tiles"])
	_wall("office_ceiling", PAINT, k["ceiling"])
	for f: String in FLOORS:
		_material("office_" + f, FLOOR, {"states": FLOORS[f]}, k["floor"])

# Surfaces of another building with the same pictures -> materials "layer:<name>". skin.walls {name: {paint: "oil" / "tiles", numbers,
# room_x: opposite walls read other pieces of the wear}}, skin.floors {name: {picture: one of FLOORS, numbers}}.
static func walls(d: Dictionary) -> void:
	var skin: Dictionary = d.get("skin", {})
	var list: Dictionary = skin.get("walls", {})
	for name: String in list:
		_wall(name, TILES if list[name]["paint"] == "tiles" else PAINT, list[name]["numbers"])
		if list[name].has("room_x"):
			var m: ShaderMaterial = Depot6Merge._materials["layer:" + name]
			m.set_shader_parameter("rooms", 1)
			m.set_shader_parameter("room_x", Depot6RoomSkin._eight(PackedVector2Array([Vector2(list[name]["room_x"][0], list[name]["room_x"][1])])))
			m.set_shader_parameter("room_wear", Depot6RoomSkin._eight(PackedVector4Array([Vector4.ZERO])))
	var floors: Dictionary = skin.get("floors", {})
	for name: String in floors:
		_material(name, FLOOR, {"states": FLOORS[floors[name]["picture"]]}, floors[name]["numbers"])

# Its floors and ceilings: skin.flats [{place, look, y, down, rects [[x0, x1, z0, z1]]}]. Returns how many floors were laid.
static func flats(zone_of: Callable, d: Dictionary) -> int:
	var laid := 0
	for f: Dictionary in (d.get("skin", {}) as Dictionary).get("flats", []):
		var down: bool = f.get("down", false)
		for r: Array in f["rects"]:
			_flat(zone_of.call(String(f["place"])), r + [f["y"]], Vector3.DOWN if down else Vector3.UP, "layer:" + String(f["look"]))
			laid += 0 if down else 1
	return laid

# The key a colour of office.json is drawn with. Other buildings lay their floors with Depot6Office too and have no "skin".
static func key(d: Dictionary, colour: String) -> String:
	return String(((d.get("skin", {}) as Dictionary).get("keys", {}) as Dictionary).get(colour, colour))

# Concrete under the ground floor (the yard's ground runs through the building) and plaster under every slab.
static func quads(z: Depot6Zone, d: Dictionary) -> void:
	for f in d["skin"]["slabs"]:
		_flat(z, f, Vector3.UP, "layer:office_concrete")
	for f in d["skin"]["ceilings"]:
		_flat(z, f, Vector3.DOWN, "layer:office_ceiling")

static func _flat(z: Depot6Zone, f: Array, n: Vector3, colour: String) -> void:
	var y := float(f[4])
	z.tri(Vector3(f[0], y, f[2]), Vector3(f[1], y, f[2]), Vector3(f[1], y, f[3]), n, colour)
	z.tri(Vector3(f[0], y, f[2]), Vector3(f[1], y, f[3]), Vector3(f[0], y, f[3]), n, colour)

static func _wall(name: String, paint: Array, numbers: Dictionary) -> void:
	_material(name, WALL, {"plaster": PLASTER, "paint": paint, "under": BRICK}, numbers)

static func _material(name: String, shader: Shader, pics: Dictionary, numbers: Dictionary) -> void:
	if Depot6Merge._materials.has("layer:" + name):
		return
	var m := ShaderMaterial.new()
	m.shader = shader
	for p: String in pics:
		m.set_shader_parameter(p, (pics[p] as Array).map(_picture))
	m.set_shader_parameter("masks", load(TEX + "wall_masks.png"))
	m.set_shader_parameter("hall_masks", load(TEX + "hall_masks.png"))
	for k: String in numbers:
		m.set_shader_parameter(k, float(numbers[k]))
	Depot6Merge._materials["layer:" + name] = m

static var _quarters := {}

static func _picture(name: String) -> Texture2D:
	if not name.contains(":"):
		return load(TEX + name + ".png")
	if not _quarters.has(name):
		var src := (load(TEX + name.get_slice(":", 0) + ".png") as Texture2D).get_image()
		src.clear_mipmaps()
		src.convert(Image.FORMAT_RGB8)
		var q := int(name.get_slice(":", 1))
		var one := Image.create_empty(512, 512, false, Image.FORMAT_RGB8)
		for i in 4:  # the quarter fills a whole picture, so the scale stays 64 pixels per metre
			one.blit_rect(src, Rect2i((q % 2) * 256, q / 2 * 256, 256, 256), Vector2i((i % 2) * 256, i / 2 * 256))
		one.generate_mipmaps()
		_quarters[name] = ImageTexture.create_from_image(one)
	return _quarters[name]
