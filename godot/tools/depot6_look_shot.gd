# Depot 6 moon strength, side by side (#648; needs a real window, NOT --headless):
#   godot --path godot --resolution 1280x720 -s res://tools/depot6_look_shot.gd -- out=<folder>/<prefix> [energies=0.35,0.25]
# Per camera, torch off and on: one frozen moment of the map shot at each moon energy, pasted left to right as
# <prefix>_<camera>_off.png / _torch.png. Torch off also prints the average brightness (0-255) of the fixed patches below.
# Only the picture changes: the game's own number stays in data/depot6/lamps.json "moon".
extends SceneTree

# camera -> [eye position, yaw, pitch]: "view2" and "east_gate" of depot6_station_perf.gd, at the eye height its pictures really have (the player drops a little while it waits)
const CAMERAS := {
	"platform": [Vector3(17.2, 2.49, -2.4), 54.0, -4.0],
	"east_gate": [Vector3(31.5, 1.7, 33.0), 90.0, 0.0],
}
# camera -> patch name -> pixels in a 1280x720 frame
const PATCHES := {
	"platform": {"lamp_pool": Rect2i(400, 520, 120, 60), "moon_slab": Rect2i(236, 455, 34, 22)},
	"east_gate": {"ground": Rect2i(400, 580, 400, 100)},
}
const GAP := 10

func _initialize() -> void:
	_run()

func _run() -> void:
	var out := ""
	var energies := PackedFloat64Array([0.35, 0.25])
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
		elif a.begins_with("energies="):
			energies = a.substr(9).split_floats(",")
	if out == "":
		push_error("say where to save: -- out=<folder>/<prefix>")
		quit(1)
		return
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	var map := (load("res://scenes/places/depot6.tscn") as PackedScene).instantiate() as Node3D
	root.add_child(map)
	var player := map.get_node("Player") as Node3D
	player.set_process_input(false)
	player.set_physics_process(false)
	for i in 60:
		await process_frame
	for n in root.find_children("*", "CanvasLayer", true, false):
		if not n.is_in_group("retro_pass"):
			(n as CanvasLayer).visible = false
	var moon := map.get_node("Moon") as DirectionalLight3D
	var head := player.get_node("Head") as Node3D
	paused = true  # people and flickering lamps stand still between the two halves of a pair
	for id: String in CAMERAS:
		var v: Array = CAMERAS[id]
		player.global_position = v[0] - Vector3(0, 1.7, 0)
		player.rotation = Vector3(0, deg_to_rad(v[1]), 0)
		head.position = Vector3(0, 1.7, 0)
		head.rotation = Vector3(deg_to_rad(v[2]), 0, 0)
		map.call("update_cells")
		for torch: bool in [false, true]:
			(head.get_node("Camera3D/Flashlight") as Node3D).visible = torch
			var sheet: Image
			for i in energies.size():
				moon.light_energy = energies[i]
				for f in 20:
					await process_frame
				var img := root.get_texture().get_image()
				img.convert(Image.FORMAT_RGB8)
				if sheet == null:
					sheet = Image.create_empty((img.get_width() + GAP) * energies.size() - GAP, img.get_height(), false, Image.FORMAT_RGB8)
				sheet.blit_rect(img, Rect2i(Vector2i.ZERO, img.get_size()), Vector2i(i * (img.get_width() + GAP), 0))
				if not torch:
					for p: String in PATCHES[id]:
						print("BRIGHTNESS %s %s moon %.2f: %.2f" % [id, p, energies[i], _brightness(img, PATCHES[id][p])])
			sheet.save_png("%s_%s_%s.png" % [out, id, "torch" if torch else "off"])
	print("DEPOT6 LOOK SHOTS OK")
	quit(0)

static func _brightness(img: Image, r: Rect2i) -> float:
	var sum := 0.0
	for y in range(r.position.y, r.end.y):
		for x in range(r.position.x, r.end.x):
			var c := img.get_pixel(x, y)
			sum += (c.r * 0.2126 + c.g * 0.7152 + c.b * 0.0722) * 255.0
	return sum / r.get_area()
