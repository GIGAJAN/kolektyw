# Rubbing the handcuffs through, seen (#955): your two fists hold the chain taut across the torn stump of sheet steel. The game is
# cuffs_rub.gd; everything here only follows its numbers:
#   time      once a beat the hands carry the chain across; while a stroke would count, the middle link sits in the worn groove (it
#             drops in, and the bare steel of the groove flashes)
#   stroke    a jerk to that side; a good one leaves one more bright cut on the stump, filings, and a deeper nick in the link
#   end       the link parts and the fists fly apart
extends "res://scripts/cuff_hands_view.gd"

var shift := 0.0          # metres the chain is off the middle now (x)
var in_groove := false
var nick := 0.0           # 0..1 how far the link is through
var cuts: MultiMesh
var filings: MultiMesh
var _falling: MultiMesh
var _scene: Node3D
var _groove: StandardMaterial3D
var _halves: Array[MeshInstance3D] = []
var _nick: MeshInstance3D
var _beat := -1
var _way := -1.0          # -1 = this beat the chain goes to the left
var _from := 0.0
var _lift := 0.0
var _pull := 0.0
var _miss := 0.0
var _shown := 0
var _burst := 9.0
var _last := []           # where the links were when it parted

func _init() -> void:
	super("RUB")

func build() -> void:
	_scene = Node3D.new()
	_scene.transform = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(float(cfg["lookDownDeg"]))), v3(cfg["groove"]))
	add_child(_scene)
	var post := Node3D.new()
	post.rotation.y = deg_to_rad(float(cfg["stumpYawDeg"]))
	_scene.add_child(post)
	thing(post, Steel.stump(), matte("stump"))
	_groove = matte("steel")
	_groove.emission_enabled = true
	_groove.emission = Palette.ALUMINIUM_LIGHT
	thing(post, Steel.groove(), _groove)
	var bare := matte("steel")
	var strokes := int((game.get("cfg") as Dictionary)["strokes"]) if game != null else 12
	cuts = many(post, Steel.fleck(Vector2(0.0026, 0.024)), bare, strokes)
	for i in strokes:   # side by side under the groove, on the side you see, no two alike
		var z := (i - (strokes - 1) * 0.5) * 0.0062 + _rng.randf_range(-0.0012, 0.0012)
		var lean := z * 7.0 + _rng.randf_range(-0.16, 0.16)
		cuts.set_instance_transform(i, Transform3D(Basis(Vector3.UP, PI * 0.5 * _seen_side()) * Basis(Vector3.BACK, lean * _seen_side()) * Basis.from_scale(Vector3(1.0, _rng.randf_range(0.7, 1.35), 1.0)),
			Vector3((Steel.PLATE + 0.0008) * _seen_side(), -0.0185 - _rng.randf_range(0.0, 0.005), z)))
	var grain := Steel.fleck(Vector2(0.0018, 0.0015), Vector2(30, 4))
	filings = many(post, grain, bare, strokes * int(cfg["filingsAStroke"]))
	for i in filings.instance_count:   # caught by the rust under the groove and on the torn edge beside it
		var spread := _rng.randfn(0.0, 0.016)
		var low := absf(_rng.randfn(0.0, 0.030))
		filings.set_instance_transform(i, Transform3D(Basis(Vector3.UP, PI * 0.5 * _seen_side()) * Basis(Vector3.BACK, _rng.randf() * TAU),
			Vector3((Steel.PLATE + 0.0010) * _seen_side(), -0.022 - low, spread * (1.0 + low * 12.0))))
	_falling = many(post, grain, bare, 10)
	left = cuffed_hand(_scene, "L", skin)
	right = cuffed_hand(_scene, "R", skin)
	links = many(_scene, Steel.link(), steel, Steel.LINKS - 1)
	for s in [-1, 1]:
		_halves.append(thing(_scene, Steel.link(s), steel))
	_nick = thing(_scene, Steel.nick(), bare)
	cuts.visible_instance_count = 0
	filings.visible_instance_count = 0

func _seen_side() -> float:
	return 1.0 if float(cfg["stumpYawDeg"]) < 0.0 else -1.0

func show_end() -> float:
	return float(cfg["showParted"])

## A stroke was made (cuffs_rub.gd): a jerk to that side, filings when it was a good one.
func stroke(side: int, good: bool) -> void:
	_pull = side
	if good:
		_burst = 0.0
	else:
		_miss = 1.0

func place(dt: float) -> void:
	var sway := float(cfg["swayM"])
	if ended == "" and is_instance_valid(game):
		var m: float = game.call("marker")
		var beat := int(floor(float(game.get("time")) / float(game.call("beat"))))
		if beat != _beat:
			_beat = beat
			_from = shift
			var last := int(game.get("last_side"))
			_way = -1.0 if last == 0 else -float(last)   # the way the next stroke has to go
		in_groove = game.call("on_beat")
		var win := float((game.get("cfg") as Dictionary)["windowSeconds"]) / float(game.call("beat")) * 0.5
		var s := (m - 0.5) * 2.0
		var flat := float(cfg["inGroove"])
		var k := s / (win * 2.0) * flat if absf(s) <= win * 2.0 else signf(s) * lerpf(flat, 1.0, (absf(s) - win * 2.0) / (1.0 - win * 2.0))
		shift = lerpf(_from, k * sway * _way, smoothstep(0.0, 0.2, m))
		var progress := int(game.get("progress"))
		nick = clampf(progress / float((game.get("cfg") as Dictionary)["strokes"]), 0.0, 1.0)
		cuts.visible_instance_count = mini(progress, cuts.instance_count)
		filings.visible_instance_count = mini(progress * int(cfg["filingsAStroke"]), filings.instance_count)
	else:
		in_groove = false
	_lift = lerpf(_lift, 0.0 if in_groove else float(cfg["liftM"]), 1.0 - exp(-dt * 45.0))
	_pull = move_toward(_pull, 0.0, dt * 6.0)
	_miss = move_toward(_miss, 0.0, dt * 5.0)
	_groove.emission_energy_multiplier = float(cfg["glint"]) if in_groove else 0.0
	_groove.albedo_color = Palette.TEXT_PAPER if in_groove else Palette.CONCRETE_DARK
	var x := shift + _pull * float(cfg["pullM"])
	var shake := Vector3(_rng.randf_range(-1, 1), _rng.randf_range(-1, 1), 0.0) * float(cfg["missShakeM"]) * _miss
	var apart := 0.0
	if ended == "opened":
		apart = 0.055 * smoothstep(0.0, 0.09, since) - 0.02 * smoothstep(0.1, 0.4, since)
	for side in ["left", "right"]:
		var n: Node3D = left if side == "left" else right
		var d: Dictionary = cfg[side]
		n.basis = turned(v3(d["fingers"]), v3(d["back"])) * Basis(Vector3.UP, x * 2.2)
		n.position = v3(d["at"]) + Vector3(x + apart * (-1.0 if side == "left" else 1.0), _lift * 0.8 - apart * 0.5, 0.0) + shake
	if ended == "opened":
		_part()
	else:
		_taut(x)
	_burst += dt
	for i in _falling.instance_count:
		var a := i * 2.4
		var p := Vector3(_seen_side() * (0.006 + 0.10 * _burst * (0.4 + 0.6 * absf(sin(a)))), 0.002 + 0.12 * _burst * absf(cos(a * 1.7)) - 1.6 * _burst * _burst, 0.05 * _burst * sin(a * 3.1))
		_falling.set_instance_transform(i, Transform3D(Basis(Vector3.UP, PI * 0.5 * _seen_side()) * Basis(Vector3.BACK, a + _burst * 20.0), p) if _burst < 0.5 else Transform3D(Basis.from_scale(Vector3.ZERO), Vector3.ZERO))

# The chain lies over the groove, pulled down at both sides by the bracelets.
func _taut(x: float) -> void:
	var a := eye_of(left, 1.0)
	var b := eye_of(right, -1.0)
	var top := Vector3(0.0, 0.0084 + _lift, 0.0)
	_last.clear()
	var mid := (Steel.LINKS - 1) / 2
	var n := 0
	for i in Steel.LINKS:
		var off := (i - mid) * Steel.PITCH
		var to := (a if off < 0.0 else b) - (top + Vector3(x, 0, 0))
		var at := top + Vector3(x, 0, 0) + to * absf(off) / (Steel.PITCH * Steel.LINKS * 0.5)
		var t := link_at(i, at, to if off > 0.0 else -to)
		if i == mid:
			t = Transform3D(Basis(Vector3.RIGHT, PI * 0.5), at)
			for h in _halves:
				h.transform = t
			_nick.transform = t * Transform3D(Basis.from_scale(Vector3(0.35 + nick, 0.75 + nick * 0.4, 0.75 + nick * 0.4)), Vector3(0.0, 0.0, 0.0058))
			_nick.visible = nick > 0.0
		else:
			links.set_instance_transform(n, t)
			n += 1
		_last.append(t)

# Each half swings down under its own bracelet.
func _part() -> void:
	_nick.visible = false
	var k := smoothstep(0.03, 0.26, since)
	var mid := (Steel.LINKS - 1) / 2
	var n := 0
	for i in Steel.LINKS:
		var parts := [[i, i < mid]] if i != mid else [[i, true], [i, false]]
		for p: Array in parts:
			var eye := eye_of(left if p[1] else right, 1.0 if p[1] else -1.0)
			var nth := i if p[1] else Steel.LINKS - 1 - i
			var swing := sin(since * 17.0 + nth * 0.4) * exp(-since * 4.0) * 0.012 * (nth + 1)
			var to := link_at(i, eye + Vector3(swing, -(nth + 0.6) * Steel.PITCH, 0.012), Vector3(1.0 if not p[1] else -1.0, 4.0, 0.0) if not p[1] else Vector3(1.0, -4.0, 0.0))
			var was: Transform3D = _last[i] if i < _last.size() else to
			var t := Transform3D(Basis(was.basis.get_rotation_quaternion().slerp(to.basis.get_rotation_quaternion(), k)), was.origin.lerp(to.origin, k))
			if i == mid:
				_halves[0 if p[1] else 1].transform = t
			else:
				links.set_instance_transform(n, t)
				n += 1
