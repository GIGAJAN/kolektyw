# The watchman's hut by the gate of the allotments (#833): puts its baked look on the site and adds what works in it: colliders, the
# bulb, the telephone, and the wall map; and the radio under the lean-to. All three are the cellar's own stations (phone_station.gd,
# location_map.gd, radio_station.gd): the same numbers, the same news, the same trips. The cellar keeps its own.
# Numbers: data/plots/guardhouse.json. Called by plots_site.gd.
extends Node3D

const GameData := preload("res://scripts/game_data.gd")
const Pal := preload("res://scripts/palette.gd")
const Sheds := preload("res://scripts/plots/plots_sheds.gd")
const Shelter := preload("res://scripts/plots/plots_shelter.gd")
const PhoneStation := preload("res://scripts/phone_station.gd")
const LocationMap := preload("res://scripts/location_map.gd")
const RadioStation := preload("res://scripts/radio_station.gd")
const LOOK := preload("res://places/plots/guardhouse_look.scn")
const SHADOWS := preload("res://scripts/plots/plots_layers.gd").GUARDHOUSE  # own render layer: only it throws its lamp's shadow (#1001)

var lamp: OmniLight3D
var lit := true:  # from dusk to dawn (plots_daylight.gd, #979)
	set(on):
		lit = on
		if lamp != null:
			lamp.visible = on
			_glass.emission_energy_multiplier = 1.0 if on else 0.0
			_glass.albedo_color = _clear if on else Pal.CAB_GLASS

var _cfg: Dictionary
var _map: Node3D
var _phone: Node3D
var _glass: StandardMaterial3D
var _clear: Color  # the bulb as it is painted
var _noise := FastNoiseLite.new()
var _t := 0.0

static func build(site: Node3D) -> void:
	var s: Node3D = new()
	s.name = "Guardhouse"
	s._cfg = GameData.load_data("plots/guardhouse")
	s.transform = Sheds.place(s._cfg)
	site.add_child(s)
	s._stations(site)

func _ready() -> void:
	var look := LOOK.instantiate()
	add_child(look)
	for g: GeometryInstance3D in look.get_children():
		g.layers |= SHADOWS
	for b: Dictionary in _cfg["bodies"]:
		_body(b)
	_glass = (look.get_node("LampGlass") as MeshInstance3D).material_override as StandardMaterial3D
	_clear = _glass.albedo_color
	_lamp(_cfg["lamp"])

static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

func _body(b: Dictionary) -> void:
	var box := BoxShape3D.new()
	box.size = _v(b["box"])
	var shape := CollisionShape3D.new()
	shape.shape = box
	var body := StaticBody3D.new()
	body.name = String(b["name"])
	body.position = _v(b["at"])
	body.add_child(shape)
	add_child(body)

func _lamp(c: Dictionary) -> void:
	lamp = OmniLight3D.new()
	lamp.name = "Lamp"
	lamp.position = _v(c["at"])
	lamp.light_color = (Pal as GDScript).get_script_constant_map()[c["color"]]
	lamp.light_energy = float(c["light"]["energy"])
	lamp.omni_range = float(c["light"]["range"])
	lamp.omni_attenuation = float(c["light"]["attenuation"])
	lamp.light_specular = 0.0
	lamp.shadow_enabled = true  # the walls keep it in: outside only the door, the window and the mud before them show it
	lamp.shadow_caster_mask = SHADOWS
	add_child(lamp)
	_noise.seed = int(_cfg["seed"])
	_noise.frequency = 1.0

# All are children of the site, as in the cellar: they look for "Player" beside themselves. Each faces its own way in the cellar, so
# each is turned here as a whole: the telephone looks along its -x, the map along +z, the radio along +x.
func _stations(site: Node3D) -> void:
	_phone = PhoneStation.new()
	_phone.name = "Phone"
	_phone.set("phone_centre", _v(_cfg["phone"]["at"]))
	_phone.transform = transform
	site.add_child(_phone)
	_near_only(_phone, float(_cfg["seen_m"]["phone"]))
	_map = LocationMap.new()
	_map.name = "MapBoard"
	_map.transform = transform * Transform3D(Basis.IDENTITY, _v(_cfg["map"]["at"]))
	_map.set("max_distance", 0.0)
	site.add_child(_map)
	_near_only(_map, float(_cfg["seen_m"]["map"]))
	var r: Dictionary = _cfg["radio"]
	var radio: Node3D = RadioStation.new()
	radio.name = "Radio"
	radio.set("radio_pos", Vector3(0, float(r["high"]) + 0.15, 0))
	radio.transform = Shelter.place(GameData.load_data("plots/shelter")) * Transform3D(Basis(Vector3.UP, deg_to_rad(float(r["ry"]) - 90.0)), Vector3(r["at"][0], 0, r["at"][1]))
	site.add_child(radio)
	_near_only(radio, float(r["seen_m"]))

# Small meshes: from across the garden nobody can tell them, and they stand under a roof where neither moon nor bulb needs their shadow.
func _near_only(station: Node3D, metres: float) -> void:
	for g: GeometryInstance3D in station.find_children("*", "GeometryInstance3D", true, false):
		g.visibility_range_end = metres
		g.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

# In the hut, walls and all.
func inside(at: Vector3) -> bool:
	var p := to_local(at)
	return absf(p.x) < float(_cfg["size"][0]) * 0.5 and absf(p.z) < float(_cfg["size"][1]) * 0.5

func _cfg_at(station: Node3D) -> Vector3:
	return _v(_cfg["phone"]["at"]) if station == _phone else Vector3.ZERO

# From outside: nothing solid between the eye and the board (that is: through the doorway).
func _clear_to_map(eye: Vector3) -> bool:
	if eye.distance_to(_map.global_position) > float(_cfg["map"]["reach"]):
		return false
	var q := PhysicsRayQueryParameters3D.create(eye, _map.global_position + _map.global_basis.z * 0.05, 1)
	var p := get_parent().get_node_or_null("Player") as CollisionObject3D
	if p != null:
		q.exclude = [p.get_rid()]
	return get_world_3d().direct_space_state.intersect_ray(q).is_empty()

# Is there a door or a window between the eye and a thing in the hut? Behind a wall it is not worth drawing.
func _seen(eye: Vector3, what: Vector3) -> bool:
	if inside(eye):
		return true
	var a := to_local(eye)
	var b := to_local(what)
	var front := float(_cfg["size"][1]) * 0.5
	if a.z <= front:
		return false
	var x := lerpf(b.x, a.x, (front - b.z) / (a.z - b.z))  # where the line of sight goes through the front wall; 0.7 = half of the map
	return x > float(_cfg["door"]["x"][0]) - 0.7 and x < float(_cfg["window"]["x"][1]) + 0.7

func _process(delta: float) -> void:
	var cam := get_viewport().get_camera_3d()
	if cam == null:
		return
	# The map asks only how far you are and where you look; in the cellar there is earth behind it, here the walls have to be asked.
	# And not while E already means something else (the telephone is near the line of sight from the doorway).
	var p := get_parent().get_node_or_null("Player")
	var taken: bool = p != null and p.get("aimed") != null
	_map.set("max_distance", float(_cfg["map"]["reach"]) if not taken and (inside(cam.global_position) or _clear_to_map(cam.global_position)) else 0.0)
	for one in [_phone, _map]:
		one.visible = _seen(cam.global_position, one.to_global(_cfg_at(one)))
	if not lit:
		return
	_t += delta
	var c: Dictionary = _cfg["lamp"]
	var k := 1.0 - float(c["dip"]) * smoothstep(0.30, 0.55, _noise.get_noise_1d(_t * float(c["dips"]) * 4.0)) * (0.7 + 0.6 * absf(_noise.get_noise_1d(500.0 + _t * float(c["speed"]))))
	lamp.light_energy = float(c["light"]["energy"]) * k
	# Every big mesh of the garden that a lamp with shadows touches is drawn once more. So from afar the bulb lights only the hut itself,
	# without shadows: the outsides of its walls face away from it, nothing shows through. At the door it lights the mud, your hands and all.
	var near := cam.global_position.distance_to(lamp.global_position) < float(_cfg["near_m"])
	lamp.shadow_enabled = near
	lamp.light_cull_mask = 0xFFFFFFFF if near else SHADOWS
	_glass.emission_energy_multiplier = k
