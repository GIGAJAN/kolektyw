# Headless test of the home-made hitch between the folding bike and the scrap cart (#1184, scripts/bike_hitch_art.gd,
# bike_hitch_link.gd): the bracket with its upright is on the bike from the start and clear of the rear wheel, the
# mudguard and the reflector; hitched, the link's holed end is on the nail at the top of the upright and its other end
# on the cart's handle, on the stand and, in the saddle, with the drawbar folded 0, +-35 and +-70 degrees; the link is
# short, nearly level, keeps its length over that swing and stays out of the upright; unhitched, the link is gone and
# the bracket stays. Also the triangle budget and that the picture is a fresh bake.
#   godot --headless --path godot -s res://test/bike_hitch_test.gd --fixed-fps 60
# Prints the measured numbers and "BIKE HITCH OK" (exit 0) or "BIKE HITCH FAIL: <reason>" (exit 1).
extends SceneTree

const PlayerScene := preload("res://scenes/player.tscn")
const RideBike := preload("res://scripts/ride_bike.gd")
const Cart := preload("res://scripts/scrap_cart.gd")
const CartArt := preload("res://scripts/scrap_cart_art.gd")
const Bike := preload("res://scripts/folding_bike.gd")
const Art := preload("res://scripts/bike_hitch_art.gd")

const MAX_TRIANGLES := 420   # 350 was the aim; the upright and its brace took it to 379 (agreed ceiling 420)
const NEAR := 0.02          # metres an end may be off
const GRIP_HALF := 0.015    # the cart's grip is a 3 cm bar (scrap_cart_art.gd _handle)
const BAR_R := 0.016       # the link's pipe
const CLEAR := 0.01         # metres the upright and the link keep from the tyre, the mudguard and the reflector
const MAX_SLOPE_DEG := 15.0
const MAX_LENGTH_CHANGE := 0.03

var _lengths := []

var _world: Node3D
var _player: CharacterBody3D
var _bike: Node3D
var _cart: CharacterBody3D

func _initialize() -> void:
	DirAccess.remove_absolute("user://save.json")
	_run.call_deferred()

func _ticks(n: int) -> void:
	for i in n:
		await physics_frame

func _run() -> void:
	var why: String = await _check()
	print("BIKE HITCH OK" if why == "" else "BIKE HITCH FAIL: " + why)
	quit(0 if why == "" else 1)

func _check() -> String:
	var count := Art.triangles()
	print("triangles: bracket %d + link %d = %d (at most %d)" % [count["bracket"], count["link"], count["bracket"] + count["link"], MAX_TRIANGLES])
	if count["bracket"] + count["link"] > MAX_TRIANGLES:
		return "%d triangles, at most %d" % [count["bracket"] + count["link"], MAX_TRIANGLES]
	var why := _picture()
	if why != "":
		return why

	root.get_node("GameState").state["cart"] = {}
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
	_player.position = Vector3(0, 0.02, 4.4)
	_world.add_child(_player)
	_bike = RideBike.stand(_world, Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3.ZERO))
	_cart = Cart.placed("plots")
	_cart.position = Vector3(0, 0, 2.6)
	_world.add_child(_cart)
	await _ticks(20)

	var model := _bike.get("look") as Node3D
	var bracket := model.get_node_or_null("Look/Hitch") as MeshInstance3D
	var pin := model.get_node_or_null("Look/Hitch/Pin") as Node3D
	if bracket == null or bracket.mesh == null or pin == null:
		return "the standing bike has no bracket"
	if not root.find_children("HitchLink*", "", true, false).is_empty():
		return "a link before anything was hitched"
	# the nail stands on the line the cart turns about, or the link would have to stretch
	var hook := model.global_transform * Vector3(-float(_tow_data()["hitchBackM"]), 0.0, 0.0)
	var upright := model.global_transform * Art.PIN
	print("nail %.3f m from the tow's turning line (upright bike), %.3f m with the bike on its stand" % [
			Vector2(upright.x - hook.x, upright.z - hook.z).length(), Vector2(pin.global_position.x - hook.x, pin.global_position.z - hook.z).length()])
	if Vector2(upright.x - hook.x, upright.z - hook.z).length() > 0.005:
		return "the nail is not on the tow's turning line"

	if not _cart.grab(_player):
		return "could not take the cart"
	if not _bike.call("hitch", _cart, _player):
		return "could not hitch: %s" % _bike.get("last_note")
	var tow := _bike.get("tow") as RefCounted
	var link := tow.get("link") as MeshInstance3D
	if link == null or not link.is_inside_tree():
		return "hitched, but no link"
	why = _fixed(bracket)
	if why != "":
		return why
	# on its stand the bike leans, and the nail at the top of the upright with it: the bar slants to follow
	why = _ends("on the stand, straight", link, pin, bracket)
	if why != "":
		return why
	# in the saddle the bike stands upright, and this is where the cart swings
	if not _bike.call("mount", _player):
		return "could not get on"
	await _ticks(5)
	_lengths.clear()
	for deg: float in [0.0, 35.0, -35.0, 70.0, -70.0]:
		var bar := (_bike.call("ahead") as Vector3).rotated(Vector3.UP, deg_to_rad(deg))
		var pose: Array = tow.call("_pose", tow.call("hitch_point"), bar)
		_cart.global_position = pose[0]
		_cart.rotation.y = pose[1]
		why = _ends("in the saddle, folded %+.0f" % deg, link, pin, bracket)
		if why != "":
			return why
	print("link length over the swing: %.3f to %.3f m (may change %.2f)" % [_lengths.min(), _lengths.max(), MAX_LENGTH_CHANGE])
	if float(_lengths.max()) - float(_lengths.min()) > MAX_LENGTH_CHANGE:
		return "the link changes length by %.3f m over the swing" % (float(_lengths.max()) - float(_lengths.min()))
	var straight: Array = tow.call("_pose", tow.call("hitch_point"), _bike.call("ahead"))
	_cart.global_position = straight[0]
	_cart.rotation.y = straight[1]
	if not _bike.call("dismount") or not _bike.call("unhitch", _player):
		return "could not get off and unhitch: %s" % _bike.get("last_note")
	await _ticks(2)
	var left := root.find_children("HitchLink*", "", true, false)
	bracket = (_bike.get("look") as Node3D).get_node_or_null("Look/Hitch") as MeshInstance3D
	print("unhitched: %d link nodes left, bracket %s" % [left.size(), "on the bike" if bracket != null else "GONE"])
	if not left.is_empty() or is_instance_valid(link):
		return "the link is still there after unhitching"
	if bracket == null or not bracket.visible:
		return "the bracket went with the link"
	return ""

func _tow_data() -> Dictionary:
	return (load("res://scripts/bike_tow.gd") as GDScript).call("data")

# How far a point of the bike's mesh space is from the rear tyre, the mudguard over it and the reflector on its tail.
func _from_wheel(p: Vector3) -> float:
	var from_axle := Vector2(p.x - Bike.REAR.x, p.y - Bike.REAR.y).length()
	var wheel := Vector2(maxf(0.0, from_axle - (0.256 if p.y < 0.265 else 0.281)), maxf(0.0, absf(p.z) - 0.030)).length()
	var way := Vector3(cos(deg_to_rad(166.0)), sin(deg_to_rad(166.0)), 0.0)   # folding_bike.gd _reflector
	var rel := p - (Bike.REAR + way * 0.279)
	var along := rel.dot(way)
	var lens := Vector2(maxf(0.0, (rel - way * along).length() - 0.024), maxf(0.0, maxf(-along, along - 0.018))).length()
	return minf(wheel, lens)

# The upright and its brace (everything of the bracket above the U) against the wheel; and it is not plumb.
func _fixed(bracket: MeshInstance3D) -> String:
	var clear := INF
	var top := 0.0
	var v: PackedVector3Array = bracket.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]
	for i in v.size():
		top = maxf(top, v[i].y)
		var next := v[i - i % 3 + (i + 1) % 3]   # along every edge, not only at the corners: the upright is long
		for k in 24:
			var p := v[i].lerp(next, k / 24.0)
			if p.y > 0.24:
				clear = minf(clear, _from_wheel(p))
	print("upright: top %.3f m above the ground (the cart's grip is at %.2f), with its brace %.3f m clear of tyre, mudguard and reflector" % [top, CartArt.HANDLE.y, clear])
	if clear < CLEAR:
		return "the upright is %.3f m from the rear wheel" % clear
	if Art.PIN.y < 0.76 or Art.PIN.y > 0.80:
		return "the pin is at %.2f m, wanted 0.76 to 0.80" % Art.PIN.y
	return ""

# Both ends where they belong, the link nearly level, out of the wheel and out of the upright.
func _ends(what: String, link: MeshInstance3D, pin: Node3D, bracket: MeshInstance3D) -> String:
	link.call("pose")
	var ends: Array = link.call("ends")
	var at_pin := (ends[0] as Vector3).distance_to(pin.global_position)
	var to_cart := _cart.global_transform
	var axis := Geometry3D.get_closest_point_to_segment(ends[1], to_cart * (CartArt.HANDLE - Vector3(0.32, 0, 0)), to_cart * (CartArt.HANDLE + Vector3(0.32, 0, 0)))
	var gap := (ends[1] as Vector3).distance_to(axis) - GRIP_HALF - BAR_R
	# how far the holed end had to be moved from where a rigid link would have it, and the length that makes
	var rigid := (link.get_parent() as Node3D).global_transform * Art.EYE
	var run: Vector3 = (ends[0] as Vector3) - (ends[1] as Vector3)
	var flat := to_cart.basis.inverse() * run
	var reach := Vector2(flat.z, flat.y).length()   # across the handle: the part that pulls
	var slope := rad_to_deg(atan2(absf(flat.y), absf(flat.z)))
	_lengths.append(reach)
	var to_bike := (bracket.get_parent() as Node3D).global_transform.affine_inverse() * link.global_transform
	var clear := INF
	var in_post := 0
	for v: Vector3 in link.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		var p := to_bike * v
		clear = minf(clear, _from_wheel(p))
		if p.y < 0.774 and p.x > -0.7985 and absf(p.z) < 0.06:
			in_post += 1
	print("%s: holed end %.4f m from the nail, lashed end %.4f m off the grip's surface, slanted %.3f m, %.3f m from grip to nail (%.3f at rest), slope %.1f deg, %.3f m clear of the wheel, %d points in the upright" % [
			what, at_pin, gap, rigid.distance_to(pin.global_position), reach, Vector2(Art.EYE.z - Art.GRIP.z, Art.EYE.y - Art.GRIP.y).length(), slope, clear, in_post])
	if at_pin > NEAR:
		return "%s: the holed end is %.3f m from the nail" % [what, at_pin]
	if absf(gap) > NEAR:
		return "%s: the lashed end is %.3f m from the cart's handle" % [what, gap]
	if slope > MAX_SLOPE_DEG:
		return "%s: the link slopes %.1f degrees" % [what, slope]
	if clear < CLEAR:
		return "%s: the link is %.3f m from the rear wheel" % [what, clear]
	if in_post > 0:
		return "%s: the link goes through the upright" % what
	return ""

func _picture() -> String:
	for which: String in ["bracket", "link"]:
		for q: Vector2 in (Art._mesh(which) as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_TEX_UV]:
			if not Rect2(0, 0, 1, 1).grow(0.0001).has_point(q):
				return "a part of the %s lies outside the picture: %s" % [which, q]
	var fresh := Art.paint()
	var baked: Image = (load(Art.PICTURE) as Texture2D).get_image()
	baked.convert(Image.FORMAT_RGBA8)
	if baked.get_size() != fresh.get_size() or not baked.has_mipmaps():
		return "the picture has another size or no mipmaps"
	var a := fresh.get_data()
	var b := baked.get_data()
	for i in a.size():
		if absi(a[i] - b[i]) > 2:
			return "the picture is not a fresh bake: run tools/bake_bike_hitch.gd"
	return ""
