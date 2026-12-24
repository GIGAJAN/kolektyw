# The collective farm, second raid place (#855, stage 2 of #853): ground, slab road, fence and gate, the two cowsheds and the workshop you can
# walk through (#856, pgr_farm.gd; the accepted sample is the middle of cowshed A's front), dark block-outs of the other buildings, the wood all round, the lamps, the vehicle and the way home. Everything from data/pgr/site.json.
# Debug: `godot --path godot res://scenes/places/pgr.tscn`. Test: test/pgr_site_test.gd.
extends Node3D

const GameData := preload("res://scripts/game_data.gd")
const Pal := preload("res://scripts/palette.gd")
const RetroPass := preload("res://scripts/retro_pass.gd")
const RaidRunScript := preload("res://scripts/raid_run.gd")
const DoorScript := preload("res://scripts/place_door.gd")
const ExitMarkersScript := preload("res://scripts/exit_markers.gd")
const PickupSpawnerScript := preload("res://scripts/pickup_spawner.gd")
const SampleScript := preload("res://scripts/pgr/pgr_sample.gd")
const Farm := preload("res://scripts/pgr/pgr_farm.gd")
const Watch := preload("res://scripts/pgr/pgr_watch.gd")
const CuffPropsScript := preload("res://scripts/cuff_props.gd")
const SampleFront := preload("res://places/pgr/farm_front.scn")
# The sample's colliders that only closed off the bit of shed it had (#856 put a real one there).
const SAMPLE_STAGE := ["GroundBody", "EndLeft", "EndRight", "InsideLeft", "InsideRight", "InsideBack", "InsideFloor", "FeedLedge"]
const PLACE_ID := "kolkhoz"  # the travel id (data/travel_places.json): raid rules, floor items

var _cfg: Dictionary
var _sample: Dictionary
var _meshes := {}  # look name -> SurfaceTool: everything of one colour is one mesh

func _enter_tree() -> void:
	# Started straight from the editor: stay here instead of jumping to the place in the save.
	if get_tree().current_scene == null or get_tree().current_scene == self:
		get_node("/root/Places").set("autostart", false)

func _ready() -> void:
	_cfg = GameData.load_data("pgr/site")
	_sample = GameData.load_data("pgr/sample")
	_ground()
	_road()
	_cowshed()
	Farm.build(self)
	_buildings()
	_fence()
	_bounds()
	_commit()
	_lamps()
	_night()
	_wood()
	_retro()
	_raid()
	_cuff_props()
	Watch.new().start(self)  # last: its walkable mesh is baked from every collider above (#858)

# The crate his catch goes into and the edge to rub the cuffs on (#858): the depot's things, this place's spots.
func _cuff_props() -> void:
	var props: Node3D = CuffPropsScript.new()
	props.name = "CuffProps"
	props.set("place_id", PLACE_ID)
	props.set("data", GameData.load_data("pgr/caught"))
	add_child(props)
	# The crate stops you, not him (on the dog's layer, which only the player's body looks at), as on the car park.
	for body in props.crate_node().get_children():
		if body is StaticBody3D and body.get_script() == null:
			(body as StaticBody3D).collision_layer = 1 << (DogBrain.DOG_LAYER - 1)

# Plan (x, n) to world: north is -z, so the cowshed sample (which faces +z) stands unturned with its wall to the south.
static func at(x: float, n: float, y := 0.0) -> Vector3:
	return Vector3(x, y, -n)

# Depot 6's ground recipe (as the sample) with a map of this site: mud tracks, gravel at the foot of the walls.
func _ground() -> void:
	var paths := []
	for p: Dictionary in _cfg["paths"]["list"]:
		paths.append({"w": p["w"], "pts": (p["pts"] as Array).map(func(q: Array) -> Array: return [q[0], -float(q[1])])})
	var items := []
	for b: Dictionary in _cfg["buildings"]:
		var f: Array = b["foot"]
		items.append({"id": b["id"], "kind": "hall", "rect": {"x0": float(f[0]), "x1": float(f[1]), "z0": -float(f[3]), "z1": -float(f[2])}})
	var size: Array = _cfg["size"]
	var area := {"minX": -10.0, "maxX": float(size[0]) + 10.0, "minZ": -float(size[1]) - 10.0, "maxZ": 30.0}
	var map := Depot6GroundMap.build({"ITEMS": items}, {"MAP": area, "TRACKS": []}, {"AREAS": [], "ROADS": [], "PATHS": paths, "FENCES": []}, GameData.load_data("depot6/ground"))
	var mat := Depot6GroundMap.material().duplicate() as ShaderMaterial
	for k: String in Depot6GroundMap.KINDS:
		mat.set_shader_parameter("map_" + k, ImageTexture.create_from_image(map["images"][k]))
	mat.set_shader_parameter("map_rect", map["rect"])
	mat.set_shader_parameter("map_on", 1.0)
	var mid := Vector2(float(size[0]) * 0.5, -float(size[1]) * 0.5)
	var seen := Vector2(float(size[0]) + 90.0, float(size[1]) + 90.0)
	var solid := Vector2(float(size[0]) + 40.0, float(size[1]) + 70.0)
	var hole := Farm.pit_rect()
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r: Rect2 in _around(Rect2(mid - seen * 0.5, seen), hole):
		var plane := PlaneMesh.new()
		plane.size = r.size
		st.append_from(plane, 0, Transform3D(Basis.IDENTITY, Vector3(r.get_center().x, 0, r.get_center().y)))
	var mi := MeshInstance3D.new()
	mi.name = "Ground"
	mi.mesh = st.commit()
	mi.material_override = mat
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)
	var body := StaticBody3D.new()
	body.name = "GroundBody"
	add_child(body)
	for r: Rect2 in _around(Rect2(mid - solid * 0.5, solid), hole):
		var shape := BoxShape3D.new()
		shape.size = Vector3(r.size.x, 1.0, r.size.y)
		_shape(body, shape, Vector3(r.get_center().x, float(_cfg["floor"]) - 0.5, r.get_center().y))

# The four pieces that are left of a rectangle with a hole in it.
static func _around(all: Rect2, hole: Rect2) -> Array[Rect2]:
	return [Rect2(all.position, Vector2(hole.position.x - all.position.x, all.size.y)), Rect2(hole.end.x, all.position.y, all.end.x - hole.end.x, all.size.y),
		Rect2(hole.position.x, all.position.y, hole.size.x, hole.position.y - all.position.y), Rect2(hole.position.x, hole.end.y, hole.size.x, all.end.y - hole.end.y)]

# Old road slabs: the depot yard's seeded slabs (chipped, broken, sunk) laid as a lane, one mesh.
func _road() -> void:
	var slabs := (GameData.load_data("depot6/yard_slabs") as Dictionary).duplicate(true)
	slabs["oil"] = []
	slabs["bite"]["share"] = 0.0  # bites and breaks together cross the outline of a slab this short
	slabs["shader"]["wheel_width"] = 0.0  # the depot's lorry lanes are not here
	var rng := RandomNumberGenerator.new()
	rng.seed = 855
	var geo := Depot6YardSlabs.Geo.new(Vector3.ZERO)
	var step := float(_cfg["road"]["slab"])
	for p: Array in _cfg["road"]["pieces"]:
		var r := Rect2(p[0], -float(p[3]), float(p[1]) - float(p[0]), float(p[3]) - float(p[2]))
		var along_x := r.size.x > r.size.y
		var long := r.size.x if along_x else r.size.y
		var count := maxi(1, roundi(long / step))
		for i in count:
			var s := Rect2(r.position + (Vector2(i * long / count, 0) if along_x else Vector2(0, i * long / count)),
					Vector2(long / count, r.size.y) if along_x else Vector2(r.size.x, long / count))
			Depot6YardSlabs._emit(geo, Depot6YardSlabs._slab(slabs, rng, s, s, false), float(slabs["foot"]), slabs["rebar"])
	var mesh := geo.mesh()
	mesh.surface_set_material(0, Depot6YardSlabs.material(slabs))
	var mi := MeshInstance3D.new()
	mi.name = "Road"
	mi.mesh = mesh
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mi)

# The sample as it was accepted, now the middle of cowshed A's front: its baked look, its own lamp and its own colliders (not the stage behind its gate).
func _cowshed() -> void:
	var node := Node3D.new()
	node.name = "Cowshed"
	node.position = at(_cfg["cowshed"]["at"][0], _cfg["cowshed"]["at"][1])
	add_child(node)
	node.add_child(SampleFront.instantiate())
	var maker: Node3D = SampleScript.new()  # never enters the tree: only its collider list is used
	maker.set("_cfg", _sample)
	maker.call("_colliders")
	for body in maker.get_children():
		if not String(body.name).begins_with("Bound") and not String(body.name) in SAMPLE_STAGE:
			maker.remove_child(body)
			node.add_child(body)
	maker.free()
	LampPost.build(node, _sample["lamp"])

func _buildings() -> void:
	for b: Dictionary in _cfg["buildings"]:
		if b.has("real"):  # pgr_farm.gd builds it
			continue
		var body := StaticBody3D.new()
		body.name = "B_" + String(b["id"])
		add_child(body)
		for p: Dictionary in b["parts"]:
			if p.has("box"):
				var q: Array = p["box"]
				var size := Vector3(q[1] - q[0], q[5] - q[4], q[3] - q[2])
				var mid := at((q[0] + q[1]) * 0.5, (q[2] + q[3]) * 0.5, (q[4] + q[5]) * 0.5)
				_box_mesh(p["look"], Transform3D(Basis.IDENTITY, mid), size)
				var shape := BoxShape3D.new()
				shape.size = size
				_shape(body, shape, mid)
			else:
				var q: Array = p["cyl"]
				var mid := at(q[0], q[1], (q[3] + q[4]) * 0.5)
				var mesh := CylinderMesh.new()
				mesh.top_radius = q[2] * 0.5
				mesh.bottom_radius = q[2] * 0.5
				mesh.height = q[4] - q[3]
				mesh.radial_segments = 12
				mesh.rings = 0
				_tool(p["look"]).append_from(mesh, 0, Transform3D(Basis.IDENTITY, mid))
				var shape := CylinderShape3D.new()
				shape.radius = q[2] * 0.5
				shape.height = q[4] - q[3]
				_shape(body, shape, mid)

# Posts and two rails all round, and the gate's two leaves swung open into the yard. Looks only: _bounds() stops you.
func _fence() -> void:
	var f: Dictionary = _cfg["fence"]
	var w := float(_cfg["size"][0])
	var top := float(_cfg["size"][1])
	var s := float(f["south"])
	var g: Array = f["gate"]
	for run: Array in [[Vector2(g[0], s), Vector2(0, s)], [Vector2(0, s), Vector2(0, top)], [Vector2(0, top), Vector2(w, top)], [Vector2(w, top), Vector2(w, s)], [Vector2(w, s), Vector2(g[1], s)]]:
		_fence_run(run[0], run[1], float(f["h"]), float(f["post"]))
	for x: float in g:
		_box_mesh("dark", Transform3D(Basis.IDENTITY, at(x, s, 1.3)), Vector3(0.3, 2.6, 0.3))
	var half := (float(g[1]) - float(g[0])) * 0.5
	for side: int in [-1, 1]:  # the leaves stand almost flat along the fence posts, pointing north
		var hinge := at(g[0] if side < 0 else g[1], s)
		var turn := Basis(Vector3.UP, deg_to_rad(90.0 + side * -12.0))
		for y: float in [0.45, 1.75]:
			_box_mesh("dark", Transform3D(turn, hinge + turn * Vector3(half * 0.5, y, 0)), Vector3(half, 0.09, 0.07))
		for i in 6:
			_box_mesh("dark", Transform3D(turn, hinge + turn * Vector3(half * (i + 0.5) / 6.0, 1.1, 0)), Vector3(0.05, 1.7, 0.05))

func _fence_run(a: Vector2, b: Vector2, h: float, step: float) -> void:
	var d := b - a
	var count := maxi(1, ceili(d.length() / step))
	var turn := Basis(Vector3.UP, atan2(d.y, d.x))  # n grows towards -z, so the plan angle is the yaw
	for i in count + 1:
		var p := a + d * (float(i) / count)
		_box_mesh("dark", Transform3D(turn, at(p.x, p.y, h * 0.5)), Vector3(0.14, h, 0.14))
	var mid := a + d * 0.5
	for y: float in [h * 0.35, h * 0.85]:
		_box_mesh("dark", Transform3D(turn, at(mid.x, mid.y, y)), Vector3(d.length(), 0.1, 0.05))

# Invisible walls: along the fence, open at the gate to the little yard outside where the vehicle stands.
func _bounds() -> void:
	var f: Dictionary = _cfg["fence"]
	var o: Dictionary = _cfg["forecourt"]
	var w := float(_cfg["size"][0])
	var top := float(_cfg["size"][1])
	var s := float(f["south"])
	var h := float(f["wallH"])
	var g: Array = f["gate"]
	var low := float(o["south"])
	var x0 := float(o["x"][0])
	var x1 := float(o["x"][1])
	# [x0, x1, n0, n1]
	var walls := {"West": [-1.0, 0.0, s - 1.0, top], "North": [-1.0, w + 1.0, top, top + 1.0], "East": [w, w + 1.0, s - 1.0, top],
		"SouthWest": [0.0, g[0], s - 0.15, s + 0.15], "SouthEast": [g[1], w, s - 0.15, s + 0.15],
		"OutWest": [x0 - 1.0, x0, low, s], "OutEast": [x1, x1 + 1.0, low, s], "OutSouth": [x0, x1, low - 1.0, low]}
	for k: String in walls:
		var q: Array = walls[k]
		_collider(self, "Bound" + k, at((q[0] + q[1]) * 0.5, (q[2] + q[3]) * 0.5, h * 0.5), Vector3(q[1] - q[0], h, q[3] - q[2]))

func _lamps() -> void:
	var i := 0
	for l: Dictionary in _cfg["lamps"]["list"]:
		var cfg := (_sample["lamp"] as Dictionary).duplicate(true)
		cfg.merge(l, true)
		cfg["at"] = [l["at"][0], -float(l["at"][1])]
		i += 1
		LampPost.build(self, cfg).name = "Lamp%d" % i

# The depot's moon with a place of its own, and a little more light from everywhere: enough to tell a stall from the wall behind it (#856).
func _night() -> void:
	var n: Dictionary = _cfg["night"]
	Depot6Moon.apply(self)
	var yaw := deg_to_rad(float(n["yaw"]))
	var up := deg_to_rad(float(n["height"]))
	var to := Vector3(-sin(yaw) * cos(up), sin(up), -cos(yaw) * cos(up))
	var moon := $Moon as DirectionalLight3D
	moon.basis = Basis.looking_at(-to)
	moon.light_energy *= float(n["moon"])
	moon.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL if int(n["shadowSplits"]) == 1 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	moon.directional_shadow_max_distance = float(n["shadowDistance"])
	var env := ($WorldEnvironment as WorldEnvironment).environment
	env.ambient_light_energy = float(n["ambient"])
	(env.sky.sky_material as ShaderMaterial).set_shader_parameter("moon_dir", to)

# The sample's wood, run round the whole site; a second short line closes the end of the road.
func _wood() -> void:
	var e: Dictionary = _cfg["edge"]
	var env := ($WorldEnvironment as WorldEnvironment).environment
	var cfg := (_sample["edge"] as Dictionary).duplicate(true)
	var flip := func(q: Array) -> Array: return [q[0], -float(q[1])]
	cfg["line"] = (e["line"] as Array).map(flip)
	cfg["gaps"] = (e["gaps"] as Array).map(func(q: Array) -> Array: return [q[0], q[1], -float(q[3]), -float(q[2])])
	DarkEdge.build(self, cfg, env)
	cfg["line"] = (e["end"] as Array).map(flip)
	cfg["gaps"] = []
	DarkEdge.build(self, cfg, env).name = "DarkEdgeEnd"

# The same fat pixels as depot 6, as the sample.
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

# The vehicle, the raid's clock, the way home and floor items: the same pieces depot6.tscn holds.
func _raid() -> void:
	var v: Dictionary = _cfg["vehicle"]
	var where := at(v["at"][0], v["at"][1])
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
	var marks := ExitMarkersScript.new()
	add_child(marks)
	var loot := PickupSpawnerScript.new()
	loot.place_id = PLACE_ID
	loot.data_name = "pgr/loot"
	loot.rest_on_floor = true
	loot.name = "Loot"
	loot.wall_boxes = _wall_boxes()
	add_child(loot)

# What the wall cables snap to: the sheds' and the workshop's walls (data/pgr/solids.json) and the transformer's block.
func _wall_boxes() -> Array:
	var out := []
	var farm := GameData.load_data("pgr/buildings")
	var solids := GameData.load_data("pgr/solids")
	for id: String in Farm.BUILDINGS:
		var where := at(farm[id]["at"][0], farm[id]["at"][1])
		for s: Dictionary in solids[id]:
			if String(s["n"]).begins_with("Wall"):
				out.append([where + Vector3(s["c"][0], s["c"][1], s["c"][2]), Vector3(s["s"][0], s["s"][1], s["s"][2])])
	for b: Dictionary in _cfg["buildings"]:
		if String(b["id"]) == "transformer":
			var q: Array = b["parts"][0]["box"]
			out.append([at((q[0] + q[1]) * 0.5, (q[2] + q[3]) * 0.5, (q[4] + q[5]) * 0.5), Vector3(q[1] - q[0], q[5] - q[4], q[3] - q[2])])
	return out

func _exit_tree() -> void:
	Depot6GroundMap.clear()

# ---- building blocks ----

func _tool(look: String) -> SurfaceTool:
	if not _meshes.has(look):
		var st := SurfaceTool.new()
		st.begin(Mesh.PRIMITIVE_TRIANGLES)
		_meshes[look] = st
	return _meshes[look]

func _box_mesh(look: String, where: Transform3D, size: Vector3) -> void:
	var mesh := BoxMesh.new()
	mesh.size = size
	_tool(look).append_from(mesh, 0, where)

func _commit() -> void:
	var colours := (Pal.new().get_script() as GDScript).get_script_constant_map()
	for look: String in _meshes:
		var m := StandardMaterial3D.new()
		m.albedo_color = colours[String(_cfg["looks"][look])]
		m.roughness = 1.0
		m.metallic_specular = 0.1
		var mi := MeshInstance3D.new()
		mi.name = "Block" + look.capitalize()
		mi.mesh = (_meshes[look] as SurfaceTool).commit()
		mi.material_override = m
		add_child(mi)

func _shape(body: StaticBody3D, shape: Shape3D, where: Vector3) -> void:
	var c := CollisionShape3D.new()
	c.shape = shape
	c.position = where
	body.add_child(c)

func _collider(parent: Node, title: String, where: Vector3, size: Vector3) -> void:
	var body := StaticBody3D.new()
	body.name = title
	var shape := BoxShape3D.new()
	shape.size = size
	_shape(body, shape, Vector3.ZERO)
	body.position = where
	parent.add_child(body)
