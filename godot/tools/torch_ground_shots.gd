# How bright is the ground ahead of a player with the torch (#1216)? Loads depot 6 (or the cellar) once and takes the cameras of the issue with every
# setting asked for (yard@-12 = that camera with another pitch, 25.9:0:103.5:230 = any spot and yaw); the numbers come from the finished picture. Needs a window:
#   python godot/tools/quiet.py --fixed-fps 60 --resolution 1280x720 -s res://tools/torch_ground_shots.gd -- out=<absolute folder>
#     [only=hall,wall,yard@-12] [try=before,after,a:dip=25:energy=1]      before = without the pool, after = as in data/night.json, a:... = changed numbers
#     [place=cellar] [frame=off]      frame=off: without the raid's screen frame, which lies over the edges of the picture (#1215)
# ground = mean luma (0-255) of the ground 2.5-6 m ahead, 0.7 m to each side, without the hand and whatever stands in front of it;
# sky = of the pixels where the view meets nothing; upper = the upper 40 % of the picture; black = share of pixels under 3 % of white;
# mid = the middle of the picture (+-10 % of its height), burnt = share of pixels above 230;
# wall below = mean of the lower half of the wall you face, white = share of its pixels above 230.
extends SceneTree

const GameData := preload("res://scripts/game_data.gd")
# feet x y z, yaw, pitch, torch on; a last number: pushed forward until the wall ahead is so many metres away
const CAMERAS := {
	"hall": [34, 0.05, 112, -90, 0, true], "yard": [-19, 0.05, 17, 165, -8, true], "rails": [-14, 0.05, 118, 205, 0, true],
	"down_on": [-60, 0.05, 19.5, 180, -30, true], "down_off": [-60, 0.05, 19.5, 180, -30, false], "wall": [-60, 0.05, 19.5, 180, 0, true, 2.0],
	"wall1": [-60, 0.05, 19.5, 180, 0, true, 1.0],
	"wall46": [-60, 0.05, 19.5, 180, 0, true, 4.6],
	"wall41": [-60, 0.05, 19.5, 180, 0, true, 4.1], "wall52": [-60, 0.05, 19.5, 180, 0, true, 5.2],
	"door": [-64.25, 0.0, 146.5, -110, 0, true],      # by a doorway, turned to its jamb: no pool may lie outside
	"hall_floor": [-53.02, 0.05, 86.85, 15, 0, true],
	"pond": [29.5, 0.3, -17.5, 270, 0, true],            # reeds seen from behind
}
const CELLAR := {"cellar": [5.5, 0.05, 5.2, 90, 0, true], "cellar_door": [7.9, 1.4, 5.2, 90, 0, true], "cellar_room": [2.5, 0.05, 0, 90, 0, true]}   # with place=cellar

var _player: CharacterBody3D
var _cam: Camera3D

func _initialize() -> void:
	_run()

func _frames(n: int) -> void:
	for i in n:
		await process_frame

func _run() -> void:
	var out := ""
	var only: Array = []
	var frame := true
	var where := "depot6"
	var tries: Array = ["before", "after"]
	for a in OS.get_cmdline_user_args():
		if a.begins_with("out="):
			out = a.substr(4)
		elif a.begins_with("place="):
			where = a.substr(6)
		elif a == "frame=off":
			frame = false
		elif a.begins_with("only="):
			only = a.substr(5).split(",")
		elif a.begins_with("try="):
			tries = a.substr(4).split(",")
	var cameras: Dictionary = CELLAR if where == "cellar" else CAMERAS
	if only.is_empty():
		only = cameras.keys()
	await process_frame
	root.get_node("Places").set("autostart", false)
	root.get_node("Menu").queue_free()
	root.get_node("WorldClock").set_process(false)
	root.get_node("GameState").state["minutes"] = 1260.0
	seed(1216)
	var place := (load("res://scenes/places/%s.tscn" % where) as PackedScene).instantiate()
	root.add_child(place)
	current_scene = place
	_player = place.get_node("Player")
	_player.set_process_input(false)
	_cam = _player.get_node("Head/Camera3D")
	await _frames(20)
	if place.has_node("Guards"):   # nobody walks through the picture with a torch of his own; the raid's dark screen frame stays
		place.get_node("Guards").free()
	if not frame and place.has_node("RaidRun"):
		place.get_node("RaidRun").free()
	var ground: Node = _cam.get_node("Flashlight/TorchGround")
	var mine: Dictionary = (ground.get("cfg") as Dictionary).duplicate()
	for id: String in only:
		var c: Array = []
		if ":" in id:   # any other spot: x:y:z:yaw
			c = [float(id.get_slice(":", 0)), float(id.get_slice(":", 1)), float(id.get_slice(":", 2)), float(id.get_slice(":", 3)), 0, true]
		else:
			c = cameras[id.get_slice("@", 0)].duplicate()
		if "@" in id:
			c[4] = float(id.get_slice("@", 1))
		_stand(Vector3(c[0], c[1], c[2]), c[3], c[4])
		(_player.get("_flashlight") as Node3D).visible = c[5]
		(_player.get("_hands") as Node).call("set_torch", c[5])
		await _frames(40)
		if c.size() > 6:
			var hit := _ray(-_cam.global_basis.z)
			_stand(_player.position - _cam.global_basis.z * (_cam.global_position.distance_to(hit["position"]) - float(c[6])), c[3], c[4])
			await _frames(20)
		var area := _areas()
		for t: String in tries:
			var p := t.split(":")
			for k: String in mine:
				ground.get("cfg")[k] = mine[k]
			if p[0] == "before":
				ground.get("cfg")["energy"] = 0.0
			for kv in p.slice(1):
				ground.get("cfg")[kv.get_slice("=", 0)] = float(kv.get_slice("=", 1))
			ground.call("tune")
			ground.set("_fresh", true)   # no fading in
			await _frames(8)
			var img := root.get_texture().get_image()
			img.save_png("%s/%s_%s.png" % [out, id.replace(":", "_"), p[0]])
			print("%-9s %-10s %s  draw calls %d" % [id, p[0], _read(img, area), Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME)])
	quit(0)

func _stand(at: Vector3, yaw: float, pitch: float) -> void:
	_player.position = at
	_player.rotation.y = deg_to_rad(yaw)
	(_player.get_node("Head") as Node3D).rotation.x = deg_to_rad(pitch)
	for k in ["_prev_body", "_tick_body"]:
		_player.set(k, _player.global_position)
	_player.reset_physics_interpolation()

func _ray(dir: Vector3) -> Dictionary:
	var from := _cam.global_position
	var q := PhysicsRayQueryParameters3D.create(from, from + dir * 300.0, _player.collision_mask, [_player.get_rid()])
	return _player.get_world_3d().direct_space_state.intersect_ray(q)

# Which picture pixels are ground ahead and which are sky, every second one of each row and column.
func _areas() -> Dictionary:
	var ahead := -_cam.global_basis.z
	ahead = Vector3(ahead.x, 0, ahead.z).normalized()
	var side := ahead.cross(Vector3.UP)
	var hands: Image = (_player.get("_hands_view") as SubViewport).get_texture().get_image()
	var size := Vector2i(root.get_texture().get_size())
	var into := {"ground": PackedVector2Array(), "sky": PackedVector2Array(), "low": PackedVector2Array()}
	var facing := _ray(-_cam.global_basis.z)
	var wall := PackedVector2Array()
	for y in range(0, size.y, 2):
		for x in range(0, size.x, 2):
			if hands.get_pixel(x * hands.get_width() / size.x, y * hands.get_height() / size.y).a > 0.0:
				continue
			var hit := _ray(_cam.project_ray_normal(Vector2(x, y) * root.get_visible_rect().size / Vector2(size)))
			if hit.is_empty():
				into["sky"].append(Vector2(x, y))
				continue
			if (hit["normal"] as Vector3).dot(facing["normal"]) > 0.9 and absf(((hit["position"] as Vector3) - (facing["position"] as Vector3)).dot(facing["normal"])) < 0.1 if not facing.is_empty() else false:
				wall.append(Vector2(x, y))
			var to: Vector3 = (hit["position"] as Vector3) - _cam.global_position
			if (hit["normal"] as Vector3).y > 0.6 and absf(to.dot(side)) < 0.7 and to.dot(ahead) > 2.5 and to.dot(ahead) < 6.0 and to.y < -1.0:
				into["ground"].append(Vector2(x, y))
	if not wall.is_empty():
		var half := (wall[0].y + wall[-1].y) * 0.5
		for p in wall:
			if p.y > half:
				into["low"].append(p)
	return into

func _read(img: Image, area: Dictionary) -> String:
	var h := img.get_height()
	var w := img.get_width()
	var sums := {"ground": 0.0, "sky": 0.0, "low": 0.0}
	var white := 0
	var lows := PackedFloat32Array([0.0])
	for k: String in area:
		for p: Vector2 in area[k]:
			sums[k] += _luma(img.get_pixelv(p))
			if k == "low":
				lows.append(_luma(img.get_pixelv(p)))
			white += int(k == "low" and _luma(img.get_pixelv(p)) > 230.0)
	var upper := 0.0
	var mid := 0.0
	var black := 0
	var burnt := 0
	var all := PackedFloat32Array()
	for y in h:
		for x in w:
			var l := _luma(img.get_pixel(x, y))
			upper += l if y < h * 2 / 5 else 0.0
			mid += l if absi(y - h / 2) < h / 10 and absi(x - w / 2) < h / 10 else 0.0
			black += int(l < 255.0 * 0.03)
			all.append(l)
			burnt += int(l > 230.0)
	all.sort()
	lows.sort()
	return "ground %5.1f (%d px)  sky %5.2f (%d px)  upper %5.2f  black %4.1f %%  mid %5.1f  burnt %.2f %%  brightest 1 %% from %5.1f  wall below %5.1f, white %.1f %%, its brightest 1 %% from %5.1f" % [
		sums["ground"] / maxi(area["ground"].size(), 1), area["ground"].size(), sums["sky"] / maxi(area["sky"].size(), 1), area["sky"].size(),
		upper / (w * (h * 2 / 5)), 100.0 * black / (w * h), mid / pow(h / 5 - 1, 2), 100.0 * burnt / (w * h), all[all.size() * 99 / 100],
		sums["low"] / maxi(area["low"].size(), 1), 100.0 * white / maxi(area["low"].size(), 1), lows[lows.size() * 99 / 100]]

static func _luma(c: Color) -> float:
	return (0.2126 * c.r + 0.7152 * c.g + 0.0722 * c.b) * 255.0
