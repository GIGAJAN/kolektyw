# Where the bike stands when a place loads (#1178 audit): its spot is fixed (data/plots/site.json), but the scrap cart is
# saved where it was left, and that may be the very same spot: the bike would load inside the cart. So if the two boxes
# overlap, the bike is stood further up the way it points (the path), the first free place in steps of park.stepM up to
# park.reachM, and the cart stays where it was saved. Numbers: data/bike.json BIKE.park. Called by plots_site.gd.
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")
const RaidVehicle := preload("res://scripts/raid_vehicle.gd")
const Cart := preload("res://scripts/scrap_cart.gd")

# `at`: the bike's spot (its +X ahead). `cart`: the saved cart ({"pos": [x, y, z], "yaw": radians}) or empty.
static func clear_of_cart(at: Transform3D, cart: Dictionary) -> Transform3D:
	var pos: Variant = cart.get("pos")
	if not (pos is Array and (pos as Array).size() == 3):
		return at
	var c: Dictionary = GameData.load_data("bike")["BIKE"]["park"]
	var gap := float(c["gapM"])
	var size := RaidVehicle.size("bike")
	# The cart from above: its box and the handle behind it (scrap_cart.gd: the nose is -z, the handle at +z).
	var yaw := float(cart.get("yaw", 0.0))
	var back := Cart.BOX_AT.z + Cart.BOX_SIZE.z * 0.5
	var front := Cart.BOX_AT.z - Cart.BOX_SIZE.z * 0.5
	var mid := Vector2(float(pos[0]), float(pos[2])) + Vector2(sin(yaw), cos(yaw)) * ((maxf(back, Cart.HANDLE_Z) + front) * 0.5)
	var cart_half := Vector2(Cart.BOX_SIZE.x * 0.5, (maxf(back, Cart.HANDLE_Z) - front) * 0.5) + Vector2(gap, gap)
	var ahead := Vector3(at.basis.x.x, 0.0, at.basis.x.z).normalized()
	var steps := int(float(c["reachM"]) / float(c["stepM"]))
	for i in steps + 1:
		var spot := at.origin + ahead * (i * float(c["stepM"]))
		# the bike from above: long along `ahead`
		if not _overlap(Vector2(spot.x, spot.z), Vector2(ahead.x, ahead.z), Vector2(size.x * 0.5, size.z * 0.5), mid, Vector2(sin(yaw), cos(yaw)), Vector2(cart_half.y, cart_half.x)):
			return Transform3D(at.basis, spot)
	return at

# Two rectangles seen from above: middle, the way its long side points, half sizes (along that, across). Separating axes.
static func _overlap(a: Vector2, a_way: Vector2, a_half: Vector2, b: Vector2, b_way: Vector2, b_half: Vector2) -> bool:
	for axis: Vector2 in [a_way, a_way.orthogonal(), b_way, b_way.orthogonal()]:
		var reach_a := absf(axis.dot(a_way)) * a_half.x + absf(axis.dot(a_way.orthogonal())) * a_half.y
		var reach_b := absf(axis.dot(b_way)) * b_half.x + absf(axis.dot(b_way.orthogonal())) * b_half.y
		if absf(axis.dot(b - a)) > reach_a + reach_b:
			return false
	return true
