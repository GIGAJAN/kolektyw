# The allotment garden (#828, stage 2 of the new base #825): the whole site. Mud, plots, paths, fence, gate, sheds, well, the dark wood round it.
# Open it: F9 in the game (data/samples.json), `godot --path godot res://scenes/places/plots.tscn`, or F6 on the scene in the editor.
# Home (#836), and the game's first scene: not a raid (no guards, clock or loot). You wake under the lean-to. Numbers: data/plots/site.json. The look is baked (tools/bake_plots_site.py, tools/build_plots_site.gd); this
# script adds what the data places: colliders, the one weak lamp by the gate, the wood, the moon, the spawn, the bike, and depot 6's fat pixels.
extends Node3D

const GameData := preload("res://scripts/game_data.gd")
const Pal := preload("res://scripts/palette.gd")
const RetroPass := preload("res://scripts/retro_pass.gd")
const RideBike := preload("res://scripts/ride_bike.gd")
const BikePark := preload("res://scripts/bike_park.gd")
const PickupSpawner := preload("res://scripts/pickup_spawner.gd")
const Shelter := preload("res://scripts/plots/plots_shelter.gd")  # where you live (#830)
const Sheds := preload("res://scripts/plots/plots_sheds.gd")  # where you burn and strip cables (#832)
const Build := preload("res://scripts/plots/plots_build.gd")  # the ruin with a price, and the shed you put up there (#834)
const Guardhouse := preload("res://scripts/plots/plots_guardhouse.gd")  # the telephone, the map, the radio (#833)
const ElevatorSite := preload("res://scripts/plots/plots_elevator.gd")  # the space elevator (#831)
const Daylight := preload("res://scripts/plots/plots_daylight.gd")  # night, dawn, day, dusk by the game clock (#979)
const PlotsCart := preload("res://scripts/plots/plots_cart.gd")  # the wreck of the scrap cart and its repair (#852)
const PlotsHeat := preload("res://scripts/plots/plots_heat.gd")  # who watches when Heat rises, and the raid (#835)
const WoodWall := preload("res://scripts/plots/plots_wood_wall.gd")  # the edge of the wood stops you (#1189)
const GATE_LAMP := preload("res://scripts/plots/plots_layers.gd").GATE_LAMP  # own render layer: the gate lamp shadows only what stands by it (#1010)
const PLACE_ID := "plots"  # the id on the map (data/travel_places.json): things dropped on the ground here are kept by it

var _cfg: Dictionary

func _ready() -> void:
	_cfg = GameData.load_data("plots/site")
	var we := $WorldEnvironment as WorldEnvironment
	we.environment = we.environment.duplicate(true)  # the light changes with the hour (#979): the next visit must not start from this one's
	_body("GroundBody", _box(Vector3(110, 1, 200)), Transform3D(Basis.IDENTITY, Vector3(0, -0.5, 45)))  # further to the south: the old road (#1189)
	get_node("GroundBody").set_meta("surface", "dirt")  # bare earth (#1242): steps, thrown things and what guards hear
	_fence()
	_gate_leaves()
	WoodWall.build(self, _cfg)
	_things()
	LampPost.build(self, _cfg["lamp"])
	_night()
	DarkEdge.build(self, _cfg["edge"], ($WorldEnvironment as WorldEnvironment).environment)
	_spawn()
	_moon()
	_glow()
	_retro()
	_bike()
	Shelter.build(self)
	Sheds.build(self)
	Build.build(self)
	PlotsCart.build(self)
	Guardhouse.build(self)
	ElevatorSite.build(self)
	Daylight.build(self, _cfg)
	PlotsHeat.build(self)
	_gate_lamp_shadows()
	_drops()

# The lamp by the gate lights the ground about 7 m round its post, but its shadow map took in the whole garden (#1010).
func _gate_lamp_shadows() -> void:
	(get_node("LampPost/Light") as Light3D).shadow_caster_mask = GATE_LAMP
	for path: String in _cfg["lamp"]["shadowOf"]:
		var top := get_node(path)
		for g: Node in [top] + top.find_children("*", "GeometryInstance3D", true, false):
			if g is GeometryInstance3D:
				(g as GeometryInstance3D).layers |= GATE_LAMP
	get_tree().node_added.connect(_raid_shadow)

# The militia are built when their raid begins, and they walk in right under the lamp: their shadows go with them.
func _raid_shadow(n: Node) -> void:
	if n is GeometryInstance3D and get_node("PoliceRaid").is_ancestor_of(n):
		(n as GeometryInstance3D).layers |= GATE_LAMP

# Walls on the line of the wire, higher than anybody jumps from a barrel or a compost heap; the south one has a hole
# where the gate stands open (#1189).
func _fence() -> void:
	var f: Dictionary = _cfg["fence"]
	var half := Vector2(f["half"][0], f["half"][1])
	var h := float(f["body"])
	_body("FenceNorth", _box(Vector3(half.x * 2.0 + 0.6, h, 0.6)), Transform3D(Basis.IDENTITY, Vector3(0, h * 0.5, -half.y - 0.1)))
	for s: float in [-1.0, 1.0]:
		_body("FenceEast" if s > 0.0 else "FenceWest", _box(Vector3(0.6, h, half.y * 2.0 + 0.6)), Transform3D(Basis.IDENTITY, Vector3(s * (half.x + 0.1), h * 0.5, 0)))
		var post := float(f["gate"][0]) + s * float(f["gate"][1]) * 0.5
		var corner := s * (half.x + 0.3)
		_body("FenceSouthEast" if s > 0.0 else "FenceSouth", _box(Vector3(absf(corner - post), h, 0.6)), Transform3D(Basis.IDENTITY, Vector3((corner + post) * 0.5, h * 0.5, half.y + 0.1)))

# The two open leaves are solid where they are drawn (tools/bake_plots_site.py: hung on the ends of the gap, turned by ry).
func _gate_leaves() -> void:
	var g: Dictionary = _cfg["gate"]
	var gap: Array = _cfg["fence"]["gate"]
	var leaf := float(g["leaf"])
	var h := float(g["body"][1])
	for i in 2:
		var hinge := Vector3(float(gap[0]) + (i - 0.5) * float(gap[1]), h * 0.5, float(_cfg["fence"]["half"][1]))
		var turn := Basis(Vector3.UP, deg_to_rad(float(g["ry"][i])))
		_body("GateLeaf%d" % i, _box(Vector3(leaf, h, float(g["body"][0]))), Transform3D(turn, hinge + turn.x * leaf * 0.5))

func _things() -> void:
	var i := 0
	for t: Dictionary in _cfg["things"]:
		if not t.has("body"):
			continue
		var b: Dictionary = t["body"]
		var off: Array = b.get("off", [0.0, 0.0])
		var tilt: Array = b.get("tilt", [0.0, 0.0])
		var at := Transform3D(Basis(Vector3.UP, deg_to_rad(float(t.get("ry", 0.0)))) * Basis(Vector3.RIGHT, deg_to_rad(float(tilt[0]))) * Basis(Vector3.BACK, deg_to_rad(float(tilt[1]))), Vector3(t["at"][0], 0, t["at"][1]))
		at = at * Transform3D(Basis(Vector3.UP, deg_to_rad(float(b.get("ry", 0.0)))), Vector3(off[0], 0, off[1]))
		var shape: Shape3D
		var h: float
		if b.has("box"):
			h = float(b["box"][1])
			shape = _box(Vector3(b["box"][0], h, b["box"][2]))
		else:
			h = float(b["post"][1])
			shape = CylinderShape3D.new()
			(shape as CylinderShape3D).radius = float(b["post"][0])
			(shape as CylinderShape3D).height = h
		_body("Thing%d_%s" % [i, t.get("piece", t["set"])], shape, at * Transform3D(Basis.IDENTITY, Vector3(0, h * 0.5, 0)))
		i += 1

func _box(size: Vector3) -> BoxShape3D:
	var s := BoxShape3D.new()
	s.size = size
	return s

func _body(title: String, shape: Shape3D, at: Transform3D) -> void:
	var c := CollisionShape3D.new()
	c.shape = shape
	var body := StaticBody3D.new()
	body.name = title
	body.transform = at
	body.add_child(c)
	add_child(body)

func _spawn() -> void:
	var s: Dictionary = _cfg["spawn"]
	var t := Transform3D(Basis(Vector3.UP, deg_to_rad(float(s["ry"]))), Vector3(s["at"][0], s["at"][1], s["at"][2]))
	($Spawn as Marker3D).transform = t
	($Player as Node3D).transform = t

func _color(title: String) -> Color:
	return (Pal as GDScript).get_script_constant_map()[title]

# This place only (#949): a little more cold light from the open sky than over depot 6, so that you can find your way without the torch.
func _night() -> void:
	var n: Dictionary = _cfg["night"]
	var env := ($WorldEnvironment as WorldEnvironment).environment
	env.ambient_light_color = _color(n["sky"]["color"])
	env.ambient_light_energy = float(n["sky"]["energy"])
	env.fog_light_color = _color(n["fog"]["color"]) * float(n["fog"]["share"])
	env.fog_depth_begin = float(n["fog"]["begin"])

# A town far away behind the wood and the chimney: a dull stain low in the sky. It is only seen, it lights nothing.
func _glow() -> void:
	var g: Dictionary = _cfg["night"]["glow"]
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in 17:
		var a := deg_to_rad(float(g["yaw"]) + (i / 16.0 - 0.5) * float(g["wide"]))
		for top in 2:
			st.set_uv(Vector2(i / 16.0, 1.0 - top))
			st.add_vertex(Vector3(-sin(a) * float(g["away"]), float(g["high"]) * top, -cos(a) * float(g["away"])))
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/plots_glow.gdshader")
	mat.set_shader_parameter("color", _color(g["color"]))
	mat.set_shader_parameter("strength", float(g["strength"]))
	var mi := MeshInstance3D.new()
	mi.name = "FarGlow"
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

# The same moon as over depot 6, standing where it stood in the accepted sample.
func _moon() -> void:
	Depot6Moon.apply(self)
	var m: Dictionary = _cfg["moon"]
	var yaw := deg_to_rad(float(m["yaw"]))
	var up := deg_to_rad(float(m["height"]))
	var to := Vector3(-sin(yaw) * cos(up), sin(up), -cos(yaw) * cos(up))
	($Moon as Node3D).basis = Basis.looking_at(-to)
	($Moon as DirectionalLight3D).light_energy *= float(_cfg["night"]["moon"])
	(($WorldEnvironment as WorldEnvironment).environment.sky.sky_material as ShaderMaterial).set_shader_parameter("moon_dir", to)

# Depot 6's pixel size and colour steps (data/retro.json gives them by scene name; this scene borrows that entry).
func _retro() -> void:
	var r := RetroPass.new()
	r.name = "RetroPass"
	add_child(r)
	var cfg := RetroPass.for_place(GameData.load_data("retro")["RETRO"], "depot6")
	r.set("_cfg", cfg)
	var mat := r.get("_mat") as ShaderMaterial
	mat.set_shader_parameter("levels", float(cfg["levels"]))
	mat.set_shader_parameter("strength", float(cfg["dither"]))
	r.call("_apply")

# The bike by the gate: solid, and E sits you on it (#1178, ride_bike.gd builds "Vehicle", "VehicleLook" and "BikeRide").
# It was a door home until the plots became home (#836) and that door only loaded this place again.
func _bike() -> void:
	var v: Dictionary = _cfg["vehicle"]
	var spot := Transform3D(Basis(Vector3.UP, deg_to_rad(float(v["yaw"]))), Vector3(v["at"][0], 0, v["at"][1]))
	# The bike's place is not saved, the cart's is: if the cart was left on the bike's spot, the bike stands a little further up the path.
	var gs := get_node_or_null("/root/GameState")
	if gs != null and bool(gs.state.get("cart_repaired", false)):
		spot = BikePark.clear_of_cart(spot, (gs.state.get("cart", {}) as Dictionary).get(PLACE_ID, {}))
	RideBike.stand(self, spot)

# The site has no floor items of its own; this only puts back what you dropped here on an earlier visit.
func _drops() -> void:
	var drops := PickupSpawner.new()
	drops.name = "Pickups"
	drops.place_id = PLACE_ID
	add_child(drops)
