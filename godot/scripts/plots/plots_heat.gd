# Heat felt under the open sky (#835): the allotments' variant of heat_signs.gd and of the militia raid. Same Heat levels
# (heat_logic.gd mood()), nothing new to balance. Everybody stands beyond the fence and only looks: no AI, nothing here
# can catch you, and the one solid thing is the car (the gate stands open, you can walk up to it, #1189). 1: a torch walks behind the wire at night (by day a still figure far off), a dog far away;
# 2: a note on the gate, figures closer; 3: more of them, and two lamps of a car by the road.
# After the launch (#868), whatever the Heat: the board's second note for some days, and on the first morning some of them look.
# The raid is police_raid.gd itself, turned to the gate. Numbers: data/heat_signs.json "PLOTS". Called by plots_site.gd.
extends Node3D

const GameData := preload("res://scripts/game_data.gd")
const Pal := preload("res://scripts/palette.gd")
const HeatLogic := preload("res://scripts/heat_logic.gd")
const Raid := preload("res://scripts/police_raid.gd")
const InteractableScript := preload("res://scripts/interactable.gd")
const Caption := preload("res://scripts/world_caption.gd")
const DogSound := preload("res://scripts/npc/dog_sound.gd")
const Sfx := preload("res://scripts/sfx.gd")
const NoteArt := preload("res://scripts/plots/plots_note_art.gd")
const Aftermath := preload("res://scripts/elevator_aftermath.gd")
const MAN := Vector2(0.8, 1.8)  # the card a figure is painted on, metres

var level := -1
var torches: Array[Node3D] = []   # each: a figure with "Beam" (the light) and "Lens"
var figures: Array[Node3D] = []   # the standing ones of the worst level; a level shows its own places
var far: Node3D                   # the daytime figure
var car: Node3D
var note: Node3D
var note_after: Node3D             # #868
var watchers: Array[Node3D] = []   # #868: on the first morning after the launch
var caption: Caption
var barks := 0

var _cfg: Dictionary
var _gs: Node
var _t := 0.0
var _held := false
var _said_for := 0.0
var _bark_in := 0.0
var _rng := RandomNumberGenerator.new()

static func build(site: Node3D) -> void:
	var s: Node3D = new()
	s.name = "HeatSigns"
	site.add_child(s)
	var c: Dictionary = s._cfg["raid"]
	var raid: Node3D = Raid.new()
	raid.name = "PoliceRaid"
	raid.place_id = "plots"
	raid.signs = s
	raid.door_pos = Vector3.ZERO
	raid.position = Vector3(c["gate"][0], 0, c["gate"][1])
	raid.rotation_degrees.y = float(c["yaw"])
	raid.watch_spot = Vector3(c["watch"][0], c["watch"][1], c["watch"][2])
	raid.watch_radius = 1.0
	raid.face = deg_to_rad(float(c["face"]))
	raid.start_in = float(c["start_in"])
	raid.out_to = float(c["out_to"])
	raid.splinters = false
	raid.sound_as = c["sounds"]
	raid.protocol_at = c["protocol"]
	raid.left_say = String(c["say"])
	raid._stops.assign((c["stops"] as Array).map(func(a: Array) -> Vector2: return Vector2(a[0], a[1])))
	site.add_child(raid)

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF  # moved per drawn frame (#701)
	_gs = get_node("/root/GameState")
	_cfg = GameData.load_data("heat_signs")["PLOTS"]
	_rng.seed = 835
	_bark_in = float(_cfg["dog"]["first"])
	# at night the moon has him in dull cloth colours, or he is lost against the black wood; by day he is only a dark shape
	var cloth := [Pal.GUARD_COAT_DARK.lerp(Pal.GUARD_GREEN, 0.5), Pal.GUARD_COAT_DARK, Pal.NEAR_BLACK, Pal.CONCRETE_DARK, Pal.CONCRETE_DARK]
	var still := _picture(_man(false, 8351, cloth))
	var holding := _picture(_man(true, 8352, cloth))
	for c: Dictionary in _cfg["torches"]:
		torches.append(_torch(holding))
	for i in (_cfg["levels"][3]["figures"] as Array).size():
		figures.append(_card(still))
	var shade := _picture(_man(false, 8354, [Pal.NEAR_BLACK, Pal.NEAR_BLACK, Pal.NEAR_BLACK, Pal.COAL, Pal.COAL]))
	shade.disable_fog = true  # far off the haze would take him; he has to stand darker than the trunks behind him
	far = _card(shade)
	for at: Array in GameData.load_data("ending")["aftermath"]["figures"]:
		var one := _card(shade)
		one.position = Vector3(at[0], 0.0, at[1])
		watchers.append(one)
	_build_car()
	note = _build_note("GateNote", NoteArt.config(), _cfg["note"]["at"], NoteArt.FILE, String(_cfg["note"]["say"]))
	var after := NoteArt.config_after()
	note_after = _build_note("GateNoteAfter", after, after["at"], NoteArt.FILE_AFTER, String(after["say"]))
	refresh(false)

# ---- the level ----

# Night as the lamps of the garden have it (plots_daylight.gd).
func night() -> bool:
	var d := get_parent().get_node_or_null("Daylight")
	return d == null or bool(d.get("lamps_lit"))

func refresh(aloud := true) -> void:
	var now := int(HeatLogic.mood(roundf(HeatLogic.heat_of(_gs)))["tier"])
	if now != level:
		var was := level
		level = now
		_t = 0.0
		if aloud and (now > was or now == 0):
			say(String(_cfg["say"][level]) if now > 0 else String(_cfg["sayCalm"]))
	_show()

func say(text: String) -> void:
	if caption == null:
		caption = Caption.new()
		add_child(caption)
		caption.setup(GameData.load_data("heat_signs")["HEAT_SIGNS"]["caption"])
	caption.write("", "", text)
	caption.visible = true
	_said_for = float(GameData.load_data("heat_signs")["HEAT_SIGNS"]["saySeconds"])

# tools/shot.gd and the test: stop at this second of the level.
func hold(t: float) -> void:
	_held = true
	refresh(false)
	_t = t
	_show()

func _process(delta: float) -> void:
	refresh()
	if _said_for > 0.0:
		_said_for -= delta
		if _said_for <= 0.0:
			caption.visible = false
	if _held:
		return
	_t += delta
	var d: Dictionary = _cfg["dog"]
	if bool(_cfg["levels"][level]["dog"]):
		_bark_in -= delta
		if _bark_in <= 0.0:
			_bark_in = _rng.randf_range(d["every"][0], d["every"][1])
			_bark()

# A dog somewhere out past the wood; through the world bus, so it rings like everything outside.
func _bark() -> void:
	barks += 1
	if not Sfx.available():
		return
	var d: Dictionary = _cfg["dog"]
	var from: Array = (d["from"] as Array)[_rng.randi() % (d["from"] as Array).size()]
	var spot := Node3D.new()
	spot.position = Vector3(from[0], 0.5, from[1])
	add_child(spot)
	var p := DogSound.play_on(spot, "bark", float(d["volume"]), float(d["unit"]))
	if p == null:
		spot.queue_free()
	else:
		p.tree_exited.connect(spot.queue_free)

func _eye() -> Vector3:
	var cam := get_viewport().get_camera_3d()
	return cam.global_position if cam != null else Vector3.ZERO

static func _flat_dist(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x - b.x, a.z - b.z).length()

func _show() -> void:
	var l: Dictionary = _cfg["levels"][level]
	var dark := night()
	var eye := _eye()
	var near := float(_cfg["near_m"])
	var b: Dictionary = _cfg["beam"]
	for i in torches.size():
		var c: Dictionary = _cfg["torches"][i]
		var one := torches[i]
		var u := 0.5 - 0.5 * cos(_t * PI / float(c["walk"]) + i * 2.1)
		var swing := sin(_t * TAU / float(b["seconds"]) + i * 1.7)
		one.position = Vector3(lerpf(c["a"][0], c["b"][0], u), 0.0, lerpf(c["a"][1], c["b"][1], u))
		(one.get_node("Beam") as Node3D).rotation_degrees = Vector3(float(b["tilt"]), float(c["look"]) + swing * float(b["sweep"]), 0.0)
		(one.get_node("Lens") as Node3D).scale = Vector3.ONE * (1.0 - 0.55 * absf(swing))
		one.visible = dark and i < int(l["torches"]) and _flat_dist(eye, one.position) > near
	var places: Array = l["figures"]
	for i in figures.size():
		var there := i < places.size()
		if there:
			figures[i].position = Vector3(places[i][0], 0.0, places[i][1])
		figures[i].visible = dark and there and _flat_dist(eye, figures[i].position) > near
	var d: Dictionary = _cfg["day"]
	var period := float(d["stay"]) + float(d["away"])
	var spot: Array = (d["spots"] as Array)[int(_t / period) % (d["spots"] as Array).size()]
	far.position = Vector3(spot[0], 0.0, spot[1])
	far.visible = bool(l["day"]) and not dark and fposmod(_t, period) < float(d["stay"]) and _flat_dist(eye, far.position) > float(d["far_m"])
	car.visible = dark and bool(l["car"])
	# never made solid round somebody who stands on that very spot when night falls
	var solid := car.get_node("Solid/Shape") as CollisionShape3D
	solid.disabled = not (car.visible and (not solid.disabled or _flat_dist(eye, car.position) > 2.6))
	note.visible = bool(l["note"])
	(note.get_node("Read") as InteractableScript).enabled = note.visible
	_after_the_launch(eye, near)

func _after_the_launch(eye: Vector3, near: float) -> void:
	note_after.visible = Aftermath.note_up(_gs)
	(note_after.get_node("Read") as InteractableScript).enabled = note_after.visible
	var here := Aftermath.watchers(_gs)
	for one in watchers:
		one.visible = here and _flat_dist(eye, one.position) > near

# ---- building ----

static func _picture(img: Image) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	m.billboard_keep_scale = true
	return m

# A man seen against nothing: flat cap, big collar, long coat, legs in boots. Tones: coat, legs, cap, the edge the sky lights
# (so that he does not read as a plank), the pale of a face. holding = one forearm forward with the torch.
static func _man(holding: bool, own: int, tones: Array) -> Image:
	var coat: Color = tones[0]
	var legs: Color = tones[1]
	var dark: Color = tones[2]
	var px := 40.0  # per metre
	var w := int(MAN.x * px)
	var h := int(MAN.y * px)
	var parts: Array = [  # [colour, polygon in metres: x from the middle, y from the ground]; gaps between arms, body and legs make the man
		[legs, [Vector2(-0.23, 0.0), Vector2(-0.07, 0.0), Vector2(-0.02, 0.78), Vector2(-0.18, 0.78)]],
		[legs, [Vector2(0.09, 0.0), Vector2(0.25, 0.0), Vector2(0.18, 0.78), Vector2(0.02, 0.78)]],
		[coat, [Vector2(-0.22, 0.62), Vector2(0.22, 0.62), Vector2(0.15, 1.03), Vector2(0.23, 1.4), Vector2(0.11, 1.5), Vector2(-0.11, 1.5), Vector2(-0.23, 1.4), Vector2(-0.15, 1.03)]],
		[coat, [Vector2(-0.19, 1.46), Vector2(-0.33, 1.36), Vector2(-0.39, 0.76), Vector2(-0.28, 0.74), Vector2(-0.23, 1.25)]],
		[coat, [Vector2(0.19, 1.46), Vector2(0.34, 1.34), Vector2(0.39, 1.0), Vector2(0.2, 0.94), Vector2(0.21, 1.06), Vector2(0.28, 1.09), Vector2(0.23, 1.25)] if holding else
			[Vector2(0.19, 1.46), Vector2(0.33, 1.36), Vector2(0.39, 0.76), Vector2(0.28, 0.74), Vector2(0.23, 1.25)]],
		[dark, [Vector2(-0.07, 1.45), Vector2(0.07, 1.45), Vector2(0.07, 1.56), Vector2(-0.07, 1.56)]],
		[tones[4], [Vector2(-0.09, 1.52), Vector2(0.09, 1.52), Vector2(0.12, 1.6), Vector2(0.12, 1.69), Vector2(-0.12, 1.69), Vector2(-0.12, 1.6)]],
		[dark, [Vector2(-0.14, 1.66), Vector2(0.17, 1.66), Vector2(0.12, 1.75), Vector2(0.04, 1.79), Vector2(-0.09, 1.78), Vector2(-0.13, 1.73)]],
	]
	var img := Image.create(w, h, false, Image.FORMAT_RGBA8)
	var rng := RandomNumberGenerator.new()
	rng.seed = own
	for y in h:
		for x in w:
			var q := Vector2((x + 0.5) / px - MAN.x * 0.5, (h - y - 0.5) / px)
			for p: Array in parts:
				if Geometry2D.is_point_in_polygon(q, PackedVector2Array(p[1])):
					var c: Color = p[0]
					img.set_pixel(x, y, c.lerp(dark, 0.5) if rng.randf() < 0.18 else c)
	for y in h:  # the edge the sky lights
		for x in w:
			if img.get_pixel(x, y).a > 0.5:
				if rng.randf() < 0.7:
					img.set_pixel(x, y, tones[3])
				break
	return img

func _quad(size: Vector2, at: Vector3, m: Material, parent: Node3D) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var q := QuadMesh.new()
	q.size = size
	mi.mesh = q
	mi.material_override = m
	mi.position = at
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	parent.add_child(mi)
	return mi

func _card(m: Material) -> Node3D:
	var n := Node3D.new()
	add_child(n)
	_quad(MAN, Vector3(0, MAN.y * 0.5, 0), m, n)
	return n

# Somebody with a torch: the figure, the bright glass of the torch and its beam over the mud and the wire (no shadows: cheap).
func _torch(m: Material) -> Node3D:
	var b: Dictionary = _cfg["beam"]
	var n := _card(m)
	var lamp := SpotLight3D.new()
	lamp.name = "Beam"
	lamp.position = Vector3(0, float(b["height"]), 0)
	lamp.light_color = Pal.FLASHLIGHT
	lamp.light_energy = float(b["energy"])
	lamp.spot_range = float(b["range"])
	lamp.spot_angle = float(b["angle"])
	lamp.spot_attenuation = float(b["attenuation"])
	lamp.light_specular = 0.0
	n.add_child(lamp)
	var glare := _picture(_glare())  # what you see first: the glass of the torch, wider when the beam swings your way
	glare.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glare.billboard_mode = BaseMaterial3D.BILLBOARD_ENABLED
	glare.disable_fog = true
	_quad(Vector2.ONE * float(b["glare"]), Vector3(0.22, float(b["height"]), 0.12), glare, n).name = "Lens"
	return n

# A small hard star of torchlight, its halo broken up in an ordered dither: no bloom.
static func _glare() -> Image:
	var bayer := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
	var img := Image.create(16, 16, false, Image.FORMAT_RGBA8)
	for y in 16:
		for x in 16:
			var q := Vector2(x - 7.5, y - 7.5) / 8.0
			var v := 1.25 - q.length() * 1.6 + (0.35 if absf(q.y) < 0.13 else 0.0)
			if v > (bayer[(y % 4) * 4 + x % 4] + 0.5) / 16.0:
				img.set_pixel(x, y, Pal.TORCH_BULB if q.length() < 0.3 else Pal.FLASHLIGHT)
	return img

# The militia's car by the road: a dark shape (one mesh), its two dim lamps (one mesh) and one box to walk into. No model
# yet: it was made to be seen from the garden, through the wire and the fog.
func _build_car() -> void:
	var c: Dictionary = _cfg["car"]
	car = Node3D.new()
	car.name = "Car"
	car.position = Vector3(c["at"][0], 0, c["at"][1])
	car.rotation_degrees.y = float(c["yaw"])
	add_child(car)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for p: Array in [[Vector3(1.6, 0.55, 3.6), Vector3(0, 0.62, 0), Pal.BIRCH_MARK], [Vector3(1.45, 0.5, 1.8), Vector3(0, 1.13, 0.35), Pal.COAL],
			[Vector3(1.66, 0.55, 0.55), Vector3(0, 0.28, -1.1), Pal.NEAR_BLACK], [Vector3(1.66, 0.55, 0.55), Vector3(0, 0.28, 1.15), Pal.NEAR_BLACK]]:
		var box := BoxMesh.new()
		box.size = p[0]
		var a := box.surface_get_arrays(0)
		for i: int in a[Mesh.ARRAY_INDEX]:
			var v: Vector3 = a[Mesh.ARRAY_VERTEX][i]
			st.set_color((p[2] as Color).lerp(Pal.NEAR_BLACK, 0.4 if v.y < 0.0 else 0.0))
			st.add_vertex(v + (p[1] as Vector3))
	var paint := StandardMaterial3D.new()
	paint.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	paint.vertex_color_use_as_albedo = true
	var body := MeshInstance3D.new()
	body.mesh = st.commit()
	body.material_override = paint
	body.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	car.add_child(body)
	st = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for x: float in [-0.55, 0.55]:  # the nose is at -z, towards the gate
		for v: Vector2 in [Vector2(-1, -1), Vector2(-1, 1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(1, -1)]:
			st.add_vertex(Vector3(x + v.x * 0.13, 0.72 + v.y * 0.09, -1.82))
	var glow := StandardMaterial3D.new()
	glow.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	glow.albedo_color = Pal.TORCH_BULB
	glow.disable_fog = true  # dim as they are, they must carry the 20 m to the gate
	glow.cull_mode = BaseMaterial3D.CULL_DISABLED
	var lamps := MeshInstance3D.new()
	lamps.name = "Lamps"
	lamps.mesh = st.commit()
	lamps.material_override = glow
	lamps.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	car.add_child(lamps)
	var hull := StaticBody3D.new()
	hull.name = "Solid"
	hull.set_meta("surface", "metal")
	hull.set_meta("no_climb", true)
	var shape := CollisionShape3D.new()
	shape.name = "Shape"
	var around := BoxShape3D.new()
	around.size = Vector3(c["box"][0], c["box"][1], c["box"][2])
	shape.shape = around
	shape.position.y = around.size.y * 0.5
	shape.disabled = true
	hull.add_child(shape)
	car.add_child(hull)

# The board's note, tied to the inside of the gate: a worn sheet with its own picture and bends (plots_note_art.gd, #1010).
func _build_note(title: String, look: Dictionary, at: Array, picture: String, text: String) -> Node3D:
	var size := Vector2(look["size"][0], look["size"][1])
	var sheet := Node3D.new()
	sheet.name = title
	sheet.position = Vector3(at[0], at[1], at[2])
	sheet.rotation_degrees = Vector3(0, float(look["ry"]), float(look["rz"]))  # it faces into the garden, a bit askew
	add_child(sheet)
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(picture) as Texture2D
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.roughness = 0.9
	m.metallic_specular = 0.1
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	var paper := MeshInstance3D.new()
	paper.name = "Paper"
	paper.mesh = NoteArt.mesh()
	paper.material_override = m
	paper.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	paper.visibility_range_end = 20.0
	sheet.add_child(paper)
	var it := InteractableScript.new()
	it.name = "Read"
	it.prompt_text = "Przeczytaj kartkę"
	# in front of the fence's solid body (its garden face is 0.2 m inside the wire), or E only ever hits that
	it.add_box(Vector3(size.x + 0.08, size.y + 0.08, 0.1), Vector3(0, 0, 0.16))
	it.used.connect(say.bind(text))
	sheet.add_child(it)
	return sheet
