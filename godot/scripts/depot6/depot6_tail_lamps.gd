# The tail signals of a train that goes nowhere (#1135): on the free ends of three wrecks of the wagon graveyard two old tin lanterns always
# hang, dead and dusty. Rarely, one pair burns for a few minutes, weak paraffin red, and dies when somebody comes near. The game never explains
# it. Every machine rolls for itself (own rng, no network): one player may see it and another not.
# No Light3D on purpose: a real light would count for stealth (player_stealth.gd) and cost a pass. The lit glass is one small unshaded mesh a
# wagon, hidden while it is dead. Numbers and places: data/depot6/tail_lamps.json. The depot is night only, so nothing here asks for the hour.
class_name Depot6TailLamps
extends Node3D

const GameData := preload("res://scripts/game_data.gd")
const Pen := preload("res://scripts/depot6/depot6_wagon_pen.gd")
const Tin := preload("res://scripts/depot6/depot6_tail_lamp_tin.gd")
const GLOW := preload("res://shaders/tail_lamp.gdshader")

enum {NEVER, WAITING, BURNING, FADING, DONE}

var cfg := {}
var state := NEVER
var pair := -1             # which of cfg["pairs"] burns in this raid, -1 = none
var level := 0.0           # 0..1 how much it burns now
var lanterns: Array = []   # per pair: {node, glow, ends: [two Transform3D of the hooks in the wreck's frame]}
var eye: Node3D            # who may see it: the player on this machine

var _at := 0.0             # s into the raid it may light
var _burn := 0.0           # s it burns
var _t := 0.0
var _down := 1.0           # s the flame takes to die this time

static func build(depot: Node3D, rail_top: float, range_end: float, margin: float) -> Depot6TailLamps:
	var me := Depot6TailLamps.new()
	me.name = "TailLamps"
	me.cfg = GameData.load_data("depot6/tail_lamps")
	me.eye = depot.get_node_or_null("Player") as Node3D
	for q: Dictionary in me.cfg["pairs"]:
		me._hang(q, rail_top, range_end, margin)
	depot.add_child(me)
	var env := depot.get_node_or_null("WorldEnvironment") as WorldEnvironment
	if env != null:
		me._fog(env.environment)
	me.roll()
	return me

# The hooks of one pair in the wreck's own frame: lantern frame x to the side, y up, z away from the wall.
static func hooks(q: Dictionary) -> Array[Transform3D]:
	var lean: Array = Depot6Wrecks.cfg()["wagons"][int(q["wagon"])].get("lean", [0.0, 0.0]) if q["racked"] else [0.0, 0.0]
	var y := float(q["y"])
	var up := (y - 1.2) / (Depot6WreckBox.EAVE - 1.2)   # the wall is racked as in depot6_wreck_box.gd
	var out: Array[Transform3D] = []
	for k in 2:
		var turn := Basis(Vector3.UP, PI) * Basis(Vector3.RIGHT, -atan(float(lean[1]) / (Depot6WreckBox.EAVE - 1.2)))
		out.append(Transform3D(turn, Vector3(float(q["x"][k]) + float(lean[0]) * up, y, float(q["z"]) + float(lean[1]) * up)))
	return out

func _hang(q: Dictionary, rail_top: float, range_end: float, margin: float) -> void:
	var i := int(q["wagon"])
	var tin := Pen.new()
	var glow := Pen.new()
	var ends := hooks(q)
	var wall: TriangleMesh = (Depot6Wrecks.model(i)["mesh"] as Mesh).generate_triangle_mesh() if q["wash"] else null
	for k in 2:
		Tin.draw(tin, glow, ends[k], deg_to_rad(float(q["tilt"][k])), int(q["seed"]) * 10 + k, wall, float(cfg["glow"]["wash_m"]))
	var mat := ShaderMaterial.new()
	mat.shader = GLOW
	mat.set_shader_parameter("color", Palette.WARNING_RED)
	mat.set_shader_parameter("radius", Tin.GLASS)
	for k: String in cfg["glow"]:
		mat.set_shader_parameter(k, float(cfg["glow"][k]))
	# the wreck's own zero, so both go out of sight at the same distance as the wreck
	var node := _show(tin.mesh(Tin.material()), "Lanterns%d" % i, Depot6Wrecks.stand(i, rail_top), range_end + float(Depot6Wrecks.model(i)["radius"]), margin)
	var lit := _show(glow.mesh(mat), "Lit%d" % i, node.transform, node.visibility_range_end, margin)
	lit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lit.visible = false
	lanterns.append({"node": node, "glow": lit, "ends": ends, "tris": tin.tris()})

func _show(mesh: Mesh, id: String, at: Transform3D, range_end: float, margin: float) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.name = id
	mi.mesh = mesh
	mi.transform = at
	mi.visibility_range_end = range_end
	mi.visibility_range_end_margin = margin
	add_child(mi)
	return mi

func _fog(env: Environment) -> void:
	for l: Dictionary in lanterns:
		var m := (l["glow"] as MeshInstance3D).mesh.surface_get_material(0) as ShaderMaterial
		m.set_shader_parameter("fog_color", env.fog_light_color)
		m.set_shader_parameter("fog_begin", env.fog_depth_begin)
		m.set_shader_parameter("fog_end", env.fog_depth_end)

# Decides this raid: whether, which pair, when, for how long. rng_seed < 0 = really random (the game).
func roll(rng_seed := -1) -> void:
	var rng := RandomNumberGenerator.new()
	if rng_seed >= 0:
		rng.seed = rng_seed
	else:
		rng.randomize()
	_t = 0.0
	pair = -1
	state = NEVER
	_burns(0.0)
	if rng.randf() < float(cfg["chance"]):
		var can := burning()
		pair = can[rng.randi() % can.size()]
		state = WAITING
		_at = rng.randf_range(float(cfg["after"][0]), float(cfg["after"][1]))
		_burn = rng.randf_range(float(cfg["burn"][0]), float(cfg["burn"][1]))
	set_process(state != NEVER)

# The pairs that may burn: the others hang dead for good.
func burning() -> Array:
	return range(lanterns.size()).filter(func(i: int) -> bool: return bool(cfg["pairs"][i].get("burns", true)))

# m from the player to the middle of the burning pair.
func distance() -> float:
	if eye == null or not eye.is_inside_tree():
		return INF
	var l: Dictionary = lanterns[pair]
	return eye.global_position.distance_to((l["node"] as Node3D).global_transform * (((l["ends"][0] as Transform3D).origin + (l["ends"][1] as Transform3D).origin) * 0.5))

func _process(delta: float) -> void:
	step(delta)

func step(delta: float) -> void:
	if state == NEVER or state == DONE:
		return
	_t += delta
	var far := distance()
	if state == WAITING:
		if _t >= _at and far > float(cfg["far_m"]):
			state = BURNING
			_t = 0.0
		return
	if far < float(cfg["near_m"]) and (state == BURNING or _down > float(cfg["sink"])):
		state = FADING
		_down = float(cfg["sink"])
	elif state == BURNING and _t >= _burn:
		state = FADING
		_down = float(cfg["fade_out"])
	if state == BURNING:
		_burns(minf(level + delta / float(cfg["fade_in"]), 1.0))
	else:
		_burns(maxf(level - delta / _down, 0.0))
		if level <= 0.0:
			state = DONE
			set_process(false)

func _burns(k: float) -> void:
	level = k
	for i in lanterns.size():
		var mi: MeshInstance3D = lanterns[i]["glow"]
		mi.visible = i == pair and k > 0.0
		if mi.visible:
			(mi.mesh.surface_get_material(0) as ShaderMaterial).set_shader_parameter("lit", k)
