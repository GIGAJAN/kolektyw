# The old heat node in the bushes east of the works (#1103), home of a rival scrap collector: everything but its walls and its
# cellar, which are plan data like any other building's. Reads data/depot6/heat_node.json. Scenery only: nothing here is loot.
class_name Depot6HeatNode
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const PaletteScript := preload("res://scripts/palette.gd")
const PlotsSheds := preload("res://scripts/plots/plots_sheds.gd")
const SET := "node"
const FACES := {"N": Vector2(0, 1), "S": Vector2(0, -1), "E": Vector2(1, 0), "W": Vector2(-1, 0)}

# out = the zone of the building's walls, inn = its hall cell (hidden from afar, so the furniture and the cellar cost nothing there).
static func build(out: Depot6Zone, inn: Depot6Zone, cfg: Dictionary) -> Dictionary:
	var d := GameData.load_data("depot6/heat_node")
	for part: Array in [[out, "outside"], [inn, "inside"]]:
		for p: Dictionary in d[part[1]]:
			Depot6Shapes.place(part[0], SET, String(p["piece"]), {"o": Vector2(p["at"][0], p["at"][2]), "vv": FACES[p["face"]], "fy": float(p["at"][1])})
		for s: Array in d["solids_" + part[1]]:
			(part[0] as Depot6Zone).collider(s[0], s[1], s[2], s[3], s[4], s[5])
	var batch := grow(d["growth"], cfg["graveyardGrowth"]["bushes"])
	var m := batch.mesh()
	m["shadow"] = false
	m["name"] = "HeatNodeBushes"
	out.custom_meshes.append(m)
	return {"bush_tris": int(m["tris"])}

static func grow(g: Dictionary, bu: Dictionary) -> Depot6Trees.Batch:
	var r := RandomNumberGenerator.new()
	r.seed = int(g["seed"])
	var out := Depot6Trees.Batch.new()
	var feet: Array[Vector2] = []
	for f: Array in g["fixed"]:
		Depot6GraveyardGrowth._bush(out, f[0], f[1], Vector2(f[2], f[3]), bu, r)
		feet.append(Vector2(f[0], f[1]))
	var rc: Array = g["rect"]
	for i in int(g["count"]):
		var size := Depot6GraveyardGrowth._bush_size(g, r)
		var at := Vector2(lerpf(rc[0], rc[1], r.randf()), lerpf(rc[2], rc[3], r.randf()))
		if _free(g, at, size.x * float(g["margin"])) and feet.all(func(q: Vector2) -> bool: return q.distance_to(at) > float(g["gap"])):
			Depot6GraveyardGrowth._bush(out, at.x, at.y, size, bu, r)
			feet.append(at)
	for i in int(g["tufts"]):
		var at := Vector2(lerpf(rc[0], rc[1], r.randf()), lerpf(rc[2], rc[3], r.randf()))
		if _free(g, at, 0.12):
			Depot6GraveyardGrowth._tuft(out, at.x, at.y, lerpf(0.4, 1.0, r.randf()), r.randf() < 0.35, 3 + int(r.randf() * 3.0), r)
	return out

static func _free(g: Dictionary, at: Vector2, by: float) -> bool:
	return (g["free"] as Array).all(func(q: Array) -> bool: return at.x < q[0] - by or at.x > q[1] + by or at.y < q[2] - by or at.y > q[3] + by)

# What needs a node of its own: the moon shadow of the house and the steam. parent = the node of the building's walls.
static func dress(parent: Node3D) -> void:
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
	parent.add_child(_steam(d["steam"]))

# Hard-edged puffs eaten away from the rim as they rise, like the smoke over the allotment sheds (plots_sheds.gd): never soft fog.
static func _steam(c: Dictionary) -> CPUParticles3D:
	var p := CPUParticles3D.new()
	p.name = "HeatNodeSteam"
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
