# The plot once the capsule has left (#868): the tether above the mast is gone and its loose end swings from a horn, the empty
# cradle sits crooked on the mast's head, and the ground at the foot is burnt black. Made here, no new sheets; added and taken
# away by plots_elevator.gd, in the elevator's own frame.
extends Node3D

const GameData := preload("res://scripts/game_data.gd")
const Pal := preload("res://scripts/palette.gd")
const Lever := preload("res://scripts/elevator_lever.gd")  # its mottled iron boxes

const PIECES := 8          # lengths of the loose end
const LENGTH := 9.0
const R := 0.075           # thicker than the taut one, or it is lost under one pixel

var rope: MeshInstance3D
var scorch: MeshInstance3D
var cradle: Node3D

var _from: Vector3         # the horn it hangs from
var _t := 0.0
var _tether: MeshInstance3D
var _whole: Mesh

func setup(tether: MeshInstance3D) -> void:
	name = "Flown"
	var high := float(GameData.load_data("plots/elevator")["mast"]["high"])
	_tether = tether
	_whole = tether.mesh
	tether.mesh = _cut(_whole, high)
	_from = Vector3(-1.34, high + 2.0, 0.1)
	_build_cradle(high)
	rope = MeshInstance3D.new()
	rope.name = "LooseEnd"
	rope.mesh = ImmediateMesh.new()
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.vertex_color_is_srgb = true
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	rope.material_override = m
	rope.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(rope)
	_build_scorch()
	_swing()

func undo() -> void:
	_tether.mesh = _whole

# The baked tether without what stood above the mast: the triangles on the axis up there, nothing else (horns are wide of it).
static func _cut(mesh: Mesh, high: float) -> ArrayMesh:
	var out := ArrayMesh.new()
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		var v: PackedVector3Array = a[Mesh.ARRAY_VERTEX]
		var index: PackedInt32Array = a[Mesh.ARRAY_INDEX] if a[Mesh.ARRAY_INDEX] != null else PackedInt32Array(range(v.size()))
		var kept := PackedInt32Array()
		for i in range(0, index.size(), 3):
			var above := true
			for k in 3:
				var p := v[index[i + k]]
				above = above and p.y > high and Vector2(p.x, p.z).length() < 0.2
			if not above:
				kept.append_array(index.slice(i, i + 3))
		if kept.is_empty():
			continue
		a[Mesh.ARRAY_INDEX] = kept
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, a)
		out.surface_set_material(out.get_surface_count() - 1, mesh.surface_get_material(s))
	return out

# What the cistern sat in: two sleepers, one end dropped, the straps hanging open.
func _build_cradle(high: float) -> void:
	cradle = Node3D.new()
	cradle.name = "Cradle"
	cradle.position = Vector3(0.1, high + 0.3, 0.0)
	cradle.rotation_degrees = Vector3(7.0, 0.0, -27.0)
	add_child(cradle)
	var iron: Node3D = Lever.new()
	iron._rng.seed = 868
	for z: float in [-0.42, 0.42]:
		iron._box(cradle, Vector3(0, 0, z), Vector3(2.3, 0.14, 0.18), Pal.WOOD_DARK, Pal.SOOT)
		for x: float in [-1.0, 1.0]:
			iron._box(cradle, Vector3(x, 0.42, z), Vector3(0.11, 0.72, 0.11), Pal.RUST, Pal.STEEL_DARK)
	iron._box(cradle, Vector3(1.22, -0.55, 0.44), Vector3(0.07, 1.1, 0.05), Pal.STEEL_DARK, Pal.RUST)
	iron._box(cradle, Vector3(-1.18, -0.3, -0.44), Vector3(0.07, 0.6, 0.05), Pal.STEEL_DARK, Pal.RUST)
	iron._finish()
	iron.free()

# Soot where the winch and the lift-off cooked the ground: rays out of the middle, broken up by an ordered dither.
func _build_scorch() -> void:
	var bayer := [0, 8, 2, 10, 12, 4, 14, 6, 3, 11, 1, 9, 15, 7, 13, 5]
	var rng := RandomNumberGenerator.new()
	rng.seed = 868
	var rays := PackedFloat32Array()
	for i in 23:
		rays.append(rng.randf_range(0.45, 1.0))
	var img := Image.create(64, 64, false, Image.FORMAT_RGBA8)
	for y in 64:
		for x in 64:
			var q := Vector2(x - 31.5, y - 31.5) / 32.0
			var at := fposmod(q.angle(), TAU) / TAU * rays.size()
			var reach := lerpf(rays[int(at) % rays.size()], rays[(int(at) + 1) % rays.size()], fposmod(at, 1.0))
			var dense := (1.0 - q.length() / reach) * 2.2 + rng.randf_range(-0.2, 0.2)
			if dense > (bayer[(y % 4) * 4 + x % 4] + 0.5) / 16.0:
				var v := rng.randf()
				img.set_pixel(x, y, Pal.NEAR_BLACK if q.length() < 0.45 and v < 0.6 else (Pal.COAL if v < 0.8 else Pal.SOOT))
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var slab: Dictionary = GameData.load_data("plots/elevator")["slab"]
	# the ground round the foot, and the same burn over the top of the slab (the middle of the picture)
	for q: Array in [[4.2, 0.035], [float(slab["w"]) * 0.5, float(slab["h"]) + 0.015]]:
		var h := float(q[0])
		var uv := h / 4.2 * 0.5
		for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			st.set_uv(Vector2(0.5, 0.5) + c * uv)
			st.set_normal(Vector3.UP)
			st.add_vertex(Vector3(c.x * h, float(q[1]), c.y * h))
	var m := StandardMaterial3D.new()
	m.albedo_texture = ImageTexture.create_from_image(img)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_NEAREST
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA_SCISSOR
	m.roughness = 1.0
	m.metallic_specular = 0.0
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	scorch = MeshInstance3D.new()
	scorch.name = "Scorch"
	scorch.mesh = st.commit()
	scorch.material_override = m
	scorch.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(scorch)

# A slow pendulum: more the further down, the lower lengths a little late.
func _swing() -> void:
	var im := rope.mesh as ImmediateMesh
	im.clear_surfaces()
	im.surface_begin(Mesh.PRIMITIVE_TRIANGLES)
	var last := _from
	for i in PIECES:
		var k := float(i + 1) / PIECES
		var sway := sin(_t * TAU / 7.0 - k * 1.3)
		var p := _from + Vector3(-1.1 * sqrt(k) + sway * 1.3 * k * k, -LENGTH * k, sin(_t * TAU / 11.0 - k) * 0.5 * k * k)
		for side in 4:
			var a := Vector3(cos(TAU * side / 4.0), 0, sin(TAU * side / 4.0)) * R
			var b := Vector3(cos(TAU * (side + 1) / 4.0), 0, sin(TAU * (side + 1) / 4.0)) * R
			var tone := Pal.RUST.lerp(Pal.NEAR_BLACK, 0.35 + 0.35 * float(side % 2)) if i < PIECES - 1 else Pal.COPPER
			for v: Vector3 in [last + a, last + b, p + b, last + a, p + b, p + a]:
				im.surface_set_color(tone)
				im.surface_add_vertex(v)
		last = p
	im.surface_end()

func _process(delta: float) -> void:
	_t += delta
	_swing()
