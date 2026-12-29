# Headless test of the hands on the bike's bar and the torch strapped to it (#1181, scripts/bike_hands.gd,
# bike_front.gd), on its own flat floor: in the saddle the walking arms are hidden, the bike is two meshes (the front
# turns with the bar) and two fists lie on the bar's grips (measured from the bike's own mesh) with the bar turned
# 35 degrees either way and the bike leaning 19.6 degrees either way; each sleeve has an elbow (a break of at least
# 12 degrees seen from above, two parts of 0.25 to 0.40 m); the torch's and the dynamo lamp's light look where the
# FRONT WHEEL points; the bar's turn is blended between ticks without a step; off the bike all of it is gone, the
# bike is one mesh again, the walking arms are back and the light is back with the view. Also the triangle count.
#   godot --headless --path godot -s res://test/bike_hands_test.gd --fixed-fps 60
# Prints the measured numbers and "BIKE HANDS OK" (exit 0) or "BIKE HANDS FAIL: <reason>" (exit 1).
extends SceneTree

const PlayerScene := preload("res://scenes/player.tscn")
const RideBike := preload("res://scripts/ride_bike.gd")
const Bike := preload("res://scripts/folding_bike.gd")
const Hands := preload("res://scripts/bike_hands.gd")
const HitchArt := preload("res://scripts/bike_hitch_art.gd")

const NEAR := 0.015            # metres a fist may be off its grip
const AIM_DEG := 2.0
const BREAK_DEG := 12.0        # the least an elbow must show, seen from above
const PART := [0.25, 0.40]     # metres: upper arm and forearm, the bar straight
const MAX_SLEEVES := 480
# The first brief's aim was 900 for arms and torch. The pack's two hands alone are 904 triangles (the same hands as
# when walking, as asked) and the torch is 304; the conductor accepted that. This guards what was built.
const MAX_TRIANGLES := 1760

var _world: Node3D
var _player: CharacterBody3D
var _bike: Node3D

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run.call_deferred()

func _run() -> void:
	var why: String = await _check()
	print("BIKE HANDS OK" if why == "" else "BIKE HANDS FAIL: " + why)
	quit(0 if why == "" else 1)

func _frames(n: int) -> void:
	for i in n:
		await process_frame

# The middles of the two grips on the ridden bike's mesh: [right, left], in the bike's space.
func _grips() -> Array:
	var found := []
	for q: Dictionary in Bike.new(0.0).patches:
		if q["m"] != Bike.GRIP or not q.has("p") or q["p"].size() != 3 or q["p"][0].size() != 7:
			continue
		var ends := []
		for ring: Array in [q["p"][0], q["p"][2]]:
			var mid := Vector3.ZERO
			for k in 6:
				mid += (ring[k] as Vector3) / 6.0
			ends.append(mid)
		if ends[0].y > 0.95:
			found.append((ends[0] + ends[1]) * 0.5)
	found.sort_custom(func(a: Vector3, b: Vector3) -> bool: return a.z > b.z)
	return found

func _flat_angle(a: Vector3, b: Vector3) -> float:
	return rad_to_deg(Vector2(a.x, a.z).angle_to(Vector2(b.x, b.z)))

func _check() -> String:
	_world = Node3D.new()
	root.add_child(_world)
	current_scene = _world
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(400, 1, 400)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position = Vector3(0, -0.5, 0)
	_world.add_child(floor_body)
	_player = PlayerScene.instantiate() as CharacterBody3D
	_player.position = Vector3(1.2, 0.02, 0.5)
	_world.add_child(_player)
	_bike = RideBike.stand(_world, Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3.ZERO))
	await _frames(20)
	var cfg: Dictionary = _bike.get("cfg")
	var walking := _player.get("_hands") as Node3D
	var light := _player.get_node("Head/Camera3D/Flashlight") as SpotLight3D
	var cam := _player.get_node("Head/Camera3D") as Camera3D
	light.visible = true
	if walking == null or not walking.visible:
		return "no walking arms before getting on"
	if not root.find_children("BikeHands*", "", true, false).is_empty():
		return "riding hands on a bike nobody rides"

	var model := _bike.get("look") as Node3D
	var picture := (model.get_node("Look") as MeshInstance3D).material_override
	var bike_meshes := func() -> int:
		return model.find_children("*", "MeshInstance3D", true, false).filter(func(m: MeshInstance3D) -> bool: return m.material_override == picture).size()
	var parked: int = bike_meshes.call()
	if not _bike.call("mount", _player):
		return "could not get on"
	await _frames(5)
	var hands := model.get_node_or_null("BikeHands") as Node3D
	var bar := model.get_node_or_null("Look/Front") as Node3D
	print("bike meshes: %d parked, %d ridden" % [parked, bike_meshes.call()])
	if parked != 1 or bike_meshes.call() != 2 or bar == null:
		return "the parked bike must be 1 mesh and the ridden one 2 (body and turning front)"
	if walking.visible:
		return "in the saddle the walking arms (and the torch in them) still show"
	if hands == null or hands.get_node_or_null("Front/Fists") == null or hands.get_node_or_null("Sleeves") == null or hands.get_node_or_null("Front/BarTorch") == null:
		return "in the saddle: no riding hands, no sleeves or no torch on the bar"
	var count := Hands.triangles()
	var total: int = int(count["hands"]) + int(count["sleeves"]) + int(count["torch"]) + int(count["strap"])
	print("triangles: two hands %d + two sleeves %d + torch %d + strap %d = %d (guarded at %d); draw calls: fists 1, sleeves 1, torch 2, the bike's front 1; the strap rides in the dynamo's mesh" % [
			count["hands"], count["sleeves"], count["torch"], count["strap"], total, MAX_TRIANGLES])
	if total > MAX_TRIANGLES or int(count["sleeves"]) > MAX_SLEEVES:
		return "%d triangles (sleeves %d), at most %d (%d)" % [total, count["sleeves"], MAX_TRIANGLES, MAX_SLEEVES]
	var grips := _grips()
	if grips.size() != 2:
		return "found %d grips on the bike's mesh, not 2" % grips.size()
	var fists: Array = Hands.fist_centres()
	var mesh_node := model.get_node("Look") as Node3D
	var fist_front := hands.get_node("Front") as Node3D
	bar.set_process(false)   # the bar is turned by hand here
	bar.set_physics_process(false)
	for steer_deg: float in [-35.0, 0.0, 35.0]:
		for deg: float in [0.0, 19.6, -19.6]:
			_bike.set("lean", deg_to_rad(deg))
			_bike.call("pose_view", 1.0 / 60.0)
			bar.call("turn", deg_to_rad(steer_deg))
			hands.call("follow")
			var off := []
			for i in 2:
				off.append((fist_front.global_transform * (fists[i] as Vector3)).distance_to(mesh_node.global_transform * Bike.front_turn(steer_deg) * (grips[i] as Vector3)))
			var parts := []
			for i in 2:
				var a: Array = hands.call("arm", i)
				parts.append("%.2f + %.2f" % [(a[0] as Vector3).distance_to(a[1]), (a[1] as Vector3).distance_to(a[2])])
			print("bar %+.0f, lean %+.1f: right fist %.4f m from its grip, left %.4f m; sleeves (upper + fore) right %s m, left %s m; laid out in %d usec" % [
					steer_deg, deg, off[0], off[1], parts[0], parts[1], hands.get("sleeve_usec")])
			if maxf(off[0], off[1]) > NEAR:
				return "bar %+.0f, lean %+.1f: a fist is %.3f m from its grip" % [steer_deg, deg, maxf(off[0], off[1])]
	_bike.set("lean", 0.0)
	_bike.call("pose_view", 1.0 / 60.0)
	bar.call("turn", 0.0)
	hands.call("follow")
	for i in 2:
		var a: Array = hands.call("arm", i)
		var upper: Vector3 = (a[1] as Vector3) - (a[0] as Vector3)
		var fore: Vector3 = (a[2] as Vector3) - (a[1] as Vector3)
		var seen_from_above := absf(rad_to_deg(Vector2(upper.x, upper.z).angle_to(Vector2(fore.x, fore.z))))
		print("%s arm, bar straight: upper %.3f m, forearm %.3f m, the elbow breaks %.1f deg seen from above (%.1f deg in all), %.3f m below the line shoulder-wrist" % [
				["right", "left"][i], upper.length(), fore.length(), seen_from_above, rad_to_deg(upper.angle_to(fore)),
				((a[0] as Vector3) + (a[2] as Vector3)).y * 0.5 - (a[1] as Vector3).y])
		if seen_from_above < BREAK_DEG:
			return "the %s elbow breaks only %.1f degrees seen from above" % [["right", "left"][i], seen_from_above]
		if minf(upper.length(), fore.length()) < PART[0] or maxf(upper.length(), fore.length()) > PART[1]:
			return "a part of the %s sleeve is %.2f / %.2f m long" % [["right", "left"][i], upper.length(), fore.length()]
	# the lights look where the front wheel points, whatever the head does
	_bike.set("head_yaw", deg_to_rad(90.0))
	var lamp_light := model.get_node("Look/Lamp").get("light") as SpotLight3D
	for steer_deg: float in [20.0, -20.0]:
		bar.call("turn", deg_to_rad(steer_deg))
		await _frames(2)
		bar.call("turn", deg_to_rad(steer_deg))
		hands.call("follow")
		var wheel := bar.global_basis.x
		var torch_off := absf(_flat_angle(-light.global_basis.z, wheel))
		var lamp_off := absf(_flat_angle(-lamp_light.global_basis.z, wheel))
		print("bar %+.0f, head turned 90: the front wheel points %.1f deg from the bike's line; the torch light is %.2f deg from the wheel, the lamp light %.2f deg; the view %.1f deg from the bike's line" % [
				steer_deg, absf(_flat_angle(wheel, _bike.call("ahead"))), torch_off, lamp_off, absf(_flat_angle(-cam.global_basis.z, _bike.call("ahead")))])
		if torch_off > AIM_DEG or lamp_off > AIM_DEG:
			return "a light looks %.1f degrees away from where the front wheel points" % maxf(torch_off, lamp_off)
		if absf(_flat_angle(wheel, _bike.call("ahead"))) < 15.0:
			return "the front did not turn"
	if (model.get_node("Look/Lamp/Dynamo") as MeshInstance3D).mesh != HitchArt._mesh("dynamo_strap"):
		return "no strap round the torch"
	_bike.set("head_yaw", 0.0)
	# between two ticks of a steady turn-in the bar moves on every drawn frame and never back: 144 frames a second
	bar.set_physics_process(true)
	_bike.set("steer", 0.0)
	var drawn := []
	var clock := 0.0
	for tick in 12:
		_bike.set("steer", deg_to_rad(2.0 * (tick + 1)))
		bar.call("_physics_process", 1.0 / 60.0)
		while clock < 1.0:
			drawn.append(rad_to_deg(float(bar.call("angle_at", clock))))
			clock += 60.0 / 144.0
		clock -= 1.0
	bar.set_physics_process(false)
	var least := INF
	var most := 0.0
	for i in range(3, drawn.size()):
		least = minf(least, drawn[i] - drawn[i - 1])
		most = maxf(most, drawn[i] - drawn[i - 1])
	print("turning in 2 deg a tick, drawn at 144 a second: %d frames, each %.3f to %.3f deg further (0.833 would be even)" % [drawn.size(), least, most])
	if least <= 0.0 or most > 1.2:
		return "the bar steps between ticks (%.3f to %.3f degrees a frame)" % [least, most]
	_bike.set("steer", 0.0)
	bar.set_process(true)
	bar.set_physics_process(true)

	if not _bike.call("dismount"):
		return "could not get off"
	await _frames(4)
	var left := root.find_children("BikeHands*", "", true, false)
	var back := absf(rad_to_deg((-light.global_basis.z).angle_to(-cam.global_basis.z)))
	var dynamo := ((_bike.get("look") as Node3D).get_node("Look/Lamp/Dynamo") as MeshInstance3D).mesh
	print("off the bike: %d riding-hand nodes left, %d bike mesh, walking arms %s, the light %.2f deg from the view and %.3f m from the eye, strap %s" % [left.size(), bike_meshes.call(),
			"visible" if walking.visible else "HIDDEN", back, light.global_position.distance_to(cam.global_position), "gone" if dynamo == HitchArt._mesh("dynamo") else "STILL THERE"])
	if not left.is_empty():
		return "the riding hands are still there after getting off"
	if bike_meshes.call() != 1:
		return "the parked bike is not one mesh again"
	if not walking.visible:
		return "the walking arms did not come back"
	if light.get_parent() != cam or back > AIM_DEG or light.global_position.distance_to(cam.global_position) > 0.6:
		return "the light did not come back to the hand"
	if dynamo != HitchArt._mesh("dynamo"):
		return "the torch's strap stayed on the bar"
	return ""
