# The movement course of the "classic | thief" video: the same keys from the same spots of the allotments by day for both
# profiles (the yard by the lean-to, sheds, fences); one stack of planks is added to have something 1.7 m high to climb.
extends "res://tools/reel_kit.gd"

const LABEL := {"classic": "RUCH CLASSIC (tak jak w grze)", "thief": "RUCH THIEF (do wyboru)"}

func _block(at: Vector3, size: Vector3, mat: String) -> void:
	var body := StaticBody3D.new()
	var shape := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = size
	shape.shape = box
	body.add_child(shape)
	var mesh := MeshInstance3D.new()
	var m := BoxMesh.new()
	m.size = size
	mesh.mesh = m
	mesh.material_override = load("res://materials/%s.tres" % mat)
	body.add_child(mesh)
	body.position = at
	place.add_child(body)

# A block on the ground: from z0 (near) to z1 (far), `h` high.
func _say(what: String) -> void:
	caption("%s\n%s" % [LABEL[profile], what])

# Stand on the ground at x, z looking `yaw` (0 = north, 90 = west).
func _at(x: float, z: float, yaw: float, pitch := 0.0) -> void:
	release_all()
	var q := PhysicsRayQueryParameters3D.create(Vector3(x, 1.0, z), Vector3(x, -1.0, z), 1, [player.get_rid()])
	var hit := player.get_world_3d().direct_space_state.intersect_ray(q)
	stand(Vector3(x, (hit["position"].y if not hit.is_empty() else 0.0) + 0.03, z), yaw, pitch)
	await wait(0.7)

func _climb_at(x: float, z: float, yaw: float, what: String) -> void:
	await _at(x, z, yaw, -5)
	_say(what)
	await wait(0.5)
	await hold([KEY_W], 0.9)
	await press(KEY_SPACE)
	await wait(1.4)
	await hold([KEY_W], 0.6)
	await wait(0.6)

func run(_id: String) -> bool:
	tree.root.get_node("GameState").state["minutes"] = 720.0
	tree.root.get_node("WorldClock").set_process(false)
	await load_place("plots")
	var spawn := player.global_position
	var yaw := player.rotation_degrees.y
	player.get_node("Head/Camera3D/Flashlight").light_energy = 0.0   # daylight; the hand keeps the torch
	_block(Vector3(12.0, 0.85, 6.0), Vector3(1.6, 1.7, 1.6), "wood_dark")   # a stack to climb and jump off
	await wait(0.5)
	cut_start()
	await _at(spawn.x, spawn.z, yaw, -5)
	_say("Ruszanie, stawanie i kroki w bok na podwórku")
	await hold([KEY_W], 0.8)
	await wait(0.6)
	key(KEY_W, true)
	for side: Array in [[KEY_A, 0.5], [KEY_D, 0.9], [KEY_A, 0.5]]:
		await hold([side[0]], side[1])
	key(KEY_W, false)
	await wait(0.6)
	_say("Sprint, hamowanie i szybki obrót")
	await hold([KEY_SHIFT, KEY_W], 0.9)
	await wait(1.0)
	await turn(yaw + 180.0, -3, 0.35)
	await hold([KEY_SHIFT, KEY_W], 0.9)
	await wait(1.0)
	await _climb_at(1.0, 3.0, 90, "Wspinanie na ok. 1 m")
	await _climb_at(4.0, 18.0, 180, "Wspinanie na ok. 1 m, drugie miejsce")
	await _at(12.0, 8.6, 0, 5)
	_say("Wspinanie na 1,7 m (stos desek), zeskok i lądowanie")
	await wait(0.6)
	await hold([KEY_W], 0.7)
	await press(KEY_SPACE)
	await wait(1.6)
	await turn(0, -18, 0.3)
	await hold([KEY_W], 0.7)
	await wait(1.0)
	await _at(spawn.x, spawn.z, yaw, -5)
	_say("Kucanie i skradanie przy wiacie")
	await press(KEY_C)
	await wait(0.6)
	await hold([KEY_W], 1.6)
	await press(KEY_C)
	await wait(0.8)
	await _at(-3.0, 10.2, 180, -12)
	_say("Wychylanie: w lewo, w prawo i nad przeszkodę")
	key(KEY_ALT, true)
	await hold([KEY_A], 1.0)
	await hold([KEY_D], 1.0)
	await hold([KEY_W], 1.0)
	key(KEY_ALT, false)
	await wait(0.5)
	await _at(-2.0 + 3.0, -2.0, 90, 0)
	_say("Przy ścianie ręce się cofają")
	await hold([KEY_W], 1.6)
	await turn(115, 0, 0.6)
	await turn(65, 0, 0.8)
	await wait(0.8)
	cut_end()
	return true
