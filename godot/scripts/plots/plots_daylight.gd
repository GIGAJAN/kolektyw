# The light over the allotments follows the game clock (#979): night, dawn, an overcast day, dusk, blue dusk. Called by plots_site.gd last.
# "night" is not in the phases of data/plots/site.json "daylight": it is whatever the site has set up by then (site.json "night" and
# "moon", the scene's sky), so the night cannot drift away from the accepted look. The other phases say everything themselves.
# One light and one glow do the whole day: the moon's DirectionalLight3D is also the pale light of the day, the glow of the far
# town is also the last light in the west. So no phase costs a draw call more than the night.
extends Node

const GameData := preload("res://scripts/game_data.gd")
const Pal := preload("res://scripts/palette.gd")
const SKY := ["top", "horizon", "cloud", "stars", "moon_vis"]  # uniforms of place_sky.gdshader
const WOOD := ["fog_color", "fog_begin", "fog_end", "fog_most", "tone_spread", "foot_dark"]  # and of forest_wall.gdshader

var now: Dictionary          # what is set at the moment, the same keys as a phase
var lamps_lit := true

var _cfg: Dictionary
var _phases := {}
var _site: Node3D
var _env: Environment
var _sky: ShaderMaterial
var _sun: DirectionalLight3D
var _wood: ShaderMaterial
var _glow: MeshInstance3D
var _lamp: Node3D
var _glass: StandardMaterial3D
var _bulb: Color
var _gs: Node
var _hour := -1.0
var _wait := 0.0
var _forced := -1.0  # an hour held whatever the clock says (the finale is at night, #867)

static func build(site: Node3D, cfg: Dictionary) -> void:
	var d: Node = new()
	d.name = "Daylight"
	d.process_mode = Node.PROCESS_MODE_ALWAYS  # the bed moves the clock while the game stands still
	d._cfg = cfg["daylight"]
	d._site = site
	site.add_child(d)

func _ready() -> void:
	_gs = get_node_or_null("/root/GameState")
	_env = (_site.get_node("WorldEnvironment") as WorldEnvironment).environment
	_sky = _env.sky.sky_material as ShaderMaterial
	_sun = _site.get_node("Moon")
	_wood = (_site.get_node("DarkEdge/Wood") as MeshInstance3D).material_override as ShaderMaterial
	_glow = _site.get_node("FarGlow")
	_lamp = _site.get_node("LampPost")
	_glass = (_lamp.get_node("Glass") as MeshInstance3D).material_override as StandardMaterial3D
	_bulb = _glass.albedo_color
	_phases["night"] = _as_built()
	for title: String in _cfg["phases"]:
		var p := {}
		for k: String in _cfg["phases"][title]:
			var v: Variant = _cfg["phases"][title][k]
			if v is Dictionary:  # a palette colour times share, like the fog of the night
				p[k] = ((Pal as GDScript).get_script_constant_map()[v["color"]] as Color) * float(v["share"])
				(p[k] as Color).a = 1.0
			elif not v is String:
				p[k] = float(v)
		_phases[title] = p
	_look_at_the_clock()

func _process(delta: float) -> void:
	_wait -= delta
	if _wait <= 0.0:
		_wait = float(_cfg["every"])
		_look_at_the_clock()

# Holds the light of this hour until release().
func force(hour: float) -> void:
	_forced = hour
	_look_at_the_clock()

func release() -> void:
	_forced = -1.0
	_hour = -1.0  # everything is set again, also what was changed meanwhile
	_look_at_the_clock()

func _look_at_the_clock() -> void:
	var hour := 23.0 if _gs == null else float(_gs.state["minutes"]) / 60.0
	if _forced >= 0.0:
		hour = _forced
	if hour != _hour:
		_hour = hour
		_apply(at_hour(hour))
		DarkEdge.at_hour(_site, hour)  # the undergrowth of the day or of the night (#996)
		_lamps(not (hour >= float(_cfg["lamps"]["off"]) and hour < float(_cfg["lamps"]["on"])))

func _as_built() -> Dictionary:
	var n: Dictionary = _site.get("_cfg")["night"]["glow"]
	var m: Dictionary = _site.get("_cfg")["moon"]
	var p := {"ambient": _env.ambient_light_color, "ambient_energy": _env.ambient_light_energy, "fog": _env.fog_light_color,
		"fog_begin": _env.fog_depth_begin, "fog_end": _env.fog_depth_end,
		"sun": _sun.light_color, "sun_energy": _sun.light_energy, "sun_yaw": float(m["yaw"]), "sun_height": float(m["height"]), "sun_shadow": _sun.shadow_opacity,
		"glow": (_glow.material_override as ShaderMaterial).get_shader_parameter("color"), "glow_strength": float(n["strength"]), "glow_yaw": float(n["yaw"]), "glow_high": float(n["high"])}
	for k: String in SKY:
		p["sky_" + k] = _sky.get_shader_parameter(k)
	for k: String in WOOD:
		p["wood_" + k] = _wood.get_shader_parameter(k)
	return p

# The state of the light at any hour: between two entries of "hours" one phase goes over into the next.
func at_hour(hour: float) -> Dictionary:
	var hours: Array = _cfg["hours"]
	var i := hours.size() - 1
	while i >= 0 and float(hours[i][0]) > hour:
		i -= 1
	var from: Array = hours[i]  # before the first entry: -1, the last one of yesterday
	var to: Array = hours[(i + 1) % hours.size()]
	var a: Dictionary = _phases[from[1]]
	if from[1] == to[1]:
		return a.duplicate()
	var k := (hour - float(from[0])) / (float(to[0]) - float(from[0]))
	var p := {}
	for key: String in a:
		p[key] = lerp(a[key], _phases[to[1]][key], k)
	# The light and the glow never travel across the sky: one goes out where it stands, the next comes up in its own place.
	_hand_over(p, a, _phases[to[1]], k, "sun_energy", ["sun_yaw", "sun_height", "sun"])
	_hand_over(p, a, _phases[to[1]], k, "glow_strength", ["glow_yaw", "glow_high", "glow"])
	return p

func _hand_over(p: Dictionary, a: Dictionary, b: Dictionary, k: float, strength: String, rest: Array) -> void:
	if a[rest[0]] == b[rest[0]]:
		return
	p[strength] = float(a[strength]) * maxf(0.0, 1.0 - 2.0 * k) + float(b[strength]) * maxf(0.0, 2.0 * k - 1.0)
	for key: String in rest:
		p[key] = a[key] if k < 0.5 else b[key]

func _apply(p: Dictionary) -> void:
	now = p
	_env.ambient_light_color = p["ambient"]
	_env.ambient_light_energy = p["ambient_energy"]
	_env.fog_light_color = p["fog"]
	_env.fog_depth_begin = p["fog_begin"]
	_env.fog_depth_end = p["fog_end"]
	for k: String in SKY:
		_sky.set_shader_parameter(k, p["sky_" + k])
	for k: String in WOOD:
		_wood.set_shader_parameter(k, p["wood_" + k])
	_wood.set_shader_parameter("sky_color", p["sky_horizon"])
	var yaw := deg_to_rad(float(p["sun_yaw"]))
	var up := deg_to_rad(float(p["sun_height"]))
	_sun.basis = Basis.looking_at(-Vector3(-sin(yaw) * cos(up), sin(up), -cos(yaw) * cos(up)))
	_sun.light_color = p["sun"]
	_sun.light_energy = p["sun_energy"]
	_sun.shadow_opacity = p["sun_shadow"]
	var built: Dictionary = _site.get("_cfg")["night"]["glow"]
	_glow.visible = float(p["glow_strength"]) > 0.001
	_glow.rotation.y = deg_to_rad(float(p["glow_yaw"]) - float(built["yaw"]))
	_glow.scale.y = float(p["glow_high"]) / float(built["high"])
	var mat := _glow.material_override as ShaderMaterial
	mat.set_shader_parameter("color", p["glow"])
	mat.set_shader_parameter("strength", p["glow_strength"])

# Nobody burns a bulb or paraffin by day. The red lamp on the capsule is a warning and blinks on (plots_elevator.gd).
func _lamps(on: bool) -> void:
	lamps_lit = on
	(_lamp.get_node("Light") as Light3D).visible = on
	_glass.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED if on else BaseMaterial3D.SHADING_MODE_PER_PIXEL
	_glass.albedo_color = _bulb if on else Pal.CAB_GLASS
	_site.get_node("Shelter").set("lit", on)
	_site.get_node("Sheds").set("lit", on)
	_site.get_node("Build").set("lit", on)
	_site.get_node("Guardhouse").set("lit", on)
	_site.get_node("ElevatorSite").set("lit", on)
