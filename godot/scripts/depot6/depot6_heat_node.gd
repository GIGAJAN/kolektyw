# The old heat node in the bushes east of the works (#1103), home of a rival scrap collector: everything but its walls and its
# cellar, which are plan data like any other building's. Reads data/depot6/heat_node.json. Scenery only: nothing here is loot.
class_name Depot6HeatNode
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const PaletteScript := preload("res://scripts/palette.gd")
const PlotsSheds := preload("res://scripts/plots/plots_sheds.gd")
const Traces := preload("res://scripts/depot6/depot6_heat_traces.gd")
const HeatSounds := preload("res://scripts/depot6/depot6_heat_sounds.gd")
const SET := "node"
const FACES := {"N": Vector2(0, 1), "S": Vector2(0, -1), "E": Vector2(1, 0), "W": Vector2(-1, 0)}

# out = the zone of the building's walls, inn = its hall cell (hidden from afar, so the furniture and the cellar cost nothing there).
# world_seed and day pick what he left behind (heat_traces.json); the returned "traces" go back into dress().
static func build(out: Depot6Zone, inn: Depot6Zone, cfg: Dictionary, world_seed: int, day: int) -> Dictionary:
	var d := GameData.load_data("depot6/heat_node")
	var traces := Traces.of(GameData.load_data("depot6/heat_traces"), world_seed, day)
	for part: Array in [[out, "outside"], [inn, "inside"]]:
		for p: Dictionary in d[part[1]]:
			_place(part[0], p)
		for s: Array in d["solids_" + part[1]]:
			(part[0] as Depot6Zone).collider(s[0], s[1], s[2], s[3], s[4], s[5])
	for p: Dictionary in traces["pieces"]:
		_place(inn if p["inside"] else out, p)
	for s: Array in traces["solids"]:
		out.collider(s[0], s[1], s[2], s[3], s[4], s[5])
	var th := grow(d["growth"], cfg["graveyardGrowth"]["bushes"])
	for t: Array in th["trunks"]:
		out.collider(t[0] - t[2], t[0] + t[2], 0.0, Depot6Trees.TRUNK_TOP, t[1] - t[2], t[1] + t[2])
	var m := (th["batch"] as Depot6Trees.Batch).mesh()
	m["shadow"] = false
	m["name"] = "HeatNodeBushes"
	out.custom_meshes.append(m)
	return {"bush_tris": int(m["tris"]), "trunks": th["trunks"].size(), "traces": traces}

static func _place(zone: Depot6Zone, p: Dictionary) -> void:
	Depot6Shapes.place(zone, SET, String(p["piece"]), {"o": Vector2(p["at"][0], p["at"][2]), "vv": FACES[p["face"]], "fy": float(p["at"][1])})

# The thicket in one mesh: young trees at the rim, bushes, tall weeds and grass between them. Returns {batch, trunks: [x, z, half width]}.
static func grow(g: Dictionary, bu: Dictionary) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = int(g["seed"])
	var out := Depot6Trees.Batch.new()
	var trunks: Array = []
	var t: Dictionary = g["trees"]
	var rim: Array = t["rim"]
	for p: Array in t["patches"]:
		for i in int(t["tried"]):
			var at := _spot(p, r)
			var inner := minf(minf(at.x - rim[0], rim[1] - at.x), minf(at.y - rim[2], rim[3] - at.y))
			var keep := r.randf()
			if inner > float(t["edge"][0]) and keep > float(t["edge"][1]) or not _free(g, at, float(t["clear"]), true):
				continue
			if trunks.any(func(q: Array) -> bool: return Vector2(q[0], q[1]).distance_to(at) < float(t["gap"])):
				continue
			var s := lerpf(t["scale"][0], t["scale"][1], r.randf())
			trunks.append([at.x, at.y, 0.05 + (Depot6Trees._birch(out, at.x, at.y, r, s) if r.randf() < float(t["birch"]) else Depot6Trees._robinia(out, at.x, at.y, r, s))])
	var feet: Array[Vector2] = []
	for f: Array in g["fixed"]:
		Depot6GraveyardGrowth._bush(out, f[0], f[1], Vector2(f[2], f[3]), bu, r)
		feet.append(Vector2(f[0], f[1]))
	var wd: Dictionary = g["weeds"]
	for p: Dictionary in g["patches"]:
		var rc: Array = p["rect"]
		var up: Array = p.get("lift", [0.0, 0.0])
		var near := feet
		if p.has("lift"):
			near = []  # crowns hang over the bushes, not beside them
		for i in int(p.get("bushes", 0)):
			var size := Depot6GraveyardGrowth._bush_size(p if p.has("sizes") else g, r)
			var at := _spot(rc, r)
			if _free(g, at, size.x * float(g["margin"])) and _apart(near, at, float(p.get("gap", g["gap"]))):
				var first := out.v.size()
				Depot6GraveyardGrowth._bush(out, at.x, at.y, size, bu, r)
				var lift := lerpf(up[0], up[1], r.randf())
				for k in range(first, out.v.size()):
					out.v[k].y += lift
				near.append(at)
		for i in int(p.get("weeds", 0)):
			var at := _spot(rc, r)
			if _free(g, at, 0.2) and _apart(feet, at, float(g["weedGap"])):
				Depot6GraveyardGrowth._weed(out, at.x, at.y, wd, r.randf() > float(wd["green"]), r)
				feet.append(at)
		for i in int(p.get("grass", 0)):
			var at := _spot(rc, r)
			if _free(g, at, 0.12):
				Depot6GraveyardGrowth._tuft(out, at.x, at.y, lerpf(0.4, 1.0, r.randf()), r.randf() < 0.35, 3 + int(r.randf() * 3.0), r)
	return {"batch": out, "trunks": trunks}

static func _spot(p: Array, r: RandomNumberGenerator) -> Vector2:
	return Vector2(lerpf(p[0], p[1], r.randf()), lerpf(p[2], p[3], r.randf()))

static func _apart(feet: Array[Vector2], at: Vector2, gap: float) -> bool:
	return feet.all(func(q: Vector2) -> bool: return q.distance_squared_to(at) > gap * gap)

static func _free(g: Dictionary, at: Vector2, by: float, trunk := false) -> bool:
	var clear := func(q: Array) -> bool: return at.x < q[0] - by or at.x > q[1] + by or at.y < q[2] - by or at.y > q[3] + by
	if not (g["free"] as Array).all(clear) or trunk and not (g["noTrunk"] as Array).all(clear):
		return false
	return (g["round"] as Array).all(func(q: Array) -> bool: return at.distance_to(Vector2(q[0], q[1])) > float(q[2]) + by)

# What needs a node of its own: the moon shadow of the house, the steam, the smoke and the sounds. parent = the node of the building's walls.
static func dress(parent: Node3D, traces: Dictionary) -> void:
	var d := GameData.load_data("depot6/heat_node")
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for s: Array in d["shadow"]:
		var box := BoxMesh.new()
		box.size = Vector3(s[1] - s[0], s[3] - s[2], s[5] - s[4])
		st.append_from(box, 0, Transform3D(Basis.IDENTITY, Vector3(s[0] + s[1], s[2] + s[3], s[4] + s[5]) * 0.5))
	var mi := MeshInstance3D.new()
	mi.name = "HeatNodeShadow"
	mi.mesh = st.commit()
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY
	parent.add_child(mi)
	parent.add_child(_steam(d["steam"], "HeatNodeSteam"))
	if traces["smoke"]:
		parent.add_child(_steam(GameData.load_data("depot6/heat_traces")["smoke"], "HeatNodeSmoke"))
	var sounds := HeatSounds.new()
	sounds.traces = traces
	parent.add_child(sounds)

# Hard-edged puffs eaten away from the rim as they rise, like the smoke over the allotment sheds (plots_sheds.gd): never soft fog.
static func _steam(c: Dictionary, node_name: String) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = node_name
	p.position = Vector3(c["at"][0], c["at"][1], c["at"][2])
	p.amount = int(c["puffs"])
	p.lifetime = float(c["seconds"])
	p.preprocess = p.lifetime
	p.use_fixed_seed = true
	p.seed = int(c["seed"])
	p.direction = Vector3.UP
	p.spread = 7.0
	p.initial_velocity_min = float(c["rise"]) * 0.8
	p.initial_velocity_max = float(c["rise"]) * 1.2
	p.gravity = Vector3(c["wind"][0], 0.0, c["wind"][1])
	p.angle_max = 360.0
	var grown := float(c["size"][1])
	var grow_curve := Curve.new()
	grow_curve.add_point(Vector2(0, float(c["size"][0]) / grown))
	grow_curve.add_point(Vector2(1, 1))
	p.scale_amount_curve = grow_curve
	var fade := Gradient.new()
	fade.set_color(0, Color(1, 1, 1, 0.75))
	fade.set_color(1, Color(0.7, 0.7, 0.7, 0.46))
	p.color_ramp = fade
	var mat := StandardMaterial3D.new()
	mat.albedo_texture = PlotsSheds._puff(int(c["seed"]), (PaletteScript as Script).get_script_constant_map()[c["color"]])
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	mat.alpha_scissor_threshold = 0.5
	mat.vertex_color_use_as_albedo = true
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.roughness = 1.0
	mat.metallic_specular = 0.0
	var quad := QuadMesh.new()
	quad.size = Vector2.ONE * grown
	quad.material = mat
	p.mesh = quad
	p.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	p.visibility_range_end = float(c["range"])
	return p
