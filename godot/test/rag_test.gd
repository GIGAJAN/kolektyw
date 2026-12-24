# Headless test of the rag on the hurt hand (#773): fp_arms.gd has a "Rag" exactly while the arms are hurt or bad (hurt legs do not
# count), it never cuts into the torch, and its sheet equals a fresh bake (tools/bake_rag.gd).
#   godot --headless --path godot --fixed-fps 60 -s res://test/rag_test.gd
# Prints the numbers, then "RAG OK" (exit 0) or "RAG FAIL: <reason>" (exit 1). How it looks is not tested.
extends SceneTree

const PlayerScene := preload("res://scenes/player.tscn")
const Rag := preload("res://scripts/fp_rag.gd")
const Bake := preload("res://tools/bake_rag.gd")
# [name, legs HP, arms HP, is there a rag], in this order: it must come, stay, go and come back.
const CASES := [["healthy", 60.0, 40.0, false], ["legs", 10.0, 40.0, false], ["hurt", 60.0, 24.0, true], ["bad", 60.0, 8.0, true],
	["healed", 60.0, 40.0, false], ["hurt again", 60.0, 24.0, true]]

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run()

func _run() -> void:
	var player := PlayerScene.instantiate()
	root.add_child(player)
	for i in 6:
		await process_frame
	var hands: Node3D = player.get("_hands")
	for c: Array in CASES:
		root.get_node("GameState").state["health"] = {"legs": c[1], "arms": c[2]}
		for i in 3:
			await process_frame
		var found := hands.find_children("Rag*", "MeshInstance3D", true, false)
		print("RAG %s: %d" % [c[0], found.size()])
		if found.size() != (1 if c[3] else 0):
			return _fail("%s: %d rags on the hand" % [c[0], found.size()])
	var rag := hands.find_children("Rag*", "MeshInstance3D", true, false)[0] as MeshInstance3D
	if rag.layers != 1 << 19:
		return _fail("the rag is not on the hands' own render layer")
	var faces := rag.mesh.get_faces()
	var gap := _gap_to_torch(faces, hands)
	print("RAG triangles %d, nearest to the torch's barrel %.1f mm" % [faces.size() / 3, gap * 1000.0])
	if faces.size() / 3 > 600:
		return _fail("%d triangles, more than a prop may have" % (faces.size() / 3))
	if gap < 0.0:
		return _fail("the rag cuts %.1f mm into the torch" % (-gap * 1000.0))
	var fresh := Bake.paint(hands.call("rag_strips"))
	var saved := Image.load_from_file(ProjectSettings.globalize_path(Rag.SHEET))
	var colours := {}
	var wrong := 0
	for y in fresh.get_height():
		for x in fresh.get_width():
			colours[saved.get_pixel(x, y).to_html(false)] = true
			wrong += int(saved.get_pixel(x, y).to_rgba32() != fresh.get_pixel(x, y).to_rgba32())
	print("RAG sheet %d px, %d colours, %d pixels off a fresh bake" % [saved.get_width(), colours.size(), wrong])
	if colours.size() > 24 or wrong > 0:
		return _fail("the sheet is not a fresh bake: run tools/bake_rag.gd, then --import")
	print("RAG OK")
	quit(0)

# Smallest distance from the rag (sampled inside every triangle) to the barrel; below zero = inside it.
func _gap_to_torch(faces: PackedVector3Array, hands: Node3D) -> float:
	var axis: Array = hands.get("_torch_axis")
	var skel: Skeleton3D = hands.get("_skel")
	var to_skel := skel.get_bone_global_pose(skel.find_bone("hand.R"))
	var ends: Vector2 = hands.get("_torch").call("extent_from_grip")
	var best := 1e9
	for i in range(0, faces.size(), 3):
		for a in 5:
			for b in 5 - a:
				var p := to_skel * (faces[i] + (faces[i + 1] - faces[i]) * a / 4.0 + (faces[i + 2] - faces[i]) * b / 4.0)
				var off := p - (axis[0] as Vector3)
				var along := off.dot(axis[1])
				if along > ends.x and along < ends.y:
					best = minf(best, (off - (axis[1] as Vector3) * along).length() - float(axis[2]))
	return best

func _fail(why: String) -> void:
	print("RAG FAIL: ", why)
	quit(1)
