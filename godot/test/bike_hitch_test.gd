# Headless test of the home-made hitch between the folding bike and the scrap cart (#1184, scripts/bike_hitch_art.gd,
# bike_hitch_link.gd): the bracket is on the bike from the start; hitched, the link's eye is on the bracket's nail and
# its other end on the cart's handle with the drawbar folded 0, +35, +70 and -70 degrees and with the rider in the
# saddle, and it stays clear of the rear wheel and mudguard; unhitched, the link is gone and the bracket stays.
# Also the triangle budget and that the picture is a fresh bake.
#   godot --headless --path godot -s res://test/bike_hitch_test.gd --fixed-fps 60
# Prints the measured numbers and "BIKE HITCH OK" (exit 0) or "BIKE HITCH FAIL: <reason>" (exit 1).
extends SceneTree

const PlayerScene := preload("res://scenes/player.tscn")
const RideBike := preload("res://scripts/ride_bike.gd")
const Cart := preload("res://scripts/scrap_cart.gd")
const CartArt := preload("res://scripts/scrap_cart_art.gd")
const Bike := preload("res://scripts/folding_bike.gd")
const Art := preload("res://scripts/bike_hitch_art.gd")

const MAX_TRIANGLES := 350
const NEAR := 0.02          # metres an end may be off
const GRIP_HALF := 0.015    # the cart's grip is a 3 cm bar (scrap_cart_art.gd _handle)
const BAR_R := 0.0105      # the link's pipe
const CLEAR := 0.012        # metres the link keeps from the tyre and the mudguard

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
	for deg: float in [0.0, 35.0, 70.0, -70.0]:
		var bar := (_bike.call("ahead") as Vector3).rotated(Vector3.UP, deg_to_rad(deg))
		var pose: Array = tow.call("_pose", tow.call("hitch_point"), bar)
		_cart.global_position = pose[0]
		_cart.rotation.y = pose[1]
		why = _ends("folded %+.0f" % deg, link, pin, bracket)
		if why != "":
			return why
	# in the saddle the bike stands upright: the nail moves a little, the link must go with it
	var straight: Array = tow.call("_pose", tow.call("hitch_point"), _bike.call("ahead"))
	_cart.global_position = straight[0]
	_cart.rotation.y = straight[1]
	if not _bike.call("mount", _player):
		return "could not get on"
	await _ticks(5)
	why = _ends("in the saddle", link, pin, bracket)
	if why != "":
		return why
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

# Both ends where they belong, and nothing of the link in the wheel.
func _ends(what: String, link: MeshInstance3D, pin: Node3D, bracket: MeshInstance3D) -> String:
	link.call("pose")
	var ends: Array = link.call("ends")
	var at_pin := (ends[0] as Vector3).distance_to(pin.global_position)
	var to_cart := _cart.global_transform
	var axis := Geometry3D.get_closest_point_to_segment(ends[1], to_cart * (CartArt.HANDLE - Vector3(0.32, 0, 0)), to_cart * (CartArt.HANDLE + Vector3(0.32, 0, 0)))
	var gap := (ends[1] as Vector3).distance_to(axis) - GRIP_HALF - BAR_R
	# how far the eye had to be moved from where the rigid link would have it: the slant, and the stretch it makes
	var rigid := (link.get_parent() as Node3D).global_transform * Art.EYE
	var long := (ends[0] as Vector3).distance_to(ends[1])
	var rest := Art.EYE.distance_to(Art.GRIP)
	# against the rear wheel, in the bike mesh's own space: tyre below the mudguard's end, mudguard above it
	var to_bike := (bracket.get_parent() as Node3D).global_transform.affine_inverse() * link.global_transform
	var clear := INF
	for v: Vector3 in link.mesh.surface_get_arrays(0)[Mesh.ARRAY_VERTEX]:
		var p := to_bike * v
		var from_axle := Vector2(p.x - Bike.REAR.x, p.y - Bike.REAR.y).length()
		var side := maxf(0.0, absf(p.z) - 0.030)
		clear = minf(clear, Vector2(maxf(0.0, from_axle - (0.256 if p.y < 0.265 else 0.281)), side).length())
	print("%s: eye %.4f m from the nail, lashed end %.4f m off the grip's surface (axis to axis %.4f), eye moved %.3f m, bar %.3f m long (%.3f at rest), %.3f m clear of the wheel" % [
			what, at_pin, gap, gap + GRIP_HALF + BAR_R, rigid.distance_to(pin.global_position), long, rest, clear])
	if at_pin > NEAR:
		return "%s: the eye is %.3f m from the nail" % [what, at_pin]
	if absf(gap) > NEAR:
		return "%s: the lashed end is %.3f m from the cart's handle" % [what, gap]
	if absf(long - rest) > 0.03:
		return "%s: the bar is stretched from %.3f to %.3f m" % [what, rest, long]
	if clear < CLEAR:
		return "%s: the link is %.3f m from the rear wheel" % [what, clear]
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
