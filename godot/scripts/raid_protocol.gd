# The search protocol a militiaman throws on the floor on his way out (#683): what they took, written on an invented form from the
# raid's real result. Your view leaves your head and bends down to it, the torch in hand; E turns to the next sheet or puts it
# down, Esc always puts it down. It stays on the floor (E reads it again) until you sleep. Used by police_raid.gd.
# Numbers: data/heat_signs.json "RAID_PROTOCOL". Pictures: raid_protocol_art.gd.
extends Node3D

signal put_down   # you stand on your own feet again

const GameData := preload("res://scripts/game_data.gd")
const Art := preload("res://scripts/raid_protocol_art.gd")
const Clock := preload("res://scripts/world_clock.gd")
const Caption := preload("res://scripts/world_caption.gd")
const InteractableScript := preload("res://scripts/interactable.gd")
const BEAM := preload("res://materials/title/beam_spot.png")

var report: Dictionary = {}
var page := 0
var reading := false
var caption: Caption
var _hide_arms := false              # place_over(): also the layer the hands are drawn on
var again: InteractableScript    # "[E] Przeczytaj protokół" while it lies there

var _cfg: Dictionary
var _paper: MeshInstance3D
var _mat: StandardMaterial3D
var _date := ""
var _rest := Transform3D.IDENTITY    # where it lies
var _from := Vector3.ZERO
var _fall := 1.0
var _camera: Camera3D
var _torch: SpotLight3D
var _eyes: Camera3D
var _player: Node3D
var _was_lit := false
var _hidden: Array[CanvasLayer] = []
var _k := 0.0                         # 0 = in your head, 1 = over the paper
var _to := 0.0
var _t := 0.0

func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF  # paper and camera are moved per drawn frame (#701)
	_cfg = GameData.load_data("heat_signs")["RAID_PROTOCOL"]
	_paper = MeshInstance3D.new()
	_paper.mesh = _sheet_mesh()
	_mat = StandardMaterial3D.new()
	_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST_WITH_MIPMAPS
	_mat.roughness = 0.9
	_mat.metallic_specular = 0.1
	_mat.cull_mode = BaseMaterial3D.CULL_DISABLED
	_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	_paper.material_override = _mat
	add_child(_paper)
	again = InteractableScript.new()
	again.prompt_text = "Przeczytaj protokół"
	again.enabled = false
	again.add_box(Vector3(float(_cfg["size"][0]) + 0.06, 0.08, float(_cfg["size"][1]) + 0.06))
	add_child(again)
	_camera = Camera3D.new()
	_camera.near = 0.03
	add_child(_camera)
	var t: Dictionary = _cfg["torch"]
	_torch = SpotLight3D.new()
	_torch.light_color = Palette.TORCH_BULB
	_torch.light_projector = BEAM
	_torch.spot_angle = float(t["angle"])
	_torch.spot_range = float(t["range"])
	_torch.spot_attenuation = float(t["attenuation"])
	_torch.light_specular = 0.0
	_torch.shadow_enabled = true   # without a shadow Godot draws no projector picture, and no light at all here
	_torch.shadow_bias = 0.01
	_torch.shadow_blur = 0.3
	_torch.visible = false
	add_child(_torch)

# Left somewhere else than inside the cellar's den door (#835): the spot, the turn, and from how far it is drawn.
func place_over(over: Dictionary) -> void:
	_cfg = _cfg.merged({"spot": [0.0, 0.0], "yaw": float(over["yaw"])}, true)  # a copy: the data stays the cellar's
	_hide_arms = true  # the allotments' hut shares the hands' render layer: their picture would paint its walls over the paper
	top_level = true  # site axes, however the raid is turned
	transform = Transform3D.IDENTITY  # top_level keeps where it stood; start from the site's origin
	_paper.visibility_range_end = float(over["seen_m"])

# ---- what stands on it (pure) ----

# One written line per thing taken: "2 SZT. PRZEDŁUŻACZ", "0.6 KG MIEDŹ OPALONA".
static func entries(r: Dictionary) -> Array:
	var out: Array = []
	for i in r["items"]:
		out.append("%d SZT. %s" % [int(i["count"]), String(i["name"]).to_upper()])
	for m in r["metals"]:
		out.append("%s KG %s" % [str(snappedf(float(m["kg"]), 0.1)), String(m["name"]).to_upper()])
	return out

# The sheets of the form: {"date", "rows", "fine", "remark", "page"} each. The militia takes things, never money: no fine.
static func sheets(r: Dictionary, date: String, per_sheet: int) -> Array:
	var all := entries(r)
	var count := maxi(1, ceili(float(all.size()) / per_sheet))
	var out: Array = []
	for i in count:
		out.append({"date": date, "rows": all.slice(i * per_sheet, (i + 1) * per_sheet) if not all.is_empty() else ["NIC NIE ZNALEZIONO"],
			"fine": "BRAK", "remark": "SZAFKA ZAMKNIĘTA, BRAK KLUCZA" if bool(r.get("safeMetals", false)) else "POUCZONO", "page": "%d/%d" % [i + 1, count] if count > 1 else ""})
	return out

func sheet_count() -> int:
	return sheets(report, _date, int(_cfg["rowsPerSheet"])).size()

# ---- on the floor ----

# Puts the form where it belongs near the door and writes it. `thrown`: it flies there first.
func lay(r: Dictionary, day: int, door: Vector3, thrown: bool) -> void:
	report = r
	_date = Clock.date_text(day).to_upper()
	page = 0
	_write()
	var spot := door + Vector3(float(_cfg["spot"][0]), 0.0, float(_cfg["spot"][1]))
	var y := 0.0
	if is_inside_tree():  # on whatever is there: the floor, a mat, a crate put there later
		var ray := PhysicsRayQueryParameters3D.create(to_global(spot + Vector3(0, 1.0, 0)), to_global(spot - Vector3(0, 0.5, 0)), 1)
		var player := get_tree().get_first_node_in_group("player") as CollisionObject3D
		if player != null:
			ray.exclude = [player.get_rid()]
		var hit := get_world_3d().direct_space_state.intersect_ray(ray)
		if not hit.is_empty():
			y = to_local(hit["position"]).y
	_rest = Transform3D(Basis(Vector3.UP, deg_to_rad(float(_cfg["yaw"]))), Vector3(spot.x, y + 0.008, spot.z))
	again.transform = _rest
	_from = door + Vector3(_cfg["throw"]["from"][0], _cfg["throw"]["from"][1], _cfg["throw"]["from"][2])
	_fall = 0.0 if thrown else 1.0
	_place_paper()

func _write() -> void:
	var all := sheets(report, _date, int(_cfg["rowsPerSheet"]))
	var img := Art.sheet((load(Art.DIR + "form.png") as Texture2D).get_image(), (load(Art.DIR + "bootprint.png") as Texture2D).get_image(), all[page], 683 + page)
	_mat.albedo_texture = ImageTexture.create_from_image(img)

func _place_paper() -> void:
	var th: Dictionary = _cfg["throw"]
	var u := 1.0 - (1.0 - _fall) * (1.0 - _fall)
	var p := _from.lerp(_rest.origin, u) + Vector3(0, sin(_fall * PI) * float(th["arc"]), 0)
	var turn := Basis(Vector3.UP, deg_to_rad(float(th["spin"])) * (1.0 - u)) * Basis(Vector3.RIGHT, sin(_fall * PI * 3.0) * 0.5 * (1.0 - _fall))
	_paper.transform = Transform3D(_rest.basis * turn, p)

# A sheet that was folded and stepped on: a few centimetres of grid with the corners standing off the floor.
func _sheet_mesh() -> ArrayMesh:
	var size := Vector2(_cfg["size"][0], _cfg["size"][1])
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var nx := 8
	var nz := 6
	var rng := RandomNumberGenerator.new()
	rng.seed = 683
	for j in nz + 1:
		for i in nx + 1:
			var uv := Vector2(float(i) / nx, float(j) / nz)
			var corner := maxf(0.0, Vector2(absf(uv.x - 0.5), absf(uv.y - 0.5)).length() - 0.5)
			st.set_uv(uv)
			st.add_vertex(Vector3((uv.x - 0.5) * size.x, corner * 0.075 * (1.0 if uv.x > 0.5 else 0.6) + rng.randf() * 0.0015 + absf(uv.x - 0.5) * 0.004, (uv.y - 0.5) * size.y))
	for j in nz:
		for i in nx:
			var a := j * (nx + 1) + i
			for v: int in [a, a + 1, a + nx + 1, a + 1, a + nx + 2, a + nx + 1]:
				st.add_index(v)
	st.generate_normals()
	return st.commit()

# ---- reading it ----

func read(player: Node3D, instant := false) -> void:
	if reading:
		return
	reading = true
	again.enabled = false
	_fall = 1.0
	_place_paper()
	_player = player
	_eyes = get_viewport().get_camera_3d()
	if _eyes != null:
		_camera.cull_mask = _eyes.cull_mask
		_camera.far = _eyes.far
	_leave_body()
	caption = Caption.new()
	add_child(caption)
	caption.setup(_cfg["caption"])
	caption.visible = false
	_say()
	_k = 1.0 if instant else 0.0
	_to = 1.0
	_place_camera()
	_camera.make_current()

# E / Enter / Space: the next sheet, after the last one you put it down.
func turn_page() -> void:
	if page + 1 < sheet_count():
		page += 1
		_write()
		_say()
	else:
		leave()

func leave(instant := false) -> void:
	if not reading:
		return
	_to = 0.0
	caption.visible = false
	if instant:
		_stand_up()

func _say() -> void:
	var more := page + 1 < sheet_count()
	var body := "Sąsiedzi się uspokoili. Następnym razem palcie mniej."
	if entries(report).is_empty():
		body = "Nic nie znaleźli i poszli. Tym razem się udało."
	elif bool(report.get("safeMetals", false)):
		body = "Metale szlachetne w zamkniętych szafkach przetrwały."
	caption.write("", body, "[E] Następna kartka   [Esc] Odłóż" if more else "[E] / [Esc] Odłóż")

func _process(delta: float) -> void:
	if _fall < 1.0:
		_fall = minf(1.0, _fall + delta / float(_cfg["throw"]["seconds"]))
		_place_paper()
	if not reading:
		return
	_t += delta
	_k = move_toward(_k, _to, delta / float(_cfg["walk"]))
	if _k <= 0.0 and _to <= 0.0:
		_stand_up()
		return
	if _k >= 1.0:
		caption.visible = true
	_place_camera()

func _place_camera() -> void:
	var p: Dictionary = _cfg["pose"]
	# Bent over it: the head a little towards the reader's side, the top of the form away from you
	var eye := _rest * Vector3(0.0, float(p["above"]), float(p["back"]))
	var there := Transform3D(Basis.IDENTITY, eye).looking_at(_rest * Vector3(0.0, 0.0, float(p["low"])), _rest.basis * Vector3(0, 0, -1).rotated(Vector3.UP, deg_to_rad(float(p["roll"]))))
	var home := global_transform.affine_inverse() * _eyes.global_transform.orthonormalized() if is_instance_valid(_eyes) else there
	var u := smoothstep(0.0, 1.0, _k)
	_camera.transform = Transform3D(Basis(home.basis.get_rotation_quaternion().slerp(there.basis.get_rotation_quaternion(), u)), home.origin.lerp(there.origin, u))
	_camera.fov = lerpf(_eyes.fov if is_instance_valid(_eyes) else float(p["fov"]), float(p["fov"]), u)
	var t: Dictionary = _cfg["torch"]
	var off: Array = t["offset"]
	_torch.transform = Transform3D(Basis.IDENTITY, _camera.transform * Vector3(off[0], off[1], off[2]))
	var shake := Vector3(sin(_t * 1.3) + sin(_t * 3.1) * 0.4, 0.0, sin(_t * 1.7 + 1.0)) * float(t["sway"])
	_torch.transform = _torch.transform.looking_at(_rest.origin + shake, Vector3(0.3, 0.1, 1.0))
	_torch.light_energy = float(t["energy"]) * u

# The hands and the torch in them stay behind, and so do the bars and tapes of the HUD.
func _leave_body() -> void:
	for l: CanvasLayer in get_tree().root.find_children("*", "CanvasLayer", true, false):
		if l.visible and (l.layer >= 2 and l.layer <= 4 or _hide_arms and l.layer == 0) and not is_ancestor_of(l):
			l.visible = false
			_hidden.append(l)
	_torch.visible = true
	if _player == null:
		return
	if _player.has_method("show_arms"):
		_player.call("show_arms", false)
	var lamp := _player.get_node_or_null("Head/Camera3D/Flashlight") as Node3D
	_was_lit = lamp != null and lamp.visible
	if lamp != null:
		lamp.visible = false

func _stand_up() -> void:
	reading = false
	_k = 0.0
	page = 0
	_write()
	for l in _hidden:
		if is_instance_valid(l):
			l.visible = true
	_hidden.clear()
	_torch.visible = false
	if is_instance_valid(_eyes) and _eyes.is_inside_tree():
		_eyes.make_current()
	if is_instance_valid(_player):
		if _player.has_method("show_arms"):
			_player.call("show_arms", true)
		var lamp := _player.get_node_or_null("Head/Camera3D/Flashlight") as Node3D
		if lamp != null:
			lamp.visible = _was_lit
	caption.queue_free()
	caption = null
	again.enabled = true
	put_down.emit()
