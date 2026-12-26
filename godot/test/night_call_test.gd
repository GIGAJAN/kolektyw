# Headless test of the night call (#1133, night_call.gd, night_call_sound.gd): the window and the night's number, who gets a
# call and when, the bell and the answered handset on the real cellar phone, a guest's memory, the generated sounds.
#   godot --headless --path godot -s res://test/night_call_test.gd [-- <folder to export the sounds as wav>]
# Prints "NIGHT CALL OK" (exit 0) or "NIGHT CALL FAIL: <reason>" (exit 1).
extends SceneTree

const NightCall := preload("res://scripts/night_call.gd")
const Sound := preload("res://scripts/night_call_sound.gd")

var _frames := 0
var _place: Node
var _gs: Node

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	var places := root.get_node_or_null("Places")
	if places != null:
		places.autostart = false
		places.current = "cellar"
	_gs = root.get_node("GameState")
	_gs.reset_state()
	_place = (load("res://scenes/places/cellar.tscn") as PackedScene).instantiate()
	root.add_child(_place)
	current_scene = _place

func _process(_delta: float) -> bool:
	_frames += 1
	if _frames == 3:
		_run()
	return false

func _run() -> void:
	var why := _rules()
	if why == "":
		why = await _phone_rings()
	if why == "":
		why = await _at_home()
	if why == "":
		why = _sounds()
	if why == "":
		print("NIGHT CALL OK")
		quit(0)
	else:
		print("NIGHT CALL FAIL: ", why)
		quit(1)

func _rules() -> String:
	var c: Dictionary = load("res://scripts/game_data.gd").load_data("phone")["NIGHT"]
	for t: Array in [[3, 1379, -1], [3, 1380, 3], [3, 1439, 3], [4, 0, 3], [4, 269, 3], [4, 270, -1], [4, 720, -1]]:
		if NightCall.night_of(t[0], t[1], c) != t[2]:
			return "night_of(day %d, %d min) = %d, expected %d" % [t[0], t[1], NightCall.night_of(t[0], t[1], c), t[2]]
	var dice := RandomNumberGenerator.new()
	dice.seed = 1
	for i in 200:  # the first call is certain, alone
		if not NightCall.decide({}, 1, false, dice, 0.0):
			return "the first night alone had no call"
		if NightCall.decide({}, 1, true, dice, 0.0):
			return "in company the first call was certain"
	var mem := {}
	var calls := 0
	var free := 0   # nights that could have had one
	var last := -10
	for night in range(1, 40001):
		if night != last + 1:
			free += 1
		var yes := NightCall.decide(mem, night, false, dice, 0.35)
		if NightCall.decide(mem, night, false, dice, 0.35) != yes:
			return "a second look at night %d rolled again" % night
		if yes:
			if night == last + 1:
				return "calls two nights running (%d)" % night
			last = night
			mem["rang"] = night  # it rang
			calls += 1
			if NightCall.decide(mem, night, false, dice, 0.35):
				return "a second call in the same night"
	var share := float(calls) / free
	print("chance: %d calls in %d nights that could have one = %.3f (%.3f of all nights)" % [calls, free, share, calls / 40000.0])
	if absf(share - 0.35) > 0.01:
		return "chance is %.3f" % share
	mem = {}
	if not NightCall.decide(mem, 1, false, dice, 0.0) or not NightCall.decide(mem, 1, false, dice, 0.0) or not NightCall.decide(mem, 2, false, dice, 0.0):
		return "a first call that never rang is no longer due"
	var was := ""
	for i in 50:
		var v := NightCall.next_variant(was, dice)
		if v == was or not Sound.VARIANTS.has(v):
			return "variant %s after %s" % [v, was]
		was = v
	if not Sound.VARIANTS.has(NightCall.next_variant("cellar", dice)):  # a save from before "home"
		return "an old save with last = cellar gets no variant"
	return ""

func _phone_rings() -> String:
	var phone := _place.find_child("Phone", true, false)
	var night: Node = phone.night
	var view: Node = phone.view
	var it: Interactable = null
	for c in phone.get_children():
		if c is Interactable:
			it = c
	night.cfg["waitSeconds"] = [0.05, 0.05]
	night.cfg["ringEverySeconds"] = 0.05
	_gs.state["day"] = 3
	_gs.state["minutes"] = 1200.0
	await _wait(0.3)
	if night.ringing or not _gs.state["nightCall"].is_empty():
		return "it rang or rolled before 23:00"
	_gs.state["minutes"] = 1390.0
	_gs.state["policeDue"] = true
	await _wait(0.3)
	if night.ringing:
		return "it rang while the raid was due"
	paused = true
	_gs.state["policeDue"] = false
	await _wait(0.3)
	if night.ringing:
		return "it rang while the game was paused"
	paused = false
	night.force_variant = "rails"
	if not await _until(func() -> bool: return night.ringing):
		return "it never rang (blocked=%s near=%s)" % [night.blocked(), night._near()]
	if it.prompt_text != "Odbierz" or int(_gs.state["nightCall"]["rang"]) != 3:
		return "ringing: prompt %s, memory %s" % [it.prompt_text, _gs.state["nightCall"]]
	await _until(func() -> bool: return night.rings >= 1)
	print("first ring %.1f dB (bus %s)" % [night.bell.volume_db, night.bell.bus])
	var soft: float = night.bell.volume_db
	if not await _until(func() -> bool: return night.rings >= 3) or night.bell.volume_db - soft < 6.0:
		return "the bell does not grow (%.1f -> %.1f dB)" % [soft, night.bell.volume_db]
	if not await _until(func() -> bool: return not night.ringing) or night.rings != 8 or it.prompt_text != "Zadzwoń":
		return "unanswered: rings %d, prompt %s" % [night.rings, it.prompt_text]
	await _wait(0.3)
	if night.ringing:
		return "it rang twice in one night"
	# the next call, answered
	_gs.state["day"] = 6
	night.memory()["rang"] = 3
	night.cfg["chance"] = 1.0
	night.cfg["ringEverySeconds"] = 4.0
	night.force_variant = "home"
	if not await _until(func() -> bool: return night.ringing):
		return "no second call"
	it.used.emit()
	if night.ringing or not night.listening or not view.listening or not paused or it.prompt_text != "Zadzwoń":
		return "answering: ringing %s, listening %s, paused %s" % [night.ringing, night.listening, paused]
	if night.line.stream == null or night.line.process_mode != Node.PROCESS_MODE_ALWAYS or night.memory()["last"] != "home":
		return "no sound on the line"
	if not await _until(func() -> bool: return view.screen.k >= 1.0 and not view.screen.is_moving()) or view._hand < 1.0:
		return "the view or the handset did not come up"
	for code: int in [KEY_1, KEY_5, KEY_KP_2, KEY_S, KEY_W, KEY_E, KEY_ENTER]:
		_key(code)
	view._picked("scrapyard")
	await process_frame
	if view.ringing != -1 or not view.listening or phone.scrapyard.is_open or view._controls().size() == 0:
		return "a key or the card did something while listening"
	_key(KEY_ESCAPE)
	if night.listening or night.line.stream != null or view.listening:
		return "Esc did not hang up"
	if not await _until(func() -> bool: return not view.is_open()) or paused:
		return "Esc did not give control back"
	it.used.emit()
	await process_frame
	_key(KEY_5)
	if view.listening or view.ringing != 4:
		return "dialling does not work after the night call"
	view.hang_up(true)
	# a guest keeps it to himself
	_gs.state["nightCall"] = {"rang": 2}
	_gs.net_guest = true
	night.force_variant = ""
	_gs.state["day"] = 9
	if not await _until(func() -> bool: return night.ringing):
		return "a guest got no call"
	night.stop_ring()
	_gs.net_guest = false
	if _gs.state["nightCall"] != {"rang": 2} or int(NightCall._guest_memory.get("rang", 0)) != 9:
		return "a guest touched the save key: %s" % [_gs.state["nightCall"]]
	# slept past it while it rang
	_gs.state["day"] = 20
	if not await _until(func() -> bool: return night.ringing):
		return "no call to sleep through"
	_gs.state["minutes"] = 500.0
	if not await _until(func() -> bool: return not night.ringing):
		return "it goes on ringing in the morning"
	# the save keeps it, an old save without the key loads
	_gs.state["nightCall"] = {"rang": 7, "rolled": 7, "last": "cellar"}
	_gs.save_game()
	_gs.reset_state()
	if not _gs.load_game() or int(_gs.state["nightCall"]["rang"]) != 7:
		return "the save lost the memory"
	var old: Dictionary = _gs.state.duplicate(true)
	old.erase("nightCall")
	_gs.write_save(old)
	if not _gs.load_game() or _gs.state["nightCall"] != {}:
		return "an old save did not load clean"
	return ""

# Where the player really lives (#836): the telephone in the hut on the allotments, from where you wake up.
func _at_home() -> String:
	_place.queue_free()
	await process_frame
	_gs.reset_state()
	root.get_node("Places").current = "plots"
	_place = (load("res://scenes/places/plots.tscn") as PackedScene).instantiate()
	root.add_child(_place)
	current_scene = _place
	await _wait(0.5)
	var phone := _place.find_child("Phone", true, false)
	var night: Node = phone.night
	var site := phone.get_parent()
	if site.get_node_or_null("Bed") == null or site.get_node_or_null("PoliceRaid") == null:
		return "on the allotments the bed or the militia is not where night_call.gd looks"
	var player := site.get_node("Player") as Node3D
	print("allotments: %.1f m from where you wake to the telephone" % player.global_position.distance_to(night.bell.global_position))
	night.cfg["waitSeconds"] = [0.05, 0.05]
	_gs.state["minutes"] = 1390.0
	if not await _until(func() -> bool: return night.ringing):
		return "no call on the allotments (blocked=%s near=%s)" % [night.blocked(), night._near()]
	night.stop_ring()
	_gs.state["day"] = int(_gs.state["day"]) + 2
	night.cfg["chance"] = 1.0
	player.global_position += Vector3(-40, 0, 0)
	await _wait(0.5)
	if night.ringing:
		return "it rang with you across the garden"
	return ""

func _sounds() -> String:
	var out_dir := OS.get_cmdline_user_args()[0] if not OS.get_cmdline_user_args().is_empty() else ""
	var began := Time.get_ticks_msec()
	var from := Sound.clips()
	print("source clips read in %d ms (main thread)" % (Time.get_ticks_msec() - began))
	for k: String in from:
		if _peak(from[k]) < 0.01:
			return "source clip %s is silent" % k
	var all := {"bell": null, "rails": null, "home": null, "dead": Sound.dead_line()}
	for name_: String in ["bell", "rails", "home", "dead"]:
		var at := Time.get_ticks_msec()
		var w: AudioStreamWAV = all[name_] if name_ == "dead" else (Sound.bell() if name_ == "bell" else Sound.handset(name_, from))
		var ms := Time.get_ticks_msec() - at
		var n := w.data.size() / 2
		var peak := 0.0
		var sum := 0.0
		for i in n:
			var v := absf(w.data.decode_s16(i * 2) / 32768.0)
			peak = maxf(peak, v)
			sum += v * v
		var rms := sqrt(sum / n)
		print("%s: %.1f s, peak %.2f, RMS %.3f, made in %d ms" % [name_, float(n) / w.mix_rate, peak, rms, ms])
		if peak > 0.785 or peak < 0.05 or rms < 0.004:
			return "%s is silent or clipped (peak %.2f, RMS %.3f)" % [name_, peak, rms]
		if name_ == "rails" or name_ == "home":
			var why := _plastic(w, name_)
			if why != "":
				return why
		if name_ == "home":
			var why := _walk_up(w)
			if why != "":
				return why
		if out_dir != "":
			w.save_to_wav(out_dir.path_join(name_ + ".wav"))
			if name_ == "rails" or name_ == "home":  # as heard: with what follows the click
				var both: AudioStreamWAV = w.duplicate()
				both.data = w.data + Sound.dead_line().data.slice(0, 4 * Sound.RATE)
				both.save_to_wav(out_dir.path_join(name_ + "_plastik.wav"))
	return _cup()

# "home": the steps grow and stand above the wind, then stop; a few seconds of wind; the click.
func _walk_up(w: AudioStreamWAV) -> String:
	var steps: Array = []
	for n in Sound.STEPS:
		var at: float = Sound.STEPS_FROM + n * Sound.STEP_GAP
		steps.append(_rms(w, at - 0.06, at + 0.2))
	var last: float = Sound.STEPS_FROM + (Sound.STEPS - 1) * Sound.STEP_GAP
	var after := _rms(w, last + 0.5, Sound.SECONDS - 0.3)
	var click := _rms(w, Sound.SECONDS - 0.251, Sound.SECONDS - 0.238)
	print("home: steps RMS %s, wind after %.3f for %.1f s, click %.3f" % [steps.map(func(v: float) -> String: return "%.3f" % v), after, Sound.SECONDS - 0.25 - last - 0.3, click])
	for n in range(1, steps.size()):
		if steps[n] < steps[n - 1] * 0.95:
			return "step %d is quieter than the one before" % n
	if steps[-1] < 4.0 * after or steps[-1] < 2.2 * steps[0]:
		return "the steps do not come up out of the wind"
	if after < 0.003 or click < 3.0 * after:
		return "no wind after the steps, or no click"
	return ""

# The handset goes through the telephone: its energy is in the narrow band, and it does not start with a bang.
func _plastic(w: AudioStreamWAV, name_: String) -> String:
	var size := 4096
	var power := PackedFloat64Array()
	power.resize(size / 2)
	for start in range(0, w.data.size() / 2 - size, size):
		var re := PackedFloat64Array()
		re.resize(size)
		var im := re.duplicate()
		for i in size:
			re[i] = w.data.decode_s16((start + i) * 2) / 32768.0 * (0.5 - 0.5 * cos(TAU * i / size))
		_fft(re, im)
		for i in size / 2:
			power[i] += re[i] * re[i] + im[i] * im[i]
	var total := 0.0
	var inside := 0.0
	for i in size / 2:
		var f := float(i) * w.mix_rate / size
		total += power[i]
		if f >= 300.0 and f <= 3200.0:
			inside += power[i]
	var onset := _rms(w, 0.0, 0.05)
	print("%s: %.1f %% of the energy in 300-3200 Hz, first 50 ms RMS %.3f" % [name_, 100.0 * inside / total, onset])
	if inside / total < 0.94:
		return "%s is not in the telephone's band" % name_
	return "" if onset < 0.03 else "%s starts loud" % name_

# The three resonances of the plastic cup, found in what it does to a single click.
func _cup() -> String:
	var hit := PackedFloat32Array()
	hit.resize(4096)
	hit[0] = 1.0
	Sound._shell(hit)
	var gain := func(f: float) -> float:
		var sum := Vector2.ZERO
		for i in hit.size():
			sum += Vector2.from_angle(-TAU * f * i / Sound.RATE) * hit[i]
		return sum.length()
	for r: Array in Sound.SHELL:
		var best := 0.0
		var top := 0.0
		for f in range(int(r[0] * 0.8), int(r[0] * 1.2), 10):
			var g: float = gain.call(float(f))
			if g > top:
				top = g
				best = f
		print("cup resonance %d Hz: peak at %d Hz, %+.1f dB" % [r[0], best, linear_to_db(top)])
		if absf(best / r[0] - 1.0) > 0.1:
			return "no resonance at %d Hz" % r[0]
	return ""

func _fft(re: PackedFloat64Array, im: PackedFloat64Array) -> void:
	var n := re.size()
	var j := 0
	for i in range(1, n):
		var bit := n >> 1
		while j & bit:
			j ^= bit
			bit >>= 1
		j |= bit
		if i < j:
			var t := re[i]
			re[i] = re[j]
			re[j] = t
	var length := 2
	while length <= n:
		for k in length / 2:
			var c := cos(-TAU * k / length)
			var d := sin(-TAU * k / length)
			for i in range(k, n, length):
				var h := i + length / 2
				var x := re[h] * c - im[h] * d
				var y := re[h] * d + im[h] * c
				re[h] = re[i] - x
				im[h] = im[i] - y
				re[i] += x
				im[i] += y
		length <<= 1

func _rms(w: AudioStreamWAV, from: float, to: float) -> float:
	var sum := 0.0
	var a := int(from * w.mix_rate)
	var b := int(to * w.mix_rate)
	for i in range(a, b):
		var v := w.data.decode_s16(i * 2) / 32768.0
		sum += v * v
	return sqrt(sum / (b - a))

func _peak(a: PackedFloat32Array) -> float:
	var top := 0.0
	for v in a:
		top = maxf(top, absf(v))
	return top

func _wait(seconds: float) -> void:
	var stop := Time.get_ticks_msec() + int(seconds * 1000)
	while Time.get_ticks_msec() < stop:
		await process_frame

func _until(done: Callable) -> bool:
	var stop := Time.get_ticks_msec() + 8000
	while not done.call():
		if Time.get_ticks_msec() > stop:
			return false
		await process_frame
	return true

func _key(code: int) -> void:
	var e := InputEventKey.new()
	e.physical_keycode = code as Key
	e.keycode = code as Key
	e.pressed = true
	root.push_input(e)
