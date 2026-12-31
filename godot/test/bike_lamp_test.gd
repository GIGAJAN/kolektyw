# Headless test of the folding bike's dynamo lamp (#1182, scripts/bike_lamp.gd), on its own flat floor: dark when the
# bike stands, when nobody rides and below lampMinSpeed; brighter with speed up to lampFullSpeed and no brighter above
# it; wavering only when slow; dark within 0.3 s of stopping; the colour is the palette's old bulb; on a real ride it
# comes on and looks where the bike points while the head looks aside. Also the dynamo's triangle count.
#   godot --headless --path godot -s res://test/bike_lamp_test.gd --fixed-fps 60
# Prints the measured numbers and "BIKE LAMP OK" (exit 0) or "BIKE LAMP FAIL: <reason>" (exit 1).
extends SceneTree

const PlayerScene := preload("res://scenes/player.tscn")
const RideBike := preload("res://scripts/ride_bike.gd")
const Art := preload("res://scripts/bike_hitch_art.gd")
const PaletteScript := preload("res://scripts/palette.gd")

const TICK := 1.0 / 60.0
const MAX_TRIANGLES := 120
const AIM_DEG := 2.0
const CRUISE_OVER_SLOW := 2.0   # the speed must be plain to see in the light
const WAVER := 0.1              # least share of the light a slow wheel wavers by within a second

var _lamp: Node3D
var _light: SpotLight3D

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run.call_deferred()

func _run() -> void:
	var why: String = await _check()
	print("BIKE LAMP OK" if why == "" else "BIKE LAMP FAIL: " + why)
	quit(0 if why == "" else 1)

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame

# Hold a speed for `seconds`; [mean, least, most] light energy over the last second of it.
func _hold(speed: float, ridden: bool, seconds: float) -> Array:
	var seen := []
	for i in int(seconds / TICK):
		_lamp.call("tick", TICK, speed, ridden)
		if i >= int((seconds - 1.0) / TICK):
			seen.append(float(_lamp.call("energy")))
	var sum := 0.0
	for e: float in seen:
		sum += e
	return [sum / seen.size(), seen.min(), seen.max()]

func _check() -> String:
	var count: int = Art.triangles()["dynamo"]
	print("dynamo, wire and tape: %d triangles (at most %d); the lit glass is 7 more, its own draw call; one light, no shadows" % [count, MAX_TRIANGLES])
	if count > MAX_TRIANGLES:
		return "%d triangles, at most %d" % [count, MAX_TRIANGLES]
	var world := Node3D.new()
	root.add_child(world)
	current_scene = world
	var floor_body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = Vector3(400, 1, 400)
	shape.shape = box
	floor_body.add_child(shape)
	floor_body.position = Vector3(0, -0.5, 0)
	world.add_child(floor_body)
	var player := PlayerScene.instantiate() as CharacterBody3D
	player.position = Vector3(1.2, 0.02, 0.5)
	world.add_child(player)
	var bike := RideBike.stand(world, Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3.ZERO))
	await _ticks(20)
	_lamp = (bike.get("look") as Node3D).get_node_or_null("Look/Lamp") as Node3D
	if _lamp == null or _lamp.get_node_or_null("Dynamo") == null:
		return "the bike has no dynamo lamp"
	var cfg: Dictionary = _lamp.get("cfg")
	var lights := world.find_children("*", "Light3D", true, false).filter(func(l: Node) -> bool: return not player.is_ancestor_of(l)).size()
	print("parked, nobody on it: energy %.3f, glass %s, %d lights in the place (the bike must add none)" % [float(_lamp.call("energy")),
			"lit" if (_lamp.get_node("Glow") as Node3D).visible else "dark", lights])
	if float(_lamp.call("energy")) != 0.0 or (_lamp.get_node("Glow") as Node3D).visible:
		return "the parked bike's lamp is lit"
	if lights != 0 or _lamp.get("light") != null:
		return "the parked bike has a light in the scene (%d lights)" % lights

	# by the numbers, the lamp fed with speeds by hand
	_lamp.set_physics_process(false)
	var nobody: Array = _hold(4.5, false, 1.5)
	if _lamp.get("light") != null:
		return "a light in the scene with nobody riding"
	_hold(4.5, true, 0.5)
	_light = _lamp.get("light") as SpotLight3D
	var mine := _lamp.find_children("*", "Light3D", true, false).size()
	print("ridden: %d real light, shadows %s, colour %s" % [mine, "on" if _light.shadow_enabled else "off", _light.light_color.to_html(false)])
	if mine != 1 or _light.shadow_enabled:
		return "more than one light, or it casts shadows"
	if not _light.light_color.is_equal_approx(PaletteScript.TORCH_BULB):
		return "the light is %s, not the palette's TORCH_BULB" % _light.light_color.to_html(false)
	var seen := {}
	for v: float in [0.0, 0.9, 1.5, 2.5, 3.5, 4.5, 5.5, 7.5]:
		seen[v] = _hold(v, true, 3.0)
		print("%.1f m/s: energy %.3f (from %.3f to %.3f in a second)" % [v, seen[v][0], seen[v][1], seen[v][2]])
	print("4.5 m/s with nobody in the saddle: %.3f" % nobody[2])
	if nobody[2] != 0.0:
		return "it shines with nobody riding"
	if seen[0.0][2] != 0.0 or seen[0.9][2] != 0.0:
		return "it shines at rest or below lampMinSpeed"
	if not (seen[1.5][0] > 0.0 and seen[2.5][0] > seen[1.5][0] and seen[3.5][0] > seen[2.5][0] and seen[4.5][0] > seen[3.5][0] and seen[5.5][0] > seen[4.5][0]):
		return "it does not get brighter with speed"
	print("cruising (5.5 m/s) gives %.2f times the light of riding slowly (2.5 m/s)" % (seen[5.5][0] / seen[2.5][0]))
	if seen[5.5][0] < CRUISE_OVER_SLOW * seen[2.5][0]:
		return "cruising is not clearly brighter than riding slowly"
	if absf(seen[5.5][0] - seen[7.5][0]) > 0.0001 or absf(seen[5.5][0] - float(cfg["energy"])) > 0.0001:
		return "5.5 and 7.5 m/s differ, or neither is the full energy"
	for v: float in [1.5, 2.5]:
		if seen[v][2] - seen[v][1] < WAVER * seen[v][0]:
			return "it should waver at %.1f m/s" % v
	for v: float in [3.5, 5.5]:
		if seen[v][2] - seen[v][1] > 0.0001:
			return "it should be steady at %.1f m/s" % v
	_hold(4.5, true, 1.5)
	var dark_after := -1.0
	for i in 30:
		_lamp.call("tick", TICK, 0.0, true)
		if float(_lamp.call("energy")) == 0.0 and dark_after < 0.0:
			dark_after = (i + 1) * TICK
	print("stopped from 4.5 m/s: dark after %.2f s" % dark_after)
	if dark_after < 0.0 or dark_after > 0.3:
		return "still lit 0.3 s after stopping"

	# a real ride
	_lamp.set_physics_process(true)
	if not bike.call("mount", player):
		return "could not get on"
	await _ticks(10)
	if float(_lamp.call("energy")) != 0.0:
		return "lit in the saddle at a standstill"
	Input.action_press("move_forward")
	await _ticks(300)
	_light = _lamp.get("light") as SpotLight3D
	bike.set("head_yaw", deg_to_rad(90.0))
	await _ticks(3)
	var ahead: Vector3 = bike.call("ahead")
	var aim := -_light.global_basis.z
	var off := absf(rad_to_deg(Vector2(aim.x, aim.z).angle_to(Vector2(ahead.x, ahead.z))))
	print("riding at %.2f m/s, head turned 90: energy %.3f, the lamp looks %.2f deg from where the bike points and %.1f deg down, %.2f m above the ground" % [
			absf(float(bike.get("speed"))), float(_lamp.call("energy")), off, rad_to_deg(asin(-aim.y)), _light.global_position.y])
	if float(_lamp.call("energy")) <= 0.0 or not (_lamp.get_node("Glow") as Node3D).visible:
		return "riding, but the lamp is dark"
	if off > AIM_DEG:
		return "the lamp looks %.1f degrees away from where the bike points" % off
	Input.action_release("move_forward")
	bike.set("speed", 0.0)
	bike.set("head_yaw", 0.0)
	await _ticks(18)
	if float(_lamp.call("energy")) != 0.0:
		return "still lit 0.3 s after the bike stopped"
	if not bike.call("dismount"):
		return "could not get off"
	await _ticks(10)
	print("off the bike: energy %.3f" % float(_lamp.call("energy")))
	if float(_lamp.call("energy")) != 0.0 or _lamp.get("light") != null:
		return "lit, or a light left in the scene, with nobody on the bike"
	return ""
