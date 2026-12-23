# Bakes one exported place into a Godot scene.
#   godot --headless --path godot -s res://tools/bake_place.gd -- cellar
# Input : res://places/<id>/<id>.glb + <id>.place.json   (made by tools/export_place.html, see docs/GODOT_PORTING.md)
# Output: res://scenes/places/<id>.tscn  = the glb (look), box colliders, lights, WorldEnvironment (fog, tonemap, sky),
#         Marker3D "Spawn" and the Player placed at the spawn, looking at the JS "lookAt" point,
#         the PS1 screen effect (RetroPass), and what data/place_setup.json lists for the place:
#         doors (PlaceDoor), ambience (Sounds), dust (DustHaze), a night-sky shader, and the space elevator build site
#         (ElevatorSite: its own glb + the json "stageColliders", scripts/elevator_site.gd shows the chosen stage).
# Re-runnable: it overwrites the .tscn. Look only: no game logic.
extends SceneTree

const POST_IMPORT := "res://tools/place_post_import.gd"
const TUNING := "res://data/godot_tuning.json"
const PLAYER_SCENE := "res://scenes/player.tscn"
const SETUP := "res://data/place_setup.json"       # hand-written extras per place
const SKY_DATA := "res://data/sky.json"            # moon / star colours of the JS sky
const SKY_SHADER := "res://shaders/place_sky.gdshader"
const RETRO_SCRIPT := "res://scripts/retro_pass.gd"
const DOOR_SCRIPT := "res://scripts/place_door.gd"
const RAID_SCRIPT := "res://scripts/raid_run.gd"
const SOUNDS_SCRIPT := "res://scripts/place_sounds.gd"
const DUST_SCRIPT := "res://scripts/dust_haze.gd"
const MAP_SCRIPT := "res://scripts/location_map.gd"
const SITE_SCRIPT := "res://scripts/elevator_site.gd"
const LOCAL_PROPS_SCRIPT := "res://scripts/local_props.gd"
const PROPS_INDEX := "res://props/props_index.json"  # sizes written by tools/restyle_props.gd

var _id := ""
var _data: Dictionary = {}
var _tune: Dictionary = {}
var _setup: Dictionary = {}  # this place's entry of place_setup.json (empty if none)
var _root: Node3D

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	if args.is_empty():
		push_error("usage: godot --headless --path godot -s res://tools/bake_place.gd -- <place id>")
		quit(1)
		return
	_id = args[0]
	quit(_bake())

func _bake() -> int:
	var glb := "res://places/%s/%s.glb" % [_id, _id]
	# A place built in Godot (the cellar, #659: tools/build_cellar.gd) brings its look as <id>_look.scn instead of an exported glb.
	var own_look := "res://places/%s/%s_look.scn" % [_id, _id]
	var native := FileAccess.file_exists(own_look)
	var json_path := "res://places/%s/%s.place.json" % [_id, _id]
	if not (native or FileAccess.file_exists(glb)) or not FileAccess.file_exists(json_path):
		push_error("missing %s or %s: run tools/godot-export/run_export.mjs %s first" % [glb, json_path, _id])
		return 1
	_data = JSON.parse_string(FileAccess.get_file_as_string(json_path)) as Dictionary
	_tune = JSON.parse_string(FileAccess.get_file_as_string(TUNING)) as Dictionary
	if _data.is_empty() or _tune.is_empty():
		push_error("cannot read %s or %s" % [json_path, TUNING])
		return 1
	_setup = (JSON.parse_string(FileAccess.get_file_as_string(SETUP)) as Dictionary).get(_id, {}) as Dictionary
	if not native and not _ensure_import(glb):
		return 1
	var site_cfg := _setup.get("elevatorSite", {}) as Dictionary
	if not site_cfg.is_empty() and not _ensure_import("res://places/%s/%s.glb" % [_id, site_cfg["glb"]]):
		return 1
	var packed_look := ResourceLoader.load(own_look if native else glb, "PackedScene", ResourceLoader.CACHE_MODE_REPLACE) as PackedScene
	if packed_look == null:
		push_error("cannot load %s" % (own_look if native else glb))
		return 1

	_root = Node3D.new()
	_root.name = _id.capitalize().replace(" ", "")
	var look := packed_look.instantiate()
	look.name = "Look"
	_root.add_child(look)
	look.owner = _root  # the glb stays ONE instance in the .tscn; its meshes and textures stay in the .glb

	_add_colliders()
	_add_walk_meshes(look)
	_add_lights()
	_add_environment()
	var yaw_pitch := _add_spawn_and_player()
	_add_retro()
	_add_doors()
	_add_raid()
	_add_map_board()
	_add_chalk_board()
	_add_sounds()
	_add_dust()
	var site_look := _add_elevator_site()
	_add_props()
	_add_local_props()
	_add_pickups()
	_add_cellar_stations()

	var scene := PackedScene.new()
	var err := scene.pack(_root)
	if err != OK:
		push_error("pack failed: %d" % err)
		return 1
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("res://scenes/places"))
	var out := "res://scenes/places/%s.tscn" % _id
	err = ResourceSaver.save(scene, out)
	if err != OK:
		push_error("save failed: %d" % err)
		return 1
	_report_colours(look)
	if site_look != null:
		_report_colours(site_look)
	print("BAKE OK: %s (%d colliders, %d lights, spawn yaw %.1f deg)" % [out, (_data["colliders"] as Array).size(), (_data["lights"] as Array).size(), rad_to_deg(yaw_pitch.x)])
	_root.free()
	return 0

# --- glb import settings -------------------------------------------------------------------

# Godot writes <id>.glb.import itself the first time. We need two non-default settings: textures embedded
# (no 30 extra PNGs next to the glb) and the post-import script (palette materials, no fog on the yard).
func _ensure_import(glb: String) -> bool:
	var imp := glb + ".import"
	if not FileAccess.file_exists(imp):
		_run_import()
	if not FileAccess.file_exists(imp):
		push_error("Godot did not create %s" % imp)
		return false
	var text := FileAccess.get_file_as_string(imp)
	var fixed := _set_param(_set_param(text, "gltf/embedded_image_handling", "3"), "import_script/path", '"%s"' % POST_IMPORT)
	fixed = _stamp_subresources(fixed)
	if fixed != text:
		var f := FileAccess.open(imp, FileAccess.WRITE)
		f.store_string(fixed)
		f.close()
		_run_import()
	return true

# The post-import script reads the palette materials, but Godot only re-imports a glb when its .import text changes.
# So the .import carries a stamp of the palette (materials, their wear textures and wear_materials.json): a changed material changes the stamp and the glb is imported again.
func _palette_stamp() -> String:
	var parts: PackedStringArray = []
	var dir := DirAccess.open("res://materials")
	for file in dir.get_files():
		if file.get_extension() == "tres":
			parts.append(FileAccess.get_file_as_string("res://materials/" + file))
	parts.append(FileAccess.get_file_as_string(POST_IMPORT))
	# The post-import script also reads the wear textures and their settings (#445): hash those too.
	parts.append(FileAccess.get_file_as_string("res://data/wear_materials.json"))
	var tex := DirAccess.open("res://materials/tex")
	if tex != null:
		for file in tex.get_files():
			if file.get_extension() == "png":
				parts.append(FileAccess.get_md5("res://materials/tex/" + file))
	return "\n".join(parts).md5_text()

# Godot rewrites a .import file with only the params it knows, so a stamp of its own would be dropped again. `_subresources`
# is a param it keeps as it is, so the stamp lives in that dictionary (nothing reads a "palette_stamp" key there). Result: the
# committed .import text changes whenever the materials, textures or post-import script change, and every checkout re-imports.
func _stamp_subresources(text: String) -> String:
	var start := text.find("\n_subresources=") + 1
	if start == 0:
		return text.rstrip("\n") + '\n_subresources={"palette_stamp": "%s"}\n' % _palette_stamp()
	var open := text.find("{", start)
	var depth := 0
	var close := open
	for k in range(open, text.length()):
		if text[k] == "{":
			depth += 1
		elif text[k] == "}":
			depth -= 1
			if depth == 0:
				close = k
				break
	var dict := str_to_var(text.substr(open, close - open + 1)) as Dictionary
	dict["palette_stamp"] = _palette_stamp()
	return text.substr(0, open) + var_to_str(dict) + text.substr(close + 1)

func _set_param(text: String, key: String, value: String) -> String:
	var re := RegEx.new()
	re.compile("(?m)^" + key + "=.*$")
	return re.sub(text, key + "=" + value)

func _run_import() -> void:
	var out := []
	OS.execute(OS.get_executable_path(), ["--headless", "--path", ProjectSettings.globalize_path("res://"), "--import"], out, true)

# --- helpers --------------------------------------------------------------------------------

func _add(parent: Node, node: Node, node_name: String) -> void:
	node.name = node_name
	parent.add_child(node)
	node.owner = _root

func _v3(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

func _col(hex: String) -> Color:
	return Color.html(hex)

# --- colliders: JS Box3 list -> StaticBody3D + BoxShape3D (the player is a CharacterBody3D, layer 1) ---

func _add_colliders() -> void:
	var holder := Node3D.new()
	_add(_root, holder, "Colliders")
	var n := 0
	for c in _data["colliders"]:
		n += 1
		_add_box(holder, "Collider%02d" % n, _v3(c["center"]), _v3(c["size"]))
	# The JS code treats y = groundY as ground everywhere and "ceiling" as the limit of a jump: no meshes, so explicit slabs.
	var gy: float = float(_data.get("groundY", 0.0))
	if _data.get("walkMeshes") == null:  # an uneven ground (the depot's ditch) is walked on its own meshes instead (_add_walk_meshes)
		_add_box(holder, "Ground", Vector3(0, gy - 0.5, 0), Vector3(200, 1, 200))
	if _data.get("ceiling") != null:
		_add_box(holder, "Ceiling", Vector3(0, float(_data["ceiling"]) + 0.5, 0), Vector3(200, 1, 200))

# The depot's ground has holes (ditch, culvert, inspection pits), so a flat slab will not do: the meshes the export names in
# "walkMeshes" (the ground, the banks, the culvert floor) get exact triangle collision.
func _add_walk_meshes(look: Node) -> void:
	if _data.get("walkMeshes") == null:
		return
	var holder := Node3D.new()
	_add(_root, holder, "WalkMeshes")
	var wb := 0
	for b in (_data.get("walkBoxes", []) as Array):  # flat or sloped boxes (the hall's inspection pits)
		wb += 1
		var body := _add_box(holder, "WalkBox%02d" % wb, _v3(b["center"]), _v3(b["size"]))
		body.rotation.x = float(b.get("rotX", 0.0))
	for mesh_name in _data["walkMeshes"]:
		var mi := look.find_child(String(mesh_name), true, false) as MeshInstance3D
		if mi == null:
			push_warning("walk mesh %s not found in the glb" % mesh_name)
			continue
		var xf := Transform3D.IDENTITY  # the mesh's transform inside the glb (the glb itself sits at the origin)
		var n: Node = mi
		while n != look:
			xf = (n as Node3D).transform * xf
			n = n.get_parent()
		var body := StaticBody3D.new()
		body.transform = xf
		_add(holder, body, String(mesh_name))
		var shape := CollisionShape3D.new()
		shape.shape = mi.mesh.create_trimesh_shape()
		_add(body, shape, "Shape")

func _add_box(parent: Node, node_name: String, center: Vector3, size: Vector3) -> StaticBody3D:
	var body := StaticBody3D.new()
	body.position = center
	_add(parent, body, node_name)
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	_add(body, shape, "Shape")
	return body

# --- lights ----------------------------------------------------------------------------------

func _add_lights() -> void:
	var holder := Node3D.new()
	_add(_root, holder, "Lights")
	var scale_by: Dictionary = _tune["lightScale"]
	var n := 0
	for l in _data["lights"]:
		if float(l["intensity"]) <= 0.0:
			continue  # off in the exported state (e.g. window light at night): the Godot port has no clock yet
		n += 1
		var pos := _v3(l["position"])
		var light: Light3D
		match String(l["type"]):
			"directional":
				var d := DirectionalLight3D.new()
				d.light_energy = float(l["intensity"]) * float(scale_by["directional"])
				d.directional_shadow_max_distance = float(_tune["directionalShadowMaxDistance"])
				d.directional_shadow_mode = DirectionalLight3D.SHADOW_ORTHOGONAL
				light = d
			"spot":
				var s := SpotLight3D.new()
				var e := float(l["intensity"]) * float(scale_by["spot"])
				s.light_energy = e
				s.spot_range = _range_for(l, e)
				s.spot_attenuation = float(l["decay"])
				s.spot_angle = rad_to_deg(float(l["angle"]))
				light = s
			_:
				var o := OmniLight3D.new()
				var e2 := float(l["intensity"]) * float(scale_by["omni"])
				o.light_energy = e2
				o.omni_range = _range_for(l, e2)
				o.omni_attenuation = float(l["decay"])  # three's decay = Godot's attenuation exponent (inverse square at 2)
				light = o
		light.light_color = _col(String(l["color"]))
		light.shadow_enabled = bool(l["castShadow"])
		var dir := Vector3.ZERO
		if l.has("target"):
			dir = _v3(l["target"]) - pos
		light.transform = Transform3D(Basis.looking_at(dir, Vector3.UP) if dir.length() > 0.0001 else Basis.IDENTITY, pos)
		_add(holder, light, "%s%02d" % [String(l["type"]).capitalize(), n])
		if l.get("flicker") is Dictionary and light is OmniLight3D:  # a bad bulb (scripts/lamp_flicker.gd), timing from the light's own data
			light.set_script(load("res://scripts/lamp_flicker.gd"))
			light.set("timing", l["flicker"])
			light.set("bulb_path", NodePath("../../Look/%s_lamp/Bulb" % l.get("id", "")))

# three: distance 0 = no cut-off. Godot needs a finite range: where the light has faded to omniRangeFloor.
func _range_for(l: Dictionary, energy: float) -> float:
	var dist := float(l.get("distance", 0.0))
	if dist > 0.0:
		return dist
	return clampf(sqrt(energy / float(_tune["omniRangeFloor"])), 2.0, float(_tune["omniRangeMax"]))

# --- environment: fog, tonemap, exposure, background/sky, ambient --------------------------------

func _add_environment() -> void:
	var env := Environment.new()
	match String(_data["toneMapping"]):
		"aces": env.tonemap_mode = Environment.TONE_MAPPER_ACES
		"reinhard": env.tonemap_mode = Environment.TONE_MAPPER_REINHARDT
		"linear": env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
		_: env.tonemap_mode = Environment.TONE_MAPPER_LINEAR
	env.tonemap_exposure = float(_data["exposure"]) * float(_tune["exposureScale"])

	var sky: Variant = _data.get("sky")
	if sky is Dictionary and _setup.has("sky"):
		var night := Sky.new()
		night.sky_material = _night_sky_material(sky as Dictionary)
		night.process_mode = Sky.PROCESS_MODE_QUALITY  # the cube is only for reflections/ambient: update it rarely
		night.radiance_size = Sky.RADIANCE_SIZE_32      # nothing reads the sky's reflections: keep the cube tiny
		env.background_mode = Environment.BG_SKY
		env.sky = night
	elif sky is Dictionary:
		var mat := ProceduralSkyMaterial.new()
		mat.sky_top_color = _col(sky["top"])
		mat.sky_horizon_color = _col(sky["horizon"])
		mat.ground_horizon_color = _col(sky["horizon"])
		mat.ground_bottom_color = _col(sky["horizon"])
		mat.sun_angle_max = 0.0  # JS has its own sun/moon; the procedural sky disc is not wanted
		mat.sun_curve = 0.0
		var s := Sky.new()
		s.sky_material = mat
		env.background_mode = Environment.BG_SKY
		env.sky = s
	else:
		env.background_mode = Environment.BG_COLOR
		env.background_color = _col(String(_data["background"]))

	var fog: Variant = _data.get("fog")
	if fog is Dictionary:
		env.fog_enabled = true
		env.fog_light_color = _col(fog["color"])
		env.fog_sky_affect = 0.0  # three's fog does not touch the sky dome
		if String(fog["mode"]) == "linear":
			env.fog_mode = Environment.FOG_MODE_DEPTH
			env.fog_depth_begin = float(fog["near"])
			env.fog_depth_end = float(fog["far"])
			env.fog_depth_curve = 1.0
			env.fog_density = 1.0
		else:
			env.fog_mode = Environment.FOG_MODE_EXPONENTIAL
			env.fog_density = float(fog["density"])

	# three's hemisphere light has no Godot twin: its average colour becomes flat ambient light.
	var amb := Color(0, 0, 0)
	for a in _data["ambient"]:
		var c := _col(String(a["color"]))
		if a["groundColor"] != null:
			c = c.lerp(_col(String(a["groundColor"])), 0.5)
		amb += c * float(a["intensity"])
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(minf(amb.r, 1.0), minf(amb.g, 1.0), minf(amb.b, 1.0))
	env.ambient_light_energy = float(_tune["lightScale"]["ambient"]) * maxf(1.0, maxf(amb.r, maxf(amb.g, amb.b)))
	var we := WorldEnvironment.new()
	we.environment = env
	_add(_root, we, "WorldEnvironment")

# The night sky shader (shaders/place_sky.gdshader): colours from the JS export, the rest from place_setup.json "sky".
func _night_sky_material(sky: Dictionary) -> ShaderMaterial:
	var cfg := _setup["sky"] as Dictionary
	var js_sky := (JSON.parse_string(FileAccess.get_file_as_string(SKY_DATA)) as Dictionary)["SKY"] as Dictionary
	var m := ShaderMaterial.new()
	m.shader = load(SKY_SHADER) as Shader
	m.set_shader_parameter("top", _col(sky["top"]))
	m.set_shader_parameter("horizon", _col(sky["horizon"]))
	m.set_shader_parameter("moon_color", Color.hex((int(js_sky["moonColor"]) << 8) | 0xff))
	m.set_shader_parameter("star_color", Color.hex((int(js_sky["starColor"]) << 8) | 0xff))
	m.set_shader_parameter("moon_dir", _v3(cfg["moonDir"]))
	m.set_shader_parameter("cloud", float(cfg["cloud"]))
	m.set_shader_parameter("stars", float(cfg["stars"]))
	m.set_shader_parameter("moon_vis", float(cfg["moonVis"]))
	m.set_shader_parameter("phase", float(cfg["phase"]))
	m.set_shader_parameter("wind_start", Vector2(cfg["windStart"][0], cfg["windStart"][1]))
	m.set_shader_parameter("wind_rate", Vector2(cfg["windRate"][0], cfg["windRate"][1]))
	return m

# --- spawn + player ------------------------------------------------------------------------

# Returns Vector2(yaw, pitch) of the view in radians.
func _add_spawn_and_player() -> Vector2:
	var sp: Dictionary = _data["spawn"]
	var pos := _v3(sp["position"])
	var look_at := _v3(sp["lookAt"])
	var d := look_at - pos
	# Godot looks down -Z: yaw turns the body, pitch tilts the head (eye height 1.7 m, data/player.json).
	var yaw := atan2(-d.x, -d.z)
	var pitch := atan2(look_at.y - 1.7, Vector2(d.x, d.z).length())
	var marker := Marker3D.new()
	marker.position = pos
	marker.rotation.y = yaw
	_add(_root, marker, "Spawn")
	var player := (load(PLAYER_SCENE) as PackedScene).instantiate() as Node3D
	player.position = pos
	player.rotation.y = yaw
	_add(_root, player, "Player")
	_root.set_editable_instance(player, true)  # lets the .tscn keep the pitch of the Head node
	(player.get_node("Head") as Node3D).rotation.x = pitch
	return Vector2(yaw, pitch)

# --- extras: screen effect, doors, sounds, dust -----------------------------------------------

# The PS1 look for every place (scripts/retro_pass.gd).
func _add_retro() -> void:
	var retro := CanvasLayer.new()
	retro.set_script(load(RETRO_SCRIPT))
	_add(_root, retro, "RetroPass")

# place_setup.json "doors": one PlaceDoor (scripts/place_door.gd) per door.
func _add_doors() -> void:
	var n := 0
	for d in _setup.get("doors", []):
		n += 1
		var door := Node3D.new()
		door.set_script(load(DOOR_SCRIPT))
		door.position = _v3(d["position"])
		door.set("target_place", String(d["target"]))
		door.set("prompt_text", String(d["text"]))
		door.set("max_distance", float(d.get("maxDistance", 2.6)))
		_add(_root, door, "PlaceDoor%02d" % n)

# place_setup.json "raid": true + "vehicle": {kind, position, yawDeg}: the raid timer and the parked vehicle (scripts/raid_run.gd).
func _add_raid() -> void:
	if not bool(_setup.get("raid", false)):
		return
	var v := _setup.get("vehicle", {}) as Dictionary
	var run := Node3D.new()
	run.set_script(load(RAID_SCRIPT))
	run.set("place_id", _id)
	run.set("vehicle_kind", String(v.get("kind", "car")))
	run.set("vehicle_position", _v3(v.get("position", [0, 0, 0])))
	run.set("vehicle_yaw_deg", float(v.get("yawDeg", 0.0)))
	run.set("vehicle_collider", bool(v.get("collider", true)))  # false where the export already has the vehicle's box (depot)
	_add(_root, run, "RaidRun")

# place_setup.json "mapBoard": the travel map on the wall (scripts/location_map.gd builds the board and the map panel).
func _add_map_board() -> void:
	var cfg := _setup.get("mapBoard", {}) as Dictionary
	if cfg.is_empty():
		return
	var board := Node3D.new()
	board.set_script(load(MAP_SCRIPT))
	board.position = _v3(cfg["position"])
	board.rotation.y = deg_to_rad(float(cfg.get("yawDeg", 0.0)))
	_add(_root, board, "MapBoard")

# place_setup.json "chalkBoard": the black patch for chalk on the wall (scripts/chalk_board.gd, #953).
func _add_chalk_board() -> void:
	var cfg := _setup.get("chalkBoard", {}) as Dictionary
	if cfg.is_empty():
		return
	var board := Node3D.new()
	board.set_script(load("res://scripts/chalk_board.gd"))
	board.position = _v3(cfg["position"])
	board.rotation_degrees = Vector3(0.0, float(cfg.get("yawDeg", 0.0)), float(cfg.get("tiltDeg", 0.0)))
	_add(_root, board, "ChalkBoard")

# place_setup.json "props": restyled CC0 props (godot/props/<pack>/<name>.glb, see tools/restyle_props.gd), each
# {"prop": "<pack>/<name>", "position": [x,y,z], "yawDeg", "pitchDeg"?, "collide"?: false}. Origin = bottom centre, so y is the
# floor (or the tabletop). Solid ones get a box collider from props_index.json (swapped for yaw near 90/270).
func _add_props() -> void:
	var list := _setup.get("props", []) as Array
	if list.is_empty():
		return
	var index := JSON.parse_string(FileAccess.get_file_as_string(PROPS_INDEX)) as Dictionary
	var files: PackedStringArray = []
	for p in list:
		var f := "res://props/%s.glb" % p["prop"]
		if not files.has(f):
			files.append(f)
	_ensure_props_import(files)
	var group := Node3D.new()
	_add(_root, group, "Props")
	var n := 0
	for p in list:
		var packed := ResourceLoader.load("res://props/%s.glb" % p["prop"], "PackedScene", ResourceLoader.CACHE_MODE_REPLACE) as PackedScene
		if packed == null:
			push_error("cannot load prop %s" % p["prop"])
			continue
		var pname := String(p["prop"]).get_file()
		var node := packed.instantiate() as Node3D
		node.position = _v3(p["position"])
		node.rotation = Vector3(deg_to_rad(float(p.get("pitchDeg", 0.0))), deg_to_rad(float(p.get("yawDeg", 0.0))), 0.0)
		node.scale = Vector3.ONE * float(p.get("scale", 1.0))  # e.g. a rug that came out too big
		_add(group, node, "%s%d" % [pname.capitalize().replace(" ", ""), n])
		n += 1
		if bool(p.get("collide", true)) and index.has(p["prop"]):
			var sz := index[p["prop"]] as Array
			var yaw := absf(fposmod(float(p.get("yawDeg", 0.0)), 180.0) - 90.0) < 45.0
			var size := Vector3(sz[2], sz[1], sz[0]) if yaw else Vector3(sz[0], sz[1], sz[2])
			var pos := _v3(p["position"])
			_add_box(group, "Collider_%s%d" % [pname, n], Vector3(pos.x, pos.y + size.y / 2.0, pos.z), size)

# place_setup.json "localProps": props from licensed packs (not in the repo): the node loads them at run time and skips what is missing.
func _add_local_props() -> void:
	if not (_setup.get("localProps", []) as Array).is_empty():
		var node := Node3D.new()
		node.set_script(load(LOCAL_PROPS_SCRIPT))
		node.set("place_id", _id)
		_add(_root, node, "LocalProps")

# data/pickups.json: floor items of this place (picked up with E into the bag), spawned at run time by pickup_spawner.gd.
func _add_pickups() -> void:
	var all := JSON.parse_string(FileAccess.get_file_as_string("res://data/pickups.json")) as Dictionary
	if all.has(_id):
		var node := Node3D.new()
		node.set_script(load("res://scripts/pickup_spawner.gd"))
		node.set("place_id", _id)
		_add(_root, node, "Pickups")

# place_setup.json "stations": cellar stash (wardrobe panel) and barrel stove, scripts that add their own interaction.
func _add_cellar_stations() -> void:
	var st := _setup.get("stations", {}) as Dictionary
	# To add a station: one line here + `"<key>": true` in place_setup.json "stations".
	var scripts := {"stash": ["stash_panel", "Stash"], "stove": ["stove_station", "Stove"], "strip": ["strip_station", "StripBench"], "electronics": ["electronics_station", "ElectronicsBench"], "scrap": ["scrap_station", "ScrapStation"], "bed": ["bed_station", "Bed"], "radio": ["radio_station", "Radio"], "police": ["police_raid", "PoliceRaid"], "heat": ["heat_meter", "HeatMeter"], "phone": ["phone_station", "Phone"]}
	for key in scripts.keys():
		if st.has(key):
			var node := Node3D.new()
			node.set_script(load("res://scripts/%s.gd" % scripts[key][0]))
			# `true` keeps the script's own positions; a dictionary sets its exported ones, e.g. {"box_centre": [x, y, z]} (#659).
			if st[key] is Dictionary:
				for prop in (st[key] as Dictionary).keys():
					var v: Variant = st[key][prop]
					node.set(String(prop), _v3(v) if v is Array and (v as Array).size() == 3 else v)
			_add(_root, node, scripts[key][1])

# Props are plain glbs (not the place look): embed their textures in the glb (like place glbs) instead of PNGs beside it.
func _ensure_props_import(files: PackedStringArray) -> void:
	for f in files:
		if not FileAccess.file_exists(f + ".import"):
			_run_import()
			break
	var changed := false
	for f in files:
		var text := FileAccess.get_file_as_string(f + ".import")
		var fixed := _set_param(text, "gltf/embedded_image_handling", "3")
		if fixed != text:
			var w := FileAccess.open(f + ".import", FileAccess.WRITE)
			w.store_string(fixed)
			w.close()
			changed = true
	if changed:
		_run_import()

# place_setup.json "sounds": the ambience player (scripts/place_sounds.gd).
func _add_sounds() -> void:
	if not _setup.has("sounds"):
		return
	var sounds := Node3D.new()
	sounds.set_script(load(SOUNDS_SCRIPT))
	sounds.set("place_id", _id)
	_add(_root, sounds, "Sounds")

# place_setup.json "dust": drifting motes around the player (scripts/dust_haze.gd).
func _add_dust() -> void:
	if not _setup.has("dust"):
		return
	var dust := GPUParticles3D.new()
	dust.set_script(load(DUST_SCRIPT))
	dust.set("place_id", _id)
	_add(_root, dust, "DustHaze")

# place_setup.json "elevatorSite": the build site (scripts/elevator_site.gd) with its own glb, and the json "stageColliders"
# (boxes that are solid from a given stage on; the script switches them with the stage). Returns the glb instance (or null).
func _add_elevator_site() -> Node:
	var cfg := _setup.get("elevatorSite", {}) as Dictionary
	if cfg.is_empty():
		return null
	var packed := ResourceLoader.load("res://places/%s/%s.glb" % [_id, cfg["glb"]], "PackedScene", ResourceLoader.CACHE_MODE_REPLACE) as PackedScene
	if packed == null:
		push_error("cannot load the elevator site glb")
		return null
	var site := Node3D.new()
	site.set_script(load(SITE_SCRIPT))
	site.set("stage", int(cfg.get("stage", 0)))
	_add(_root, site, "ElevatorSite")
	var look := packed.instantiate()
	look.name = "Look"
	site.add_child(look)
	look.owner = _root
	var holder := Node3D.new()
	_add(site, holder, "Colliders")
	var n := 0
	for c in _data.get("stageColliders", []):
		n += 1
		var body := _add_box(holder, "StageCollider%02d" % n, _v3(c["center"]), _v3(c["size"]))
		body.set_meta("from_stage", int(c["from"]))
	return look

# --- palette report -------------------------------------------------------------------------

# Flat colours that are not a palette material (place_post_import.gd swaps the ones that are). Printed for the PR.
func _report_colours(look: Node) -> void:
	var other: Dictionary = {}
	var pal := 0
	var stack: Array = [look]
	while not stack.is_empty():
		var o: Node = stack.pop_back()
		stack.append_array(o.get_children())
		if not (o is MeshInstance3D and (o as MeshInstance3D).mesh != null):
			continue
		var mesh := (o as MeshInstance3D).mesh
		for i in mesh.get_surface_count():
			var m := mesh.surface_get_material(i) as StandardMaterial3D
			if m == null:
				continue
			if m.resource_path.begins_with("res://materials/"):
				pal += 1
			elif m.albedo_texture == null:
				var key := "#" + m.resource_name.get_slice("_", 1).get_slice("|", 0)
				other[key] = int(other.get(key, 0)) + 1
	var keys := other.keys()
	keys.sort()
	print("PALETTE: %d surfaces use godot/materials; %d flat colours are NOT in the palette (JS raw colours):" % [pal, keys.size()])
	for k in keys:
		print("  %s x%d" % [k, other[k]])
