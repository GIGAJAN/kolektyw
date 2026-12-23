# Sheds you put up yourself on the allotments (#834): at a ruin stands a board with the price; E pays once, in money and metal
# from the shared store (the elevator's own way of counting it, elevator_logic.gd), and the shed goes up in front of you with
# knocks (elevator_growth.gd) and stays: GameState.state["sheds"], saved, and shared in a room by net_state.gd. Whoever stands
# here sees a friend's shed go up. What stood on the allotments from the start is not here (plots_sheds.gd).
# Numbers, prices and words: data/plots/build.json. Called by plots_site.gd.
extends Node3D

const GameData := preload("res://scripts/game_data.gd")
const Pal := preload("res://scripts/palette.gd")
const Interact := preload("res://scripts/interactable.gd")
const WorkHud := preload("res://scripts/work_hud.gd")
const Elevator := preload("res://scripts/elevator_logic.gd")
const Growth := preload("res://scripts/elevator_growth.gd")
const STATIONS := {"electronics": ["ElectronicsBench", preload("res://scripts/electronics_station.gd")]}  # the cellar's own, unchanged (#1032)
const SHADOWS := preload("res://scripts/plots/plots_layers.gd").BUILT_SHED  # own render layer: only it throws its lamp's shadow (#1001)

var lit := true:  # from dusk to dawn (plots_daylight.gd, #979)
	set(on):
		lit = on
		for id: String in _lamps:
			_light(id)

var _cfg: Dictionary
var _shown := {}   # id -> does the shed stand here (else its ruin)
var _lamps := {}   # id -> {"light", "glass", "clear", "cfg"}
var _hud: CanvasLayer
var _noise := FastNoiseLite.new()
var _t := 0.0

static func build(site: Node3D) -> void:
	var s: Node3D = new()
	s.name = "Build"
	s._cfg = GameData.load_data("plots/build")
	site.add_child(s)

# ---- the rules: no scene needed

static func is_built(gs: Node, id: String) -> bool:
	return int((gs.state["sheds"] as Dictionary).get(id, 0)) > 0

# What you still lack of the price: { "money": 230, "steel": 4.0 }, empty when you can pay.
static func missing(gs: Node, shed: Dictionary) -> Dictionary:
	var out := {}
	for id: String in shed["price"]:
		var left := float(shed["price"][id]) - Elevator.have(gs, id)
		if left > 1e-9:
			out[id] = left
	return out

# Pays the whole price once and saves. False, and nothing is taken, when it stands already or something is missing.
static func pay(gs: Node, shed: Dictionary) -> bool:
	if is_built(gs, shed["id"]) or not missing(gs, shed).is_empty():
		return false
	for id: String in shed["price"]:
		if id == "money":
			gs.state["money"] = int(gs.state["money"]) - int(shed["price"][id])
		else:
			gs.remove_metal(id, float(shed["price"][id]))
	gs.state["sheds"][shed["id"]] = 1
	gs.save_game()
	return true

# "Brakuje: 230 rub., 4 kg stali". Kilograms are rounded up, or "0 kg" could be missing.
static func missing_text(cfg: Dictionary, left: Dictionary) -> String:
	var parts := PackedStringArray()
	for id: String in left:
		if id == "money":
			parts.append(String(cfg["texts"]["money"]) % ceili(left[id]))
		else:
			var kg := ceilf(float(left[id]) * 10.0 - 1e-6) / 10.0
			parts.append(String(cfg["texts"]["metal"]) % [("%d" % int(kg)) if kg == floorf(kg) else ("%.1f" % kg).replace(".", ","), cfg["metals"][id]])
	return String(cfg["texts"]["missing"]) % ", ".join(parts)

# From a shed's own frame to the site's.
static func place(shed: Dictionary) -> Transform3D:
	return Transform3D(Basis(Vector3.UP, deg_to_rad(float(shed["ry"]))), Vector3(shed["at"][0], 0, shed["at"][1]))

# ---- what stands

func _ready() -> void:
	_noise.seed = 834
	_noise.frequency = 1.0
	_hud = WorkHud.new()
	add_child(_hud)
	for shed: Dictionary in _cfg["sheds"]:
		_put(shed, _saved(shed), false)

func _saved(shed: Dictionary) -> bool:
	var gs := get_node_or_null("/root/GameState")
	return gs != null and is_built(gs, shed["id"])

func _put(shed: Dictionary, stands: bool, grow: bool) -> void:
	var id := String(shed["id"])
	var old := get_node_or_null(id.capitalize())
	if old != null:
		# Out of sight and out of the way at once, freed a moment later: the player still points at its board, and the
		# crosshair lets go only of a thing that exists.
		old.name = "Gone"
		old.visible = false
		for shape: CollisionShape3D in old.find_children("*", "CollisionShape3D", true, false):
			shape.set_deferred("disabled", true)
		get_tree().create_timer(0.5).timeout.connect(old.queue_free)
	_lamps.erase(id)
	_shown[id] = stands
	var top := Node3D.new()
	top.name = id.capitalize()
	top.transform = place(shed)
	add_child(top)
	var part := "shed" if stands else "ruin"
	var look := (load("res://places/plots/build_%s_%s_look.scn" % [id, part]) as PackedScene).instantiate() as Node3D
	top.add_child(look)
	var bodies: Array = []
	for b: Dictionary in (shed["bodies"] if stands else shed["ruin"]["bodies"]):
		bodies.append(_body(top, b))
	if not stands:
		_board(top, shed)
		return
	for g: GeometryInstance3D in look.find_children("*", "GeometryInstance3D", true, false):
		g.layers |= SHADOWS
	_lamp(top, shed)
	if not grow:
		_station(top, shed["bench"])
	else:
		_lamps[id]["wired"] = false
		_light(id)
		var g: Node = Growth.new()
		g.name = "Growth"
		top.add_child(g)
		g.landed.connect(_wired.bind(id, top, shed["bench"]))
		g.begin(top, look.get_children(), bodies, _cfg["grow"])

func _body(top: Node3D, b: Dictionary) -> StaticBody3D:
	var box := BoxShape3D.new()
	box.size = _v(b["box"])
	var shape := CollisionShape3D.new()
	shape.shape = box
	var body := StaticBody3D.new()
	body.name = String(b["name"])
	body.position = _v(b["at"])
	body.rotation_degrees.y = float(b.get("ry", 0.0))
	body.add_child(shape)
	top.add_child(body)
	return body

func _board(top: Node3D, shed: Dictionary) -> void:
	var c: Dictionary = shed["ruin"]["look"]
	var it := Interact.new()
	it.name = "Offer"
	it.prompt_text = String(_cfg["texts"]["prompt"])
	it.max_distance = float(c["reach"])
	it.position = _v(c["at"])
	it.rotation_degrees.y = float(shed["ruin"]["board"]["ry"])
	it.add_box(_v(c["box"]))
	top.add_child(it)
	it.used.connect(_on_used.bind(shed))

func _on_used(shed: Dictionary) -> void:
	var gs := get_node("/root/GameState")
	if pay(gs, shed):
		_put(shed, true, true)
		_hud.message(String(_cfg["texts"]["built"]))
	elif not is_built(gs, shed["id"]):
		_hud.message(missing_text(_cfg, missing(gs, shed)))

# The station at its table, only once the shed stands. Its level is in the save, so it is the cellar's bench in every way.
func _station(top: Node3D, c: Dictionary) -> void:
	var spot := Marker3D.new()
	spot.name = "BenchPlace"
	spot.position = Vector3(c["at"][0], 0, c["at"][1])
	spot.rotation_degrees.y = float(c["ry"])
	top.add_child(spot)
	var kind: Array = STATIONS[c["station"]]
	var station: Node3D = kind[1].new()
	station.name = kind[0]
	spot.add_child(station)

func _lamp(top: Node3D, shed: Dictionary) -> void:
	var c: Dictionary = shed["lamp"]
	var light := OmniLight3D.new()
	light.name = "Lamp"
	light.position = _v(c["at"])
	light.light_color = (Pal as GDScript).get_script_constant_map()[c["color"]]
	light.light_energy = float(c["light"]["energy"])
	light.omni_range = float(c["light"]["range"])
	light.omni_attenuation = float(c["light"]["attenuation"])
	light.light_specular = 0.0
	light.shadow_enabled = true  # the walls keep it in: outside only the windows and the door show it
	light.shadow_caster_mask = SHADOWS
	top.add_child(light)
	var glass := top.get_node("Look/LampGlass") as MeshInstance3D
	glass.visibility_range_end = float(_cfg["small_things_m"])
	var mat := (glass.material_override as StandardMaterial3D).duplicate() as StandardMaterial3D
	glass.material_override = mat
	_lamps[shed["id"]] = {"light": light, "glass": mat, "clear": mat.albedo_color, "cfg": c, "wired": true}  # wired: not while it is going up
	_light(shed["id"])

func _wired(id: String, top: Node3D, bench: Dictionary) -> void:
	if not _lamps.has(id):  # gone again meanwhile
		return
	_lamps[id]["wired"] = true
	_station(top, bench)
	_light(id)

func _light(id: String) -> void:
	if not _lamps.has(id):
		return
	var l: Dictionary = _lamps[id]
	var on: bool = lit and l["wired"]
	(l["light"] as Light3D).visible = on
	(l["glass"] as StandardMaterial3D).emission_energy_multiplier = 1.0 if on else 0.0
	(l["glass"] as StandardMaterial3D).albedo_color = l["clear"] if on else Pal.CAB_GLASS

static func _v(a: Array) -> Vector3:
	return Vector3(a[0], a[1], a[2])

func _process(delta: float) -> void:
	_t += delta
	var cam := get_viewport().get_camera_3d()
	for shed: Dictionary in _cfg["sheds"]:
		var id := String(shed["id"])
		var stands := _saved(shed)
		if stands != _shown[id]:  # a friend paid for it, or another game was loaded
			_put(shed, stands, stands)
		var top := get_node(id.capitalize()) as Node3D
		var far := cam.global_position.distance_to(top.global_position) if cam != null else 0.0
		# From across the garden nobody can tell its shadow in the grass, and that costs draw calls.
		var cast := GeometryInstance3D.SHADOW_CASTING_SETTING_ON if far < float(_cfg["moon_shadow_m"]) else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		for mi: GeometryInstance3D in top.get_node("Look").get_children():
			if mi.name != &"LampGlass":
				mi.cast_shadow = cast
		if _lamps.has(id):
			var c: Dictionary = _lamps[id]["cfg"]
			var k := 1.0 - float(c["dip"]) * smoothstep(0.30, 0.55, _noise.get_noise_1d(_t * float(c["dips"]) * 4.0))
			(_lamps[id]["light"] as Light3D).light_energy = float(c["light"]["energy"]) * k
			(_lamps[id]["light"] as Light3D).shadow_enabled = far < float(_cfg["near_m"])
			if lit and _lamps[id]["wired"]:
				(_lamps[id]["glass"] as StandardMaterial3D).emission_energy_multiplier = k
