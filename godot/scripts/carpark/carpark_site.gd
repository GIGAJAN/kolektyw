# The night car park, third raid place (#861, stage 2 of #859): 70 x 45 m behind a housing estate, the accepted sample's corner at its south-west end.
# Looks: places/carpark/site_look.scn (baked, tools/build_carpark_site.gd). This script adds what data/carpark/site.json places: lamps, dark edge with the
# panel blocks, ground further out, colliders, the vehicle and the way home. The converters under the workable cars: catalytic_car.gd (#862). The watchman and his dog: carpark_watch.gd (#863).
# Debug: `godot --path godot res://scenes/places/carpark.tscn`. Test: test/carpark_site_test.gd.
extends Node3D

const GameData := preload("res://scripts/game_data.gd")
const RetroPass := preload("res://scripts/retro_pass.gd")
const RaidRunScript := preload("res://scripts/raid_run.gd")
const DoorScript := preload("res://scripts/place_door.gd")
const ExitMarkersScript := preload("res://scripts/exit_markers.gd")
const PickupSpawnerScript := preload("res://scripts/pickup_spawner.gd")
const SampleScript := preload("res://scripts/carpark/carpark_sample.gd")
const Flicker := preload("res://scripts/carpark/lamp_flicker.gd")
const CatalyticCar := preload("res://scripts/catalytic_car.gd")
const Watch := preload("res://scripts/carpark/carpark_watch.gd")
const CuffPropsScript := preload("res://scripts/cuff_props.gd")
const PLACE_ID := "carpark"  # the travel id (data/travel_places.json), also the scene's name

var _cfg: Dictionary
var _sample: Dictionary

func _enter_tree() -> void:
	# Started straight from the editor: stay here instead of jumping to the place in the save.
	if get_tree().current_scene == null or get_tree().current_scene == self:
		get_node("/root/Places").set("autostart", false)

func _ready() -> void:
	_cfg = GameData.load_data("carpark/site")
	_sample = GameData.load_data("carpark/sample")
	_spawn()
	_lamps()
	_edge()
	_far_ground()
	_sample_bodies()
	_garages_b()
	_cars()
	_things()
	_bounds()
	_retro()
	_raid()
	CatalyticCar.add_all(self, _cfg["cars"]["list"])  # after _raid: a converter too heavy for the bag goes to its Pickups
	_cuff_props()
	Watch.new().start(self)  # last: its walkable mesh is baked from every collider above (#863)

# The crate his catch goes into and the edge to rub the cuffs on (#1005): the depot's things, this place's spots.
func _cuff_props() -> void:
	var props: Node3D = CuffPropsScript.new()
	props.name = "CuffProps"
	props.set("place_id", PLACE_ID)
	props.set("data", GameData.load_data("carpark/caught"))
	add_child(props)
	# The crate stops you, not him: on the dog's layer (only the player's body looks there), so his way out of the door, and
	# what he sees from it, stay as tuned. Knee high and at the wall: his legs pass it by.
	for body in props.crate_node().get_children():
		if body is StaticBody3D and body.get_script() == null:
			(body as StaticBody3D).collision_layer = 1 << (DogBrain.DOG_LAYER - 1)

func _spawn() -> void:
	var s: Dictionary = _cfg["spawn"]
	var t := Transform3D(Basis(Vector3.UP, deg_to_rad(float(s["ry"]))), Vector3(s["at"][0], s["at"][1], s["at"][2]))
	($Spawn as Marker3D).transform = t
	($Player as Node3D).transform = t

# Four lamps: the sample's two, one over the north row, and the dying one that leaves the east half dark.
func _lamps() -> void:
	var n: Dictionary = _cfg["lamps"]
	var all: Array = (_sample["lamps"] as Array) + (n["own"] as Array)
	for i in all.size():
		var lamp := LampPost.build(self, all[i])
		lamp.name = n["names"][i]
		if (all[i] as Dictionary).has("flicker"):
			Flicker.add_to(lamp, all[i]["flicker"])

func _edge() -> void:
	var e: Dictionary = _cfg["edge"]
	var env := ($WorldEnvironment as WorldEnvironment).environment
	var cfg := (_sample["edge"] as Dictionary).duplicate(true)
	cfg["line"] = e["line"]
	cfg["gaps"] = e["gaps"]
	cfg["far"]["blocks"]["list"] = e["blocks"]
	DarkEdge.build(self, cfg, env)
	cfg.erase("far")
	cfg["line"] = e["end"]
	cfg["gaps"] = []
	DarkEdge.build(self, cfg, env).name = "DarkEdgeEnd"

# Dull grass and the mud drive outside the fence: the sample's recipe (depot 6's ground) with a map of this lot. A hair below the painted lot.
func _far_ground() -> void:
	var g: Array = _sample["fence"]["gate"]
	var x := (float(g[0]) + float(g[1])) * 0.5
	var paths := [{"w": 4.6, "pts": [[x, 8.0], [x, 13.0], [x - 2.0, 20.0], [x - 5.0, 44.0]]}, {"w": 1.1, "pts": [[-30.0, 12.0], [-3.0, 11.6], [x, 12.5], [30.0, 13.0], [70.0, 12.4]]}]
	var area := {"minX": -40.0, "maxX": 80.0, "minZ": -60.0, "maxZ": 44.0}
	var map := Depot6GroundMap.build({"ITEMS": []}, {"MAP": area, "TRACKS": []}, {"AREAS": [], "ROADS": [], "PATHS": paths, "FENCES": []}, GameData.load_data("depot6/ground"))
	var mat := Depot6GroundMap.material().duplicate() as ShaderMaterial
	for k: String in Depot6GroundMap.KINDS:
		mat.set_shader_parameter("map_" + k, ImageTexture.create_from_image(map["images"][k]))
	mat.set_shader_parameter("map_rect", map["rect"])
	mat.set_shader_parameter("map_on", 1.0)
	var plane := PlaneMesh.new()
	plane.size = Vector2(220, 200)
	var mi := MeshInstance3D.new()
	mi.name = "FarGround"
	mi.mesh = plane
	mi.position = Vector3(20, -0.03, -10)
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	_box("GroundBody", Vector3(20, -0.5, -10), Vector3(120, 1, 100))

# The sample's own colliders and the bulb over the booth's door, without its fence, ground and walls (they belong to the small lot).
func _sample_bodies() -> void:
	var maker: Node3D = SampleScript.new()  # never enters the tree: only what it makes is used
	maker.set("_cfg", _sample)
	maker.call("_colliders")
	maker.call("_bulb")
	for n in maker.get_children():
		var title := String(n.name)
		if not (title.begins_with("Fence") or title.begins_with("Bound") or title == "GroundBody"):
			maker.remove_child(n)
			add_child(n)
	maker.free()

# The second row: the sample's garage colliders made with this row's numbers, turned to where it stands.
func _garages_b() -> void:
	var g: Dictionary = _cfg["garages"]
	var cfg := _sample.duplicate(true)
	cfg["garages"] = {"x": 0.0, "z0": 0.0, "depth": g["depth"], "row": g["row"]}
	var maker: Node3D = SampleScript.new()
	maker.set("_cfg", cfg)
	maker.call("_colliders")
	var row := Node3D.new()
	row.name = "GaragesB"
	row.position = Vector3(g["at"][0], 0, g["at"][1])
	row.rotation_degrees.y = float(g["ry"])
	add_child(row)
	for n in maker.get_children():
		if String(n.name).begins_with("Garage"):
			maker.remove_child(n)
			row.add_child(n)
	maker.free()

# One box each, from the sills up: under a car that stands high there is room to look, and later to slide (#862).
func _cars() -> void:
	var sizes := GameData.load_data("carpark/cars")
	for c: Dictionary in _cfg["cars"]["list"]:
		if bool(c.get("sample", false)):
			continue
		var s: Array = sizes[c["id"]]["size"]
		var low := float(sizes[c["id"]]["sill"]) - 0.02 if c.has("work") else 0.0
		_box(String(c["id"]).to_pascal_case(), Vector3(c["at"][0], (float(s[1]) + low) * 0.5, c["at"][1]), Vector3(s[0], float(s[1]) - low, s[2]), float(c["ry"]))

func _things() -> void:
	var i := 0
	for t: Dictionary in _cfg["things"]["list"]:
		if t.has("box"):
			i += 1
			_box("Thing%d_%s" % [i, t["piece"]], Vector3(t["at"][0], float(t["box"][1]) * 0.5, t["at"][1]), Vector3(t["box"][0], t["box"][1], t["box"][2]), float(t["ry"]))

# Walls nobody sees along the fence, higher than any roof one could jump from; open at the gate to the yard outside, which is walled too.
func _bounds() -> void:
	var f: Array = _cfg["lot"]["fence"]
	var g: Array = _sample["fence"]["gate"]
	var o: Dictionary = _cfg["forecourt"]
	var h := float(_cfg["wallH"])
	var far := float(o["south"])
	# x0, z0, x1, z1
	var walls := {"West": [f[0] - 0.5, f[1], f[0] + 0.06, f[3]], "East": [f[2] - 0.06, f[1], f[2] + 0.5, f[3]], "North": [f[0] - 0.5, f[1] - 0.5, f[2] + 0.5, f[1] + 0.06],
		"SouthLeft": [f[0] - 0.5, f[3] - 0.06, g[0], f[3] + 0.06], "SouthRight": [g[1], f[3] - 0.06, f[2] + 0.5, f[3] + 0.06],
		"OutLeft": [o["x"][0] - 0.5, f[3], o["x"][0], far], "OutRight": [o["x"][1], f[3], o["x"][1] + 0.5, far], "OutFront": [o["x"][0] - 0.5, far, o["x"][1] + 0.5, far + 0.5]}
	for k: String in walls:
		var q: Array = walls[k]
		_box("Bound" + k, Vector3((q[0] + q[2]) * 0.5, h * 0.5, (q[1] + q[3]) * 0.5), Vector3(q[2] - q[0], h, q[3] - q[1]))

func _box(title: String, centre: Vector3, size: Vector3, ry := 0.0) -> void:
	var s := BoxShape3D.new()
	s.size = size
	var c := CollisionShape3D.new()
	c.shape = s
	var body := StaticBody3D.new()
	body.name = title
	body.position = centre
	body.rotation_degrees.y = ry
	body.add_child(c)
	add_child(body)

# The same fat pixels as depot 6 (data/retro.json gives them by scene name; this scene borrows that entry, as the sample does).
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

# The vehicle, the raid's clock, the way home and what you dropped here before: the same pieces as at the PGR. The place has no floor items of its own.
func _raid() -> void:
	var v: Dictionary = _cfg["vehicle"]
	var where := Vector3(v["at"][0], 0, v["at"][1])
	var door: Node3D = DoorScript.new()
	door.name = "BikeDoor"
	door.position = where + Vector3.UP
	door.set("target_place", "cellar")  # in a raid the door goes to Places.home_id whatever stands here (#826)
	door.set("prompt_text", String(v["text"]))
	door.set("max_distance", 3.0)
	add_child(door)
	var run := RaidRunScript.new()
	run.set("place_id", PLACE_ID)
	run.set("vehicle_kind", String(v["kind"]))
	run.set("vehicle_position", where)
	run.set("vehicle_yaw_deg", float(v["yaw"]))
	add_child(run)
	add_child(ExitMarkersScript.new())
	var drops := PickupSpawnerScript.new()
	drops.name = "Pickups"
	drops.place_id = PLACE_ID
	add_child(drops)

func _exit_tree() -> void:
	Depot6GroundMap.clear()
