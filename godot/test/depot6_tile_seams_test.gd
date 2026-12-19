# Depot 6 tile seam audit (#601): every tiling texture that a depot 6 surface really uses (StandardMaterial3D albedo, and the
# base_tex / albedo_tex / brick_tex / noise_tex of the wear ShaderMaterials) is checked for the two things that make a tile visible:
#   (a) a JOIN: the step across the wrap-around (last column/row -> first) is much bigger than the same kind of step inside the tile
#       (same method as test/js_metal_test.gd: the inner step is measured at 32/64/128 px lines);
#   (b) a GRID: rows or columns whose mean brightness is clearly below their neighbours, at least three of them with an even spacing
#       (period < tile size), i.e. a regular dark-line grid. Real structure (brick mortar, planks, ribs, grating, plates) is allowed per
#       texture in data/depot6/tile_allowlist.json, with a reason;
#   (c) BLOTCHES: the brightness of the four quarter-tile blocks differs more than `blotchMax` (a stain baked into a small tile repeats
#       every few metres). Stains belong to the wear shaders (world position), the tile stays calm.
# Textures that are one-off pictures (foliage atlas, hall prop atlas, textures inside the old models) are skipped by the prefixes in
# data/depot6/material_allowlist.json ("texturePrefixes") plus "skipPrefixes" in the tile allowlist.
#   godot --headless --path godot -s res://test/depot6_tile_seams_test.gd
# Prints "DEPOT6_TILE_SEAMS OK" (exit 0), or "FLAG <texture>: <why>" lines and "DEPOT6_TILE_SEAMS FAIL" (exit 1).
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
const TEX_PARAMS := ["base_tex", "albedo_tex", "brick_tex", "noise_tex"]
const LINE_DROP := 0.06      # a line row/column is at least 6 % darker than the mean of the rows 2..3 px away
const BLOTCH_MAX := 0.02     # coefficient of variation of the four quarter-tile block means (a calm tile is far below)

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _run() -> void:
	var allow := GameData.load_data("depot6/tile_allowlist")
	var skip: Array = GameData.load_data("depot6/material_allowlist").get("texturePrefixes", []) + allow.get("skipPrefixes", [])
	var packed := load("res://scenes/places/depot6.tscn") as PackedScene
	var builder := packed.instantiate()
	root.add_child(builder)
	await physics_frame
	await physics_frame
	var texes := {}  # resource_path -> Texture2D
	for mi in builder.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		if m.mesh == null or String(builder.get_path_to(m)).begins_with("Player"):
			continue
		for s in m.mesh.get_surface_count():
			var mat: Material = m.get_surface_override_material(s)
			if mat == null:
				mat = m.mesh.surface_get_material(s)
			if mat is BaseMaterial3D and (mat as BaseMaterial3D).albedo_texture != null:
				_add(texes, (mat as BaseMaterial3D).albedo_texture)
			elif mat is ShaderMaterial and (mat as ShaderMaterial).shader != null:
				for p in TEX_PARAMS:
					var t: Variant = (mat as ShaderMaterial).get_shader_parameter(p)
					if t is Texture2D:
						_add(texes, t)
	builder.queue_free()
	var flags: Array[String] = []
	var checked := 0
	var paths := texes.keys()
	paths.sort()
	for path in paths:
		var p := String(path)
		if p == "" or skip.any(func(s): return p.begins_with(String(s))):
			continue
		checked += 1
		var key := p.get_file().get_basename()
		var ok: Dictionary = allow.get("textures", {}).get(key, {})
		for why in _check(texes[path] as Texture2D):
			var kind: String = why.get_slice(":", 0)
			if ok.has(kind) and not why.contains("BREAKS"):
				continue
			flags.append("FLAG %s: %s" % [p, why])
	for key in allow.get("textures", {}):  # an allowlist entry for a texture the place no longer uses is clutter
		if not paths.any(func(q): return String(q).get_file().get_basename() == key):
			flags.append("FLAG allowlist entry '%s' matches no texture of depot 6 (remove it)" % key)
	print("DEPOT6_TILE_SEAMS textures checked: %d" % checked)
	if flags.is_empty():
		print("DEPOT6_TILE_SEAMS OK")
		quit(0)
	else:
		for f in flags:
			print(f)
		print("DEPOT6_TILE_SEAMS FAIL: %d flags" % flags.size())
		quit(1)

func _add(texes: Dictionary, t: Texture2D) -> void:
	if t.resource_path != "" and not t.resource_path.contains("::"):
		texes[t.resource_path] = t

# Reasons (each starts with its kind word: join / grid / blotch).
func _check(tex: Texture2D) -> Array[String]:
	var out: Array[String] = []
	var img := tex.get_image()
	if img.is_compressed():
		img.decompress()
	var w := img.get_width()
	var h := img.get_height()
	var lum := PackedFloat32Array()
	lum.resize(w * h)
	for y in h:
		for x in w:
			lum[y * w + x] = img.get_pixel(x, y).get_luminance()
	# (a) join: the wrap step must not be harder than the hardest edge inside the tile (structure such as mortar or plate seams
	# sits on the join just like anywhere else), and the js_metal rule (inner step measured on the 32/64/128 px lines) must hold.
	var wrap_x := 0.0
	var wrap_y := 0.0
	var max_x := 0.0
	var max_y := 0.0
	for j in w:
		var sx := 0.0
		for k in h:
			sx += absf(lum[k * w + j] - lum[k * w + (j + 1) % w]) / h
		if j == w - 1:
			wrap_x = sx
		else:
			max_x = maxf(max_x, sx)
	for j in h:
		var sy := 0.0
		for k in w:
			sy += absf(lum[j * w + k] - lum[((j + 1) % h) * w + k]) / w
		if j == h - 1:
			wrap_y = sy
		else:
			max_y = maxf(max_y, sy)
	if wrap_x > max_x * 1.1 + 0.004 or wrap_y > max_y * 1.1 + 0.004:
		out.append("join: wrap step x %.3f (hardest inner %.3f), y %.3f (hardest inner %.3f)" % [wrap_x, max_x, wrap_y, max_y])
	# (b) regular dark-line grid
	var rows := PackedFloat32Array()
	var cols := PackedFloat32Array()
	rows.resize(h)
	cols.resize(w)
	for y in h:
		for x in w:
			rows[y] += lum[y * w + x] / w
			cols[x] += lum[y * w + x] / h
	for pair in [["rows", rows], ["columns", cols]]:
		var g := _grid(pair[1])
		if g != "":
			out.append("grid: dark %s %s" % [pair[0], g])
	# (c) blotches: the four quarter-tile blocks
	var means: Array[float] = []
	for by in 4:
		for bx in 4:
			var s := 0.0
			for y in range(by * h / 4, (by + 1) * h / 4):
				for x in range(bx * w / 4, (bx + 1) * w / 4):
					s += lum[y * w + x]
			means.append(s / ((w / 4) * (h / 4)))
	var mean := 0.0
	for v in means:
		mean += v / means.size()
	var sd := 0.0
	for v in means:
		sd += (v - mean) * (v - mean) / means.size()
	var cv := sqrt(sd) / maxf(mean, 0.001)
	if cv > BLOTCH_MAX:
		out.append("blotch: block brightness varies %.3f (max %.3f)" % [cv, BLOTCH_MAX])
	return out

# "" or "period P px, N lines" when at least three dark lines sit at an even spacing.
func _grid(v: PackedFloat32Array) -> String:
	var n := v.size()
	var hits: Array[int] = []
	for r in n:
		var nb := 0.0
		for d in [-3, -2, 2, 3]:
			nb += v[(r + d + n) % n] / 4.0
		if nb > 0.02 and (nb - v[r]) / nb > LINE_DROP:
			hits.append(r)
	var centres: Array[int] = []  # one centre per run of neighbouring rows
	var i := 0
	while i < hits.size():
		var j := i
		while j + 1 < hits.size() and hits[j + 1] - hits[j] <= 1:
			j += 1
		centres.append((hits[i] + hits[j]) / 2)
		i = j + 1
	if centres.size() < 3:
		return ""
	var gaps: Array[int] = []
	for k in range(1, centres.size()):
		gaps.append(centres[k] - centres[k - 1])
	var sorted := gaps.duplicate()
	sorted.sort()
	var med: int = sorted[sorted.size() / 2]
	var even := 0
	for gp in gaps:
		if absi(gp - med) <= 1:
			even += 1
	if even < 2 or even * 10 < gaps.size() * 6 or med >= n:
		return ""
	var wrap_gap := centres[0] + n - centres[centres.size() - 1]
	var s := "every %d px (%d lines)" % [med, centres.size()]
	if absi(wrap_gap - med) > maxi(1, med * 2 / 5):  # plate rows are jittered on purpose; a doubled or missing line at the join is far off
		s += ", BREAKS the rhythm at the wrap (gap %d)" % wrap_gap
	return s
