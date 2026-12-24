# The lean-to on the allotments where you live (#830): puts its baked look on the site and adds what works in it: colliders, the
# paraffin lamp, the bed, the wardrobe and the chalk board. Bed and wardrobe are the cellar's own stations (bed_station.gd, stash_panel.gd): the same
# sleep, and the same stash, because the stash is in the save and not in a place. Home since #836.
# Numbers: data/plots/shelter.json. Called by plots_site.gd.
extends Node3D

const GameData := preload("res://scripts/game_data.gd")
const Pal := preload("res://scripts/palette.gd")
const BedStation := preload("res://scripts/bed_station.gd")
const StashPanel := preload("res://scripts/stash_panel.gd")
const ChalkBoard := preload("res://scripts/chalk_board.gd")
const LOOK := preload("res://places/plots/shelter_look.scn")
const SHADOWS := preload("res://scripts/plots/plots_layers.gd").LEAN_TO  # own render layer: only it throws its lamp's shadow (#1001)

var lamp: OmniLight3D
var lit := true  # from dusk to dawn (plots_daylight.gd, #979)

var _cfg: Dictionary
var _glass: StandardMaterial3D
var _noise := FastNoiseLite.new()
var _t := 0.0

static func build(site: Node3D) -> void:
	var s: Node3D = new()
	s.name = "Shelter"
	s._cfg = GameData.load_data("plots/shelter")
	s.transform = place(s._cfg)
	site.add_child(s)
	s._stations(site)

# From the shelter's own frame to the site's.
static func place(cfg: Dictionary) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(float(cfg["ry"]))), Vector3(cfg["at"][0], 0, cfg["at"][1]))

func _ready() -> void:
	var look := LOOK.instantiate()
	add_child(look)
	_own(look)
	_glass = (look.get_node("LampGlass") as MeshInstance3D).material_override as StandardMaterial3D
	for b: Dictionary in _cfg["bodies"]:
		_body(b)
	_lamp(_cfg["lamp"])

static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

static func _color(title: String) -> Color:
	return (Pal as GDScript).get_script_constant_map()[title]

func _body(b: Dictionary) -> void:
	var box := BoxShape3D.new()
	box.size = _v(b["box"])
	var shape := CollisionShape3D.new()
	shape.shape = box
	var body := StaticBody3D.new()
	body.name = String(b["name"])
	body.position = _v(b["at"])
	body.rotation_degrees.x = float(b.get("rx", 0.0))
	body.add_child(shape)
	add_child(body)

func _lamp(c: Dictionary) -> void:
	lamp = OmniLight3D.new()
	lamp.name = "Lamp"
	lamp.position = _v(c["at"])
	lamp.light_color = _color(c["color"])
	lamp.light_energy = float(c["light"]["energy"])
	lamp.omni_range = float(c["light"]["range"])
	lamp.omni_attenuation = float(c["light"]["attenuation"])
	lamp.light_specular = 0.0
	lamp.shadow_enabled = true  # the walls keep it in: outside only the gaps and the open front show it
	lamp.shadow_caster_mask = SHADOWS
	lamp.distance_fade_enabled = true
	lamp.distance_fade_begin = 45.0
	lamp.distance_fade_shadow = float(_cfg["small_things_m"])
	lamp.distance_fade_length = 10.0
	add_child(lamp)
	_noise.seed = int(_cfg["seed"])
	_noise.frequency = 1.0

# Both are children of the site, as in the cellar: they look for "Player" beside themselves.
func _stations(site: Node3D) -> void:
	var bed: Node3D = BedStation.new()
	bed.name = "Bed"
	bed.set("bed_centre", _v(_cfg["bed"]["at"]))
	bed.transform = transform
	site.add_child(bed)
	(bed.get_node("BedModel") as Node3D).visible = false  # the cellar's pallets; here an iron bed is baked into the look
	var stash: Node3D = StashPanel.new()
	stash.name = "Stash"
	stash.set("box_centre", _v(_cfg["stash"]["at"]))
	stash.transform = transform
	site.add_child(stash)
	var skin: StandardMaterial3D = null  # one greyed copy of the veneer, for the box and the doors only; the things inside keep theirs
	for mi: MeshInstance3D in (stash.get("cupboard") as Node3D).find_children("*", "MeshInstance3D", true, false):
		if skin == null:
			skin = mi.material_override.duplicate()
			skin.albedo_color = _color(_cfg["stash"]["tint"])
		mi.material_override = skin
	for g: GeometryInstance3D in bed.find_children("*", "GeometryInstance3D", true, false) + stash.find_children("*", "GeometryInstance3D", true, false):
		g.visibility_range_end = float(_cfg["small_things_m"])  # many small meshes: from across the garden nobody can tell the clock
	_own(bed)
	_own(stash)
	var board: Node3D = ChalkBoard.new()  # a room's vote for a raid is chalked here (#953), over where you wake
	board.name = "ChalkBoard"
	board.transform = transform * Transform3D(Basis.IDENTITY, _v(_cfg["chalk"]["at"]))
	site.add_child(board)
	(board.get_node("Patch") as GeometryInstance3D).visibility_range_end = float(_cfg["small_things_m"])

func _own(what: Node) -> void:
	for g: GeometryInstance3D in what.find_children("*", "GeometryInstance3D", true, false):
		g.layers |= SHADOWS

# A wick in a draught: it trembles, and now and then nearly goes out.
func _process(delta: float) -> void:
	var c: Dictionary = _cfg["lamp"]
	_t += delta
	var k := 1.0 + float(c["flicker"]) * _noise.get_noise_1d(_t * float(c["speed"]))
	k -= float(c["dip"]) * smoothstep(0.30, 0.55, _noise.get_noise_1d(1000.0 + _t * float(c["dips"]) * 4.0))
	lamp.light_energy = float(c["light"]["energy"]) * k
	lamp.visible = lit
	_glass.emission_energy_multiplier = k if lit else 0.0
