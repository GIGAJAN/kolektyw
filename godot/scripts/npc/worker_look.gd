# The railway worker's random look and name (#1102), a port of rollWorkerLook / rollWorkerName (src/data/railWorker.js).
# Same seed = same man. Ranges, chances, skins and hair colours come from data/railWorker.json, never from here.
class_name WorkerLook
extends RefCounted

const GameData := preload("res://scripts/game_data.gd")

const BROW_TILT := 0.15   # radians either way: a worried or a stern look
const HAT_TILT := 0.06    # radians either way: nobody wears a hard hat dead straight

# Plain everyday names, never mocking: [first name, what his mates call him].
const FIRST := [
	["Сергей", "Серёга"], ["Алексей", "Лёха"], ["Владимир", "Вова"], ["Николай", "Коля"],
	["Андрей", "Андрюха"], ["Юрий", "Юра"], ["Олег", "Олежа"], ["Василий", "Вася"],
	["Дмитрий", "Дима"], ["Игорь", "Игорёк"],
]
const PATRONYMIC := ["Иванович", "Петрович", "Сергеевич", "Николаевич", "Алексеевич", "Михайлович", "Васильевич", "Андреевич"]
const LAST := ["Лебедев", "Смирнов", "Кузнецов", "Попов", "Соколов", "Морозов", "Новиков", "Фёдоров", "Волков", "Зайцев"]

static func roll(look_seed: int) -> Dictionary:
	var data := GameData.load_data("railWorker")
	var cfg: Dictionary = data["WORKER_LOOK"]
	var rng := _rng([look_seed, "look"])
	var age := roundi(_range(rng, cfg["age"]))
	var skin: Dictionary = _pick(rng, data["WORKER_SKINS"])
	var hair: Dictionary = _pick(rng, data["WORKER_HAIRS"])
	var nose: String = _pick(rng, cfg["noses"])
	return {
		"seed": look_seed,
		"height": _range(rng, cfg["height"]),
		"age": age,
		"old": inverse_lerp(cfg["age"][0], cfg["age"][1], age),   # 0..1: how worn his face is
		"build": _pick(rng, cfg["builds"]),
		"face_hair": _pick(rng, cfg["faceHair"]),
		"jaw": _pick(rng, cfg["jaws"]),
		"nose": nose,
		"brows": _pick(rng, cfg["brows"]),
		"brow_tilt": rng.randf_range(-BROW_TILT, BROW_TILT),
		"head_width": _range(rng, cfg["headWidth"]),
		"head_length": _range(rng, cfg["headLength"]),
		"ear_scale": _range(rng, cfg["earScale"]),
		"ears_stick": rng.randf() < float(cfg["earStickChance"]),
		"glasses": rng.randf() < float(cfg["glassesChance"]),
		"ruddy": rng.randf() < float(cfg["ruddyChance"]) or nose == "red",
		"skin": Palette.from_rgb_int(int(skin["skin"])),
		"skin_shade": Palette.from_rgb_int(int(skin["shade"])),
		"hair_kind": hair["id"],
		"hair": Palette.from_rgb_int(int(hair["color"])),
		"hair_grey": hair["grey"],
		"bald": rng.randf() < float(cfg["baldBackChance"]),   # bare back of the head, tufts at the sides
		"hat": "white" if rng.randf() < float(cfg["hatChance"]["white"]) else "orange",
		"hat_tilt": rng.randf_range(-HAT_TILT, HAT_TILT),
		"gloves": rng.randf() < float(cfg["gloveChance"]),
		"notebook": rng.randf() < float(cfg["notebookChance"]),
		"voice_pitch": _range(rng, data["WORKER_SOUNDS"]["pitch"]),   # Hz, for his sounds later
	}

static func roll_name(look_seed: int) -> Dictionary:
	var rng := _rng([look_seed, "name"])
	var first: Array = _pick(rng, FIRST)
	var patronymic: String = _pick(rng, PATRONYMIC)
	var last: String = _pick(rng, LAST)
	return {
		"first": first[0], "nick": first[1], "patronymic": patronymic, "last": last,
		"full": "%s %s %s" % [first[0], patronymic, last], "formal": "%s %s" % [first[0], patronymic],
	}

# Hashed, so neighbouring seeds (1, 2, 3...) give men who have nothing in common.
static func _rng(key: Array) -> RandomNumberGenerator:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	return rng

static func _range(rng: RandomNumberGenerator, a: Array) -> float:
	return rng.randf_range(a[0], a[1])

static func _pick(rng: RandomNumberGenerator, a: Array) -> Variant:
	return a[rng.randi() % a.size()]
