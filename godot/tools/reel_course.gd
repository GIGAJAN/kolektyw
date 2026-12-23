# The movement course of the "before and after" video: the same keys at the same places for both profiles, on an empty
# strip of the allotments by day, with a few blocks of the game's own materials to jump, climb, duck and peek over.
extends "res://tools/reel_kit.gd"

const X := -50.0
const LABEL := {"classic": "PROFIL CLASSIC (tak jak dziś)", "thief": "PROFIL THIEF (nowy)"}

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
func _slab(z0: float, z1: float, h: float, mat: String, x := X, w := 3.0) -> void:
	_block(Vector3(x, h * 0.5, (z0 + z1) * 0.5), Vector3(w, h, z0 - z1), mat)

func _say(what: String) -> void:
	caption("%s\n%s" % [LABEL[profile], what])

func run(_id: String) -> bool:
	tree.root.get_node("GameState").state["minutes"] = 720.0
	tree.root.get_node("WorldClock").set_process(false)
	await load_place("plots", Vector3(X, 0.05, 8.0))
	place.get_node("DarkEdge").visible = false   # the strip runs into the forest wall: it would hide the course
	player.get_node("Head/Camera3D/Flashlight").light_energy = 0.0   # daylight; the hand keeps the torch
	for z: float in [-2.0, -5.5, -9.0]:
		_block(Vector3(X + (-0.9 if int(-z) % 2 == 0 else 0.9), 0.6, z), Vector3(0.25, 1.2, 0.25), "wood")
	_slab(-19.0, -23.0, 0.35, "concrete")        # the two sides of the gap
	_slab(-24.6, -27.5, 0.35, "concrete")
	_slab(-30.0, -31.2, 0.4, "brick")            # a kerb
	_slab(-34.0, -36.0, 1.0, "brick")
	_slab(-39.5, -42.0, 1.8, "concrete_dark")
	_block(Vector3(X, 1.55, -46.0), Vector3(3.0, 0.5, 0.7), "rust")     # duck under: 1.3 m
	for side: float in [-1.6, 1.6]:
		_block(Vector3(X + side, 0.9, -46.0), Vector3(0.2, 1.8, 0.2), "rust")
	_block(Vector3(X + 1.0, 1.2, -51.0), Vector3(2.0, 2.4, 0.3), "brick")   # a corner to peek round
	_block(Vector3(X - 2.0, 0.6, -51.0), Vector3(1.2, 1.2, 0.5), "wood_dark")   # a crate to peek over
	await wait(1.0)
	cut_start()
	_say("Ruszanie i stawanie")
	await wait(0.8)
	await hold([KEY_W], 1.0)
	await wait(0.7)
	await hold([KEY_W], 0.35)
	await wait(0.6)
	_say("Slalom: chód i kroki w bok")
	key(KEY_W, true)
	for s: Array in [[KEY_D, 0.45], [KEY_A, 0.9], [KEY_D, 0.9], [KEY_A, 0.45]]:
		await hold([s[0]], s[1])
	key(KEY_W, false)
	await wait(0.4)
	_say("Sprint i hamowanie")
	await walk_z([KEY_SHIFT, KEY_W], -15.5)
	await wait(1.2)
	_say("Skok przez przerwę")
	await turn(0, -12, 0.3)
	key(KEY_SHIFT, true)
	await walk_z([KEY_W], -22.4)
	key(KEY_W, true)
	await press(KEY_SPACE)
	await wait(0.6)
	release_all()
	await wait(0.6)
	_say("Krawężnik: wchodzisz bez skoku")
	await walk_z([KEY_W], -32.5)
	await wait(0.5)
	_say("Wspinanie na 1 m")
	await turn(0, 0, 0.2)
	await hold([KEY_W], 0.6)
	await press(KEY_SPACE)
	await wait(1.2)
	await walk_z([KEY_W], -37.5)
	await wait(0.6)
	_say("Wspinanie na 1,8 m")
	await turn(0, 8, 0.3)
	await walk_z([KEY_W], -39.05, 3.0)
	await hold([KEY_W], 0.3)
	await press(KEY_SPACE)
	await wait(1.4)
	_say("Zeskok i lądowanie")
	await turn(0, -8, 0.3)
	await walk_z([KEY_W], -43.2)
	await wait(1.0)
	_say("Kucanie i skradanie pod belką")
	await turn(0, -5, 0.2)
	await press(KEY_C)
	await walk_z([KEY_W], -47.5)
	await press(KEY_C)
	await wait(0.7)
	_say("Wychylanie zza rogu: lewo, prawo")
	await turn(0, 0, 0.2)
	await walk_to(Vector3(X + 0.35, 0, -49.7), 0.15, 4.0)
	await turn(0, 0, 0.3)
	key(KEY_ALT, true)
	await hold([KEY_A], 1.3)
	await wait(0.5)
	await hold([KEY_D], 1.0)
	key(KEY_ALT, false)
	await wait(0.4)
	_say("Wychylanie nad skrzynią")
	await walk_to(Vector3(X - 2.0, 0, -49.8), 0.2, 4.0)
	await turn(0, -10, 0.3)
	await press(KEY_C)
	await hold([KEY_ALT, KEY_W], 1.4)
	await wait(0.4)
	await press(KEY_C)
	_say("Szybki obrót o 180 stopni i sprint")
	await turn(180, 0, 0.3)
	await walk_z([KEY_SHIFT, KEY_W], -46.6, 3.0, false)
	await wait(0.5)
	_say("Przy ścianie ręce się cofają")
	await walk_to(Vector3(X + 1.2, 0, -49.0), 0.4, 4.0)
	await turn(0, 0, 0.3)
	await hold([KEY_W], 1.2)
	await turn(25, 0, 0.5)
	await turn(-25, 0, 0.7)
	await wait(0.8)
	cut_end()
	return true
