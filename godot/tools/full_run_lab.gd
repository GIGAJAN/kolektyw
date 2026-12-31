# Controls and camera measurements of the full-run audit (#1080), headless, in ticks and metres (frame times of this
# machine mean nothing). Prints "LAB <name>: <numbers>".
#   REEL_HOME=<dir> XDG_DATA_HOME=<dir> godot --headless --fixed-fps 60 --path godot -s res://tools/full_run_lab.gd
extends SceneTree

const Log := preload("res://tools/full_run_log.gd")
const Drive := preload("res://tools/full_run_drive.gd")
const MoveProfile := preload("res://scripts/move_profile.gd")

var d: Drive
var log: Log
var cfg: Dictionary
var world: Node3D
var p: CharacterBody3D

func _initialize() -> void:
	var home := OS.get_environment("REEL_HOME")
	if home == "" or not OS.get_user_data_dir().begins_with(home):
		printerr("LAB: needs REEL_HOME")
		quit(2)
		return
	_run()

func _box(at: Vector3, size: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	var s := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = size
	s.shape = shape
	b.add_child(s)
	b.position = at
	world.add_child(b)
	return b

func _place(at: Vector3, yaw: float = 0.0) -> void:
	d.release_all()
	log.shortcut("player put at %s, yaw %.0f, by script" % [at, yaw])
	p.global_position = at
	p.velocity = Vector3.ZERO
	p.rotation.y = deg_to_rad(yaw)
	p.get_node("Head").rotation.x = 0.0
	await d.wait(1.0)

func _ticks_until(cond: Callable, most: int = 120) -> int:
	for i in most:
		await physics_frame
		await process_frame
		if cond.call():
			return i + 1
	return -1

func _speed() -> float:
	return Vector2(p.velocity.x, p.velocity.z).length()

func _run() -> void:
	Input.use_accumulated_input = false
	await process_frame
	root.get_node("Places").set("autostart", false)
	root.get_node("GameState").reset_state()
	log = Log.new(self)
	d = Drive.new(self, log)
	cfg = MoveProfile.numbers()
	world = Node3D.new()
	root.add_child(world)
	_box(Vector3(0, -0.5, 0), Vector3(400, 1, 400))
	p = (load("res://scenes/player.tscn") as PackedScene).instantiate()
	world.add_child(p)
	d.player = p
	d.head = p.get_node("Head")
	log.player = p
	log.segment = "lab"
	await process_frame
	var cam: Camera3D = p.get_node("Head/Camera3D")
	var head: Node3D = p.get_node("Head")

	await _place(Vector3.ZERO)
	print("LAB eye: standing %.2f m, fov %.0f vertical (%.0f wide on 16:9), near %.3f m" % [cam.global_position.y, cam.fov, rad_to_deg(2.0 * atan(tan(deg_to_rad(cam.fov) * 0.5) * 16.0 / 9.0)), cam.near])

	# response, ticks of 1/60 s from the key event
	d.key(KEY_W, true)
	var t0 := p.global_position.z
	print("LAB input: W -> first movement %d ticks, full 4 m/s after %d ticks" % [await _ticks_until(func() -> bool: return p.global_position.z < t0 - 0.001), await _ticks_until(func() -> bool: return _speed() > 3.95)])
	d.key(KEY_W, false)
	var z := p.global_position.z
	var stop := await _ticks_until(func() -> bool: return _speed() < 0.01)
	print("LAB input: W released -> stop in %d ticks, slid %.2f m" % [stop, z - p.global_position.z])
	await _place(Vector3.ZERO)
	d.key(KEY_SPACE, true)
	print("LAB input: Space -> off the ground %d ticks" % await _ticks_until(func() -> bool: return p.global_position.y > 0.01))
	d.key(KEY_SPACE, false)
	await d.wait(1.5)
	d.key(KEY_C, true)
	d.key(KEY_C, false)
	var y0 := cam.global_position.y
	print("LAB input: C -> eye moves after %d ticks, 90%% of the way down after %d ticks, crouched eye %.2f m" % [await _ticks_until(func() -> bool: return cam.global_position.y < y0 - 0.005),
		await _ticks_until(func() -> bool: return cam.global_position.y < 1.115), cam.global_position.y])
	await d.wait(1.0)
	d.key(KEY_C, true)
	d.key(KEY_C, false)
	await d.wait(1.0)

	# speeds
	for row: Array in [["walk", []], ["sprint", [KEY_SHIFT]]]:
		await _place(Vector3.ZERO)
		for k: Key in row[1]:
			d.key(k, true)
		d.key(KEY_W, true)
		await d.wait(1.5)
		print("LAB speed %s: %.2f m/s, fov %.1f" % [row[0], _speed(), cam.fov])
	d.release_all()
	await _place(Vector3.ZERO)
	d.key(KEY_SHIFT, true)
	d.key(KEY_W, true)
	var ran := await _ticks_until(func() -> bool: return d.tree.root != null and p.get("_winded") == true, 900)
	print("LAB sprint: stamina runs out after %.1f s" % (ran / 60.0))
	d.release_all()
	await d.wait(8.0)

	# head bob, one second of each gait
	for row: Array in [["walk", [KEY_W]], ["run", [KEY_W, KEY_SHIFT]], ["crouched", [KEY_W, KEY_CTRL]]]:
		await _place(Vector3.ZERO)
		for k: Key in row[1]:
			d.key(k, true)
		await d.wait(1.0)
		var lo := 99.0
		var hi := -99.0
		var big := 0.0
		var prev := head.position.y
		var dips := 0
		var down := false
		for i in 120:
			await physics_frame
			await process_frame
			var y := head.position.y
			lo = minf(lo, y)
			hi = maxf(hi, y)
			big = maxf(big, absf(y - prev))
			if y < prev - 0.00002:
				down = true
			elif down and y > prev + 0.00002:
				down = false
				dips += 1
			prev = y
		print("LAB bob %s: %.1f cm peak to peak, %.1f dips a second, biggest step %.1f mm/tick" % [row[0], (hi - lo) * 100.0, dips / 2.0, big * 1000.0])
		d.release_all()

	# landing dip from a 1 m and a 2 m drop
	for h: float in [1.0, 2.0]:
		await _place(Vector3(0, h, 0))
		p.global_position = Vector3(0, h, 0)
		await physics_frame
		var lowest := 99.0
		p.velocity = Vector3.ZERO
		p.set("_tick_body", p.global_position)
		p.set("_peak_y", h)
		p.set("_was_on_floor", false)
		for i in 90:
			await physics_frame
			await process_frame
			if p.is_on_floor():
				lowest = minf(lowest, head.position.y)
		print("LAB landing from %.0f m: camera dips %.1f cm" % [h, (1.7 - lowest) * 100.0])

	# lean
	await _place(Vector3.ZERO)
	var x0 := cam.global_position.x
	d.key(KEY_ALT, true)
	d.key(KEY_D, true)
	var first := await _ticks_until(func() -> bool: return cam.global_position.x > x0 + 0.005)
	var prevx := cam.global_position.x
	var biggest := 0.0
	for i in 60:
		await physics_frame
		await process_frame
		biggest = maxf(biggest, cam.global_position.x - prevx)
		prevx = cam.global_position.x
	print("LAB lean: starts after %d ticks, reach %.2f m sideways, roll %.1f deg, first tick moves %.1f cm, eye %.2f m, body moved %.2f m" % [first, cam.global_position.x - x0, rad_to_deg(head.rotation.z), maxf(biggest, 0.0) * 100.0, cam.global_position.y, p.global_position.x])
	d.release_all()
	# lean next to a wall: the camera must stay out of it
	_box(Vector3(10.9, 1.5, 0), Vector3(1, 3, 6))  # face at x = 10.4
	await _place(Vector3(10.0, 0, 0))
	d.key(KEY_ALT, true)
	d.key(KEY_D, true)
	await d.wait(1.0)
	print("LAB lean into a wall 0.4 m away: camera stops %.2f m short of it" % (10.4 - cam.global_position.x))
	d.release_all()

	# mouse
	await _place(Vector3.ZERO)
	var yaw0 := p.rotation.y
	p.look(Vector2(100, 0))
	var turn := absf(angle_difference(yaw0, p.rotation.y))
	print("LAB mouse: 100 counts turn %.2f deg at once (no smoothing, no acceleration); 360 deg = %.0f counts at sensitivity 1" % [rad_to_deg(turn), 360.0 / rad_to_deg(turn) * 100.0])
	p.look(Vector2(0, -100000))
	print("LAB mouse: pitch limit %.0f deg" % rad_to_deg(head.rotation.x))
	for row: Array in [["crouched", [KEY_CTRL]], ["running", [KEY_SHIFT, KEY_W]]]:
		await _place(Vector3.ZERO)
		for k: Key in row[1]:
			d.key(k, true)
		await d.wait(0.5)
		yaw0 = p.rotation.y
		p.look(Vector2(100, 0))
		print("LAB mouse %s: 100 counts = %.2f deg" % [row[0], rad_to_deg(absf(angle_difference(yaw0, p.rotation.y)))])
		d.release_all()
	for bag: Array in [["extension_cord"], ["scrap_radiator", "scrap_radiator"]]:
		log.shortcut("bag set to %s by script" % [bag])
		root.get_node("GameState").state["bag"] = bag
		await _place(Vector3.ZERO)
		d.key(KEY_W, true)
		await d.wait(1.0)
		yaw0 = p.rotation.y
		p.look(Vector2(100, 0))
		print("LAB bag %.1f kg: walk %.2f m/s, 100 counts = %.2f deg" % [root.get_node("GameState").bag_weight(), _speed(), rad_to_deg(absf(angle_difference(yaw0, p.rotation.y)))])
		d.release_all()
	log.shortcut("bag emptied and cuffs put on by script (taken off by call later)")
	root.get_node("GameState").state["bag"] = []
	p.get_node("Cuffs").put_on()
	await d.wait(1.0)
	d.key(KEY_W, true)
	await d.wait(1.0)
	yaw0 = p.rotation.y
	p.look(Vector2(100, 0))
	print("LAB cuffed: walk %.2f m/s, 100 counts = %.2f deg" % [_speed(), rad_to_deg(absf(angle_difference(yaw0, p.rotation.y)))])
	d.release_all()
	p.get_node("Cuffs").call("take_off") if p.get_node("Cuffs").has_method("take_off") else p.get_node("Cuffs").call("_on_opened")
	await d.wait(1.0)

	# sliding along a wall: speed left when walking into it at an angle
	_box(Vector3(0, 1.5, -41.0), Vector3(80, 3, 1))  # face at z = -40.5
	for deg: float in [10.0, 30.0, 45.0, 60.0, 80.0]:
		await _place(Vector3(0, 0, -39.6), -(90.0 - deg))   # deg = angle between the walk and the wall
		d.key(KEY_W, true)
		await d.wait(1.0)
		var a := p.global_position
		await d.wait(1.0)
		print("LAB wall at %.0f deg: %.2f m/s along it (free walk 4.00, pure geometry %.2f)" % [deg, a.distance_to(p.global_position), 4.0 * cos(deg_to_rad(deg))])
		d.release_all()

	# door frames: how far off the middle can you aim at a 0.9 m opening and still get through
	_box(Vector3(-20 - 1.45, 1.5, -10), Vector3(2, 3, 0.25))
	_box(Vector3(-20 + 1.45, 1.5, -10), Vector3(2, 3, 0.25))
	var through: Array = []
	for off: float in [0.0, 0.05, 0.1, 0.15, 0.2, 0.3]:
		await _place(Vector3(-20 + off, 0, -8))
		d.key(KEY_W, true)
		await d.wait(1.2)
		through.append("%.2f:%s" % [off, "yes" if p.global_position.z < -10.5 else "stops"])
		d.release_all()
	print("LAB door 0.9 m wide (body 0.70 m), walking straight at it off centre: %s" % ", ".join(through))

	# ledge protection while crouched
	_box(Vector3(30, 0.5, 0), Vector3(4, 1, 4))
	await _place(Vector3(30, 1.0, 0))
	d.key(KEY_CTRL, true)
	d.key(KEY_W, true)
	await d.wait(3.0)
	print("LAB edge: crouch-walking off a 1 m platform: feet at %.2f m (0 = fell, no edge protection)" % p.global_position.y)
	d.release_all()

	# low clearance: the lowest roof you can crouch-walk under
	var lowest_ok := 0.0
	for h: float in [1.0, 1.1, 1.15, 1.2, 1.25, 1.3]:
		var roof := _box(Vector3(-40, h + 0.1, -4), Vector3(3, 0.2, 3))
		await _place(Vector3(-40, 0, 0))
		d.key(KEY_CTRL, true)
		await d.wait(0.5)
		d.key(KEY_W, true)
		await d.wait(2.5)
		if p.global_position.z < -4.0 and lowest_ok == 0.0:
			lowest_ok = h
		d.release_all()
		roof.free()
		await d.wait(0.3)
	print("LAB clearance: crouch-walk fits under %.2f m and higher; standing needs %.2f m" % [lowest_ok, float(cfg["eyeHeight"]) + float(cfg["headroom"])])

	# E pressed just before the prompt is there
	var it: Area3D = (load("res://scripts/interactable.gd") as GDScript).new()
	it.call("add_box", Vector3(0.6, 0.6, 0.6))
	world.add_child(it)
	it.position = Vector3(50, 1.6, -1.5)
	var used := [0]
	it.connect("used", func() -> void: used[0] += 1)
	for early: int in [0, 2, 6]:
		await _place(Vector3(50, 0, 0), 90.0)
		used[0] = 0
		d.key(KEY_E, true)
		await d.tick(early)
		log.shortcut("player turned to the thing by setting rotation.y")
		p.rotation.y = 0.0
		await d.tick(10)
		d.key(KEY_E, false)
		print("LAB buffer: E pressed %d ticks before looking at the thing and held -> used %d times" % [early, used[0]])
	await _place(Vector3(50, 0, 0))
	await d.tick(3)
	var ray := 0.0
	for dist: float in [1.8, 2.0, 2.15, 2.25, 2.4]:
		log.shortcut("the test thing moved to %.2f m by script" % dist)
		it.position = Vector3(50, 1.7, -dist - 0.3)
		await d.tick(4)
		if p.aimed == it:
			ray = dist
	print("LAB reach: prompt up to %.2f m from the eye (data 2.2)" % ray)
	quit()
