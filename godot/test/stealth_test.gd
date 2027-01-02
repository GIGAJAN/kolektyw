# Headless test of the player's stealth numbers and the drunk's eye (#526).
#   godot --headless --path godot -s res://test/stealth_test.gd
# Prints "STEALTH OK" (exit 0) or "STEALTH FAIL: <reason>" (exit 1).
#  1. the pure functions (stealth_sense.gd): posture, torch, lamps, noise by floor, everything inside 0..1;
#  2. a small scene: a floor, a lamp hanging over it, a wall: the player node measures light that rises when closer, a wall shuts the lamp out,
#     a tagged floor changes the surface, the torch lights you up;
#  3. the eye draws without errors and looks different when open and when a slit; one redraw is timed;
#  4. the noise bar (#545): hidden standing, fades in crouched, shows a dog's tick and the little dog (idle / smell / hear / both).
extends SceneTree

const Sense := preload("res://scripts/stealth_sense.gd")
const GameData := preload("res://scripts/game_data.gd")
const PlayerScene := preload("res://scenes/player.tscn")
const TIMEOUT_MS := 60000

var _root: Node3D
var _player: CharacterBody3D
var _started_ms := 0

func _initialize() -> void:
	_started_ms = Time.get_ticks_msec()
	DirAccess.remove_absolute("user://save.json")
	var failed := _pure()
	if failed != "":
		return _fail(failed)
	_root = Node3D.new()
	root.add_child(_root)
	_box("Floor", Vector3(0, -0.5, 0), Vector3(60, 1, 60))
	_player = PlayerScene.instantiate() as CharacterBody3D
	_root.add_child(_player)
	_run()

func _fail(reason: String) -> void:
	print("STEALTH FAIL: %s" % reason)
	quit(1)

func _box(box_name: String, at: Vector3, size: Vector3) -> StaticBody3D:
	var b := StaticBody3D.new()
	b.name = box_name
	var c := CollisionShape3D.new()
	var s := BoxShape3D.new()
	s.size = size
	c.shape = s
	b.add_child(c)
	b.position = at
	_root.add_child(b)
	return b

func _ticks(n: int) -> void:
	for i in n:
		await process_frame

# ---- 1. pure functions ----
func _pure() -> String:
	var dark := Sense.light_level(false, [])
	var under_lamp := Sense.light_level(false, [{"distance": 5.5, "range": 9.0, "energy": 1.5}])
	var near_lamp := Sense.light_level(false, [{"distance": 2.0, "range": 9.0, "energy": 1.5}])
	var far_lamp := Sense.light_level(false, [{"distance": 8.0, "range": 9.0, "energy": 1.5}])
	var out_of_range := Sense.light_level(false, [{"distance": 9.5, "range": 9.0, "energy": 1.5}])
	if not (dark > 0.0 and dark < 0.15):
		return "the dark light level should be small but not zero: %.3f" % dark
	if not (far_lamp < under_lamp and under_lamp < near_lamp and far_lamp > dark):
		return "a lamp should light you more the closer you are: far %.3f, under %.3f, near %.3f, dark %.3f" % [far_lamp, under_lamp, near_lamp, dark]
	if absf(out_of_range - dark) > 0.0001:
		return "a lamp out of its range must not light you: %.3f vs %.3f" % [out_of_range, dark]
	var torch := Sense.light_level(true, [])
	if torch < 0.99:
		return "own torch should light you up fully: %.2f" % torch
	# Crouching in the dark, torch off, standing still-ish < standing in torch light.
	var hidden := Sense.visibility(dark, "crouch", 0.0)
	var lit_stand := Sense.visibility(torch, "stand", 0.5, {"torch_on": true})
	if not (hidden < lit_stand):
		return "hidden %.3f should be below lit %.3f" % [hidden, lit_stand]
	if not (Sense.visibility(dark, "crouch", 0.3) < Sense.visibility(dark, "stand", 0.3)):
		return "crouching should hide you"
	if not (Sense.visibility(dark, "prone", 0.3) < Sense.visibility(dark, "crouch", 0.3)):
		return "lying down should hide you more than crouching"
	if not (Sense.visibility(under_lamp, "stand", 0.0) < Sense.visibility(under_lamp, "stand", 0.5)):
		return "standing still should hide you a little"
	# A torch gives you away even crouched, but not shut in a wardrobe.
	if Sense.visibility(torch, "crouch", 0.0, {"torch_on": true}) < 0.99:
		return "a torch must give you away whatever your posture"
	if Sense.visibility(torch, "crouch", 0.0, {"torch_on": true, "hiding": true}) > 0.1:
		return "inside a locker the torch must not give you away"
	# Noise: running on metal > walking on grass; crouch is quieter than walk; still is silent.
	var run_metal := Sense.noise("stand", "run", "metal")
	var walk_grass := Sense.noise("stand", "walk", "grass")
	if not (run_metal > walk_grass):
		return "running on metal %.2f should be louder than walking on grass %.2f" % [run_metal, walk_grass]
	if absf(Sense.noise("stand", "walk", "grass") - 0.5 * 0.7) > 0.001:
		return "walk on grass should be 0.5 x 0.7, got %.3f" % Sense.noise("stand", "walk", "grass")
	if not (Sense.noise("crouch", "walk", "concrete") < Sense.noise("stand", "walk", "concrete")):
		return "a crouch walk should be quieter than a walk"
	if Sense.noise("stand", "still", "metal") != 0.0:
		return "standing still should be silent"
	if not (Sense.noise("stand", "walk", "concrete", {"load": 1.0}) > Sense.noise("stand", "walk", "concrete")):
		return "a full bag should be louder"
	if Sense.noise("stand", "still", "concrete", {"landing": true}) < 0.85:
		return "a landing should be loud"
	if not (Sense.noise("stand", 1.0, "concrete") > Sense.noise("stand", 0.5, "concrete")):
		return "a speed share of 1 (running) should be louder than 0.5 (walking)"
	if Sense.noise("stand", 0.0, "concrete") != 0.0:
		return "speed 0 should be silent"
	if Sense.noise("stand", "walk", "no_such_floor") != Sense.noise("stand", "walk", "concrete"):
		return "an unknown floor should count as concrete"
	# Everything stays inside 0..1 (a step on a loud floor: 0..step_cap, #1254) and level() inside 1..100, whatever we throw at it.
	for stance in ["stand", "crouch", "prone"]:
		for move in ["still", "walk", "run", "slow", "slide", "ladder", "vault", "ledge", 0.0, 0.4, 2.0]:
			for floor_name in ["concrete", "metal", "glass", "grass", "sand", "nothing"]:
				var n := Sense.noise(stance, move, floor_name, {"load": 3.0, "panting": 2.0, "landing": true, "bump": 5.0, "sky_noise": 4.0})
				if n < 0.0 or n > Sense.step_cap(floor_name):
					return "noise out of 0..%.2f: %s %s %s = %.2f" % [Sense.step_cap(floor_name), stance, str(move), floor_name, n]
		for lt in [-1.0, 0.0, 0.5, 1.0, 9.0]:
			for sp in [0.0, 0.5, 1.0, 5.0]:
				var v := Sense.visibility(lt, stance, sp, {"torch_on": true, "skyline": true, "covered": false})
				if v < 0.0 or v > 1.0:
					return "visibility out of 0..1: %s %.1f %.1f = %.2f" % [stance, lt, sp, v]
	var big := Sense.light_level(true, [{"distance": 0.0, "range": 9.0, "energy": 99.0}], {"moon": 9.0, "sky_light": 9.0})
	if big < 0.0 or big > 1.0:
		return "light out of 0..1: %.2f" % big
	if Sense.level(0.0) != 1 or Sense.level(1.0) != 100 or Sense.level(5.0) != 100 or Sense.level(0.5) != 50:
		return "level() should map 0..1 to 1..100"
	if Sense.beam_strength(0.0, 0.4, 5.0, 30.0) < 0.7 or Sense.beam_strength(0.5, 0.4, 5.0, 30.0) != 0.0:
		return "beam strength: strong on the axis, none outside the beam"
	print("pure: dark %.3f under lamp %.3f near lamp %.3f | hidden %.3f lit %.3f | run/metal %.2f walk/grass %.2f" % [dark, under_lamp, near_lamp, hidden, lit_stand, run_metal, walk_grass])
	return ""

# ---- 2 and 3: the player node and the eye ----
func _run() -> void:
	await _ticks(10)
	var st: Node = _player.get("stealth")
	if st == null:
		return _fail("the player has no stealth node")
	(_player.get("_flashlight") as SpotLight3D).visible = false
	_player.global_position = Vector3(0, 0.05, 0)
	await _ticks(40)
	var dark_vis: float = st.visibility
	var dark_light: float = st.light
	if st.lamps_near != 0 or dark_light > 0.15:
		return _fail("no lamp in the scene but light %.3f / %d lamps" % [dark_light, st.lamps_near])
	if st.noise != 0.0:
		return _fail("standing still should be silent, noise %.3f" % st.noise)
	# A cobra lamp: 5.5 m up, looking down, range 9, half angle 55, energy 1.5 (depot6_cobra_lamps.gd make_light).
	var lamp := SpotLight3D.new()
	lamp.rotation_degrees = Vector3(-90, 0, 0)
	lamp.position = Vector3(0, 5.5, 0)
	lamp.spot_range = 9.0
	lamp.spot_angle = 55.0
	lamp.light_energy = 1.5
	_root.add_child(lamp)
	await _ticks(40)
	var under: float = st.light
	if st.lamps_near != 1 or under < dark_light + 0.1:
		return _fail("under the lamp expected ~0.2 more light: dark %.3f, under %.3f, lamps %d" % [dark_light, under, st.lamps_near])
	_player.global_position = Vector3(5, 0.05, 0)
	await _ticks(40)
	var aside: float = st.light
	if not (aside > dark_light and aside < under):
		return _fail("5 m to the side should be dimmer than right under it but lit: %.3f vs %.3f (dark %.3f)" % [aside, under, dark_light])
	_player.global_position = Vector3(8.5, 0.05, 0)  # out of its cone / range
	await _ticks(40)
	if st.lamps_near != 0:
		return _fail("8.5 m to the side is outside the lamp's reach but it counted")
	# A wall between the lamp and you shuts the light out.
	_player.global_position = Vector3(0, 0.05, 0)
	await _ticks(40)
	var roof := _box("Roof", Vector3(0, 3.0, 0), Vector3(4, 0.2, 4))
	await _ticks(40)
	if st.lamps_near != 0 or st.light > dark_light + 0.01:
		return _fail("a roof over you should shut the lamp out: %d lamps, light %.3f" % [st.lamps_near, st.light])
	roof.queue_free()
	await _ticks(40)
	if st.lamps_near != 1:
		return _fail("the lamp should reach you again once the roof is gone")
	# The torch: lit up fully, whatever the posture.
	var torch_node := _player.get("_flashlight") as SpotLight3D
	torch_node.visible = true
	await _ticks(20)
	if st.visibility < 0.99:
		return _fail("torch on: visibility %.2f, should be 1" % st.visibility)
	torch_node.visible = false
	await _ticks(20)
	if st.visibility >= 0.99 or st.visibility <= 0.0:
		return _fail("torch off: visibility %.2f should be between 0 and 1" % st.visibility)
	var lit_vis: float = st.visibility
	# A floor tagged "metal" is louder than the plain one, a "grass" one quieter (running).
	_player.global_position = Vector3(20, 0.05, 20)
	_box("Plates", Vector3(20, -0.04, 20), Vector3(6, 0.12, 6)).set_meta("surface", "metal")
	await _ticks(30)
	_player.global_position = Vector3(20, 0.05, 20)
	await _ticks(40)
	if st.surface != "metal":
		return _fail("the tagged floor should read as metal, got %s" % st.surface)
	_player.global_position = Vector3(-20, 0.05, -20)
	_box("Lawn", Vector3(-20, -0.04, -20), Vector3(6, 0.12, 6)).set_meta("surface", "grass")
	await _ticks(30)
	_player.global_position = Vector3(-20, 0.05, -20)
	await _ticks(40)
	if st.surface != "grass":
		return _fail("the tagged floor should read as grass, got %s" % st.surface)
	# Running (held key) is louder than standing still.
	Input.action_press("move_forward")
	Input.action_press("sprint")
	await _ticks(60)
	var running_noise: float = st.noise
	Input.action_release("move_forward")
	Input.action_release("sprint")
	if running_noise < 0.4:
		return _fail("running should be loud, noise %.2f" % running_noise)
	# The eye.
	var eye: Node = _player.get_node_or_null("StealthEye")
	if eye == null:
		return _fail("no StealthEye on the player")
	await _ticks(30)
	var draw: RefCounted = eye.get("_draw")
	if draw == null or (draw.get("image") as Image).get_size() != Vector2i(128, 64):
		return _fail("the eye has no 128 x 64 image")
	var t0 := Time.get_ticks_usec()
	draw.call("draw", {"open": 0.12, "redness": 0.0, "pulse": 0.0, "pupil": 6.0, "rim_flash": 0.0, "seen": false, "blink": 0.0})
	var slit_ms := float(Time.get_ticks_usec() - t0) / 1000.0
	var slit_hash := hash((draw.get("image") as Image).get_data())
	var t1 := Time.get_ticks_usec()
	draw.call("draw", {"open": 0.95, "redness": 1.0, "pulse": 1.0, "pupil": 3.4, "rim_flash": 1.0, "seen": true, "blink": 0.0})
	var wide_ms := float(Time.get_ticks_usec() - t1) / 1000.0
	var wide_hash := hash((draw.get("image") as Image).get_data())
	if slit_hash == wide_hash:
		return _fail("a slit and a wide-open eye should look different")
	var wide_img := draw.get("image") as Image
	if wide_img.get_pixel(0, 0).r < 0.9:
		return _fail("the orange frame was not drawn: %s" % str(wide_img.get_pixel(0, 0)))
	# The eye itself: a pale eyeball a little left of the iris is much brighter than the black around it.
	if wide_img.get_pixel(40, 31).get_luminance() < 0.15 or wide_img.get_pixel(2, 2).get_luminance() > 0.05:
		return _fail("the eye was not drawn: eyeball %s, outside %s" % [str(wide_img.get_pixel(40, 31)), str(wide_img.get_pixel(2, 2))])
	var eye_open: float = eye.get("_open")
	if eye_open < 0.05 or eye_open > 1.0:
		return _fail("the eye's lid is out of range: %.2f" % eye_open)
	# The noise bar (#545): in the top-left corner, on while standing too; the eye is only there while crouched.
	var bar: Node = _player.get_node_or_null("NoiseBar")
	if bar == null:
		return _fail("no NoiseBar on the player")
	if (_player.collision_mask & 4) == 0 or (_player.collision_mask & 1) == 0:
		return _fail("the player's body should look at the world (layer 1) and at the dog (layer 3), mask %d" % _player.collision_mask)
	_player.set("_crouch_toggle", false)
	await _ticks(60)
	var eye_rect := eye.get("_rect") as TextureRect
	if st.stance != "stand" or float(bar.get("shown")) < 1.0 or not bar.get("_canvas").visible or bar.call("wants_dog"):
		return _fail("standing, the noise bar should be shown but ask no dog (stance %s, shown %.2f)" % [st.stance, float(bar.get("shown"))])
	if eye_rect.visible or float(eye.get("_fade")) != 0.0:
		return _fail("standing, the eye should be hidden (fade %.2f)" % float(eye.get("_fade")))
	var vbar: Node = _player.get_node_or_null("VisibilityBar")
	if vbar == null or not vbar.is_in_group("center_dot"):
		return _fail("no VisibilityBar (in group center_dot) on the player")
	var corner: Array = GameData.load_data("stealth")["NOISE_BAR"]["corner"]
	if float(corner[0]) > 40.0 or float(corner[1]) > 100.0:
		return _fail("the bars belong in the top-left corner, corner %s" % str(corner))
	vbar.set("guard_tick", 30.0)
	await _ticks(3)
	var vlvl := int(vbar.get("level"))
	if vlvl < 1 or vlvl > 100 or not vbar.get("_canvas").is_visible_in_tree():
		return _fail("the visibility bar should show 1..100 and be drawn (level %d)" % vlvl)
	var th_free := Sense.level(float(st.visibility))
	eye.call("set_tick", {"vis": 50.0, "noise": 60.0})
	await _ticks(3)
	if absf(float(vbar.get("guard_tick")) - 50.0) > 0.01 or bool(vbar.call("over_the_tick")) != (th_free >= 50):
		return _fail("the visibility bar should take the guard's tick 50 from the eye (tick %.1f)" % float(vbar.get("guard_tick")))
	eye.call("set_tick", {})
	_player.set("_crouch_toggle", true)
	await _ticks(2)
	if st.stance != "crouch":
		return _fail("the player should read as crouched, got %s" % st.stance)
	await _ticks(3)
	var eye_half := float(eye.get("_fade"))
	if eye_half <= 0.0 or eye_half >= 1.0 or not eye_rect.visible:
		return _fail("the eye should be fading in while crouching: %.2f" % eye_half)
	await _ticks(60)
	if float(eye.get("_fade")) < 1.0 or eye_rect.modulate.a <= 0.0 or eye_rect.modulate.a > 0.4:
		return _fail("crouched, the eye should be fully in but almost transparent (alpha %.2f)" % eye_rect.modulate.a)
	await _ticks(60)
	if float(bar.get("shown")) < 1.0 or not bar.get("_canvas").visible or not bar.call("wants_dog"):
		return _fail("crouched, the noise bar should be fully shown (shown %.2f)" % float(bar.get("shown")))
	if int(bar.get("level")) < 1 or int(bar.get("level")) > 100:
		return _fail("the number on the bar is out of 1..100: %d" % int(bar.get("level")))
	if bar.call("dog_state") != "none" or float(bar.get("dog_tick")) > 0.0:
		return _fail("no dog is near: no dog tick, no little dog (state %s)" % bar.call("dog_state"))
	bar.call("set_dog", 11, 9.0, {"noise": 40.0, "smell": false, "hear": false})
	if bar.call("dog_state") != "idle" or absf(float(bar.get("dog_tick")) - 40.0) > 0.01:
		return _fail("a dog 9 m away that finds nothing: tick 40 and an idle dog (state %s tick %.1f)" % [bar.call("dog_state"), float(bar.get("dog_tick"))])
	bar.call("set_dog", 12, 20.0, {"noise": 70.0, "smell": true, "hear": true})   # a second dog (#1284): the lowest threshold, any nose or ear
	if absf(float(bar.get("dog_tick")) - 40.0) > 0.01 or bar.call("dog_state") != "both":
		return _fail("the lowest threshold should stay and the other dog's nose and ears count, got %.1f %s" % [float(bar.get("dog_tick")), bar.call("dog_state")])
	bar.call("clear_dog", 12)
	bar.call("set_dog", 11, 9.0, {"noise": 40.0, "smell": true, "hear": false})
	if bar.call("dog_state") != "smell":
		return _fail("a dog with its nose on you should read smell (is %s)" % bar.call("dog_state"))
	bar.call("set_dog", 11, 9.0, {"noise": 40.0, "smell": false, "hear": true})
	if bar.call("dog_state") != "hear":
		return _fail("a dog that hears you should read hear (is %s)" % bar.call("dog_state"))
	bar.call("set_dog", 11, 9.0, {"noise": 101.0, "smell": true, "hear": true})
	if bar.call("dog_state") != "both" or float(bar.get("dog_tick")) > 0.0:
		return _fail("smell and hear = both; a dog out of earshot has no tick (state %s tick %.1f)" % [bar.call("dog_state"), float(bar.get("dog_tick"))])
	bar.call("clear_dog", 11)
	bar.call("clear_dog", 12)
	if bar.call("dog_state") != "none":
		return _fail("with no dog left the little dog should go (is %s)" % bar.call("dog_state"))
	bar.call("set_dog", 13, 5.0, {"noise": 25.0, "smell": false, "hear": false})
	await create_timer(0.8).timeout   # game time: nobody keeps telling it: the dog is forgotten after dogStale
	if bar.call("dog_state") != "none":
		return _fail("a dog that stops telling the bar should be forgotten (is %s)" % bar.call("dog_state"))
	_player.set("_crouch_toggle", false)
	await _ticks(60)
	if eye_rect.visible or float(bar.get("shown")) < 1.0:
		return _fail("standing up, the eye should fade away and the noise bar stay (eye %s, bar %.2f)" % [eye_rect.visible, float(bar.get("shown"))])
	print("scene: dark vis %.3f | light dark %.3f under %.3f aside %.3f | lit vis %.3f | running noise %.2f | eye draw %.1f ms (slit) %.1f ms (wide)" % [dark_vis, dark_light, under, aside, lit_vis, running_noise, slit_ms, wide_ms])
	print("STEALTH OK")
	quit(0)

func _process(_delta: float) -> bool:
	if Time.get_ticks_msec() - _started_ms > TIMEOUT_MS:
		_fail("timeout")
	return false
