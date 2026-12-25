# GENERATED from docs/MOODBOARD.md section 2 (Colour palette). Edit the moodboard first, then this file.
# The ONLY place where colours of the Godot game are defined. Never write a raw Color(...) in a scene or script.
class_name Palette
extends RefCounted

const CONCRETE := Color("#8f8d84")  # Concrete (scrapyard, panel-block sides)
const CONCRETE_DARK := Color("#5f5d56")  # Dark concrete: floors, ceilings, mortar
const CONCRETE_MOSSY := Color("#8a9174")  # Mossy concrete (boiler room)
const BRICK := Color("#8a4a35")  # Brick of the barrel stove
const RUST := Color("#5a3a26")  # Rust on boiler and cars
const COPPER := Color("#c87533")  # Copper in cables
const WOOD := Color("#5a4632")  # Plank wood: shelf, crate, table
const WOOD_DARK := Color("#41352a")  # Dark old plank wood: doors, stair risers
const ALUMINIUM := Color("#a7adaf")  # Aluminium: elevator, hull
const DIRT := Color("#5b5443")  # Packed dirt of yards
const STRAW := Color("#7a6c44")  # Dull straw
const PAPER := Color("#cdb98a")  # Yellowed map paper
const SAUSAGE := Color("#8a4232")  # Smoked sausage skin: the dog's bait (#324)
const TILE_GREEN_GREY := Color("#7f8a82")  # Grey-green tile, kitchen walls
const FLOOR_DARK := Color("#3a3d36")  # Dark floors of the telephone exchange
const GAS_BOTTLE_GREEN := Color("#4f5a45")  # Faded-green gas bottle
const FOG_CELLAR := Color("#16130f")  # Warm, smoky cellar fog
const FOG_RAID := Color("#2b2d27")  # Raid fog, damp concrete grey-green
const FOG_DEPOT := Color("#14160f")  # Darker fog inside the depot
const FIRE := Color("#ff8a3c")  # Cellar fire light
const TORCH_BULB := Color("#ffd98a")  # Old-bulb yellow hand torch
const MERCURY_LAMP := Color("#bcd0cc")  # Cold mercury-vapour lamp glow inside the depot 6 halls (#466)
const SODIUM_LAMP := Color("#ffb86a")  # Weak orange sodium "cobra" street lamps on the depot 6 walls: glass glow and its weak real downward light (#478)
const FLASHLIGHT := Color("#ffe3a8")  # Flashlight beam, HUD highlights
const DAYLIGHT_COLD := Color("#c8d6e8")  # Cold pale blue daylight down the cellar stairs
const TEXT_PAPER := Color("#e8dfc8")  # Paper-warm UI text
const TEXT_GREY := Color("#8e8a7c")  # Small grey Polish line under a guard's Russian one (#1105)
const GOOD_GREEN := Color("#9fdc7a")  # The one good-news green
const WARNING_RED := Color("#d9583b")  # Warning red
const PANEL_DARK := Color("#26221b")  # Dark panel of 2D screens
const BRASS := Color("#e0b25a")  # Brass-yellow titles and buttons
const NIGHT_SKY := Color("#0e1220")  # Night sky over a yard
const GRASS_DULL := Color("#3d4232")  # Dull dark autumn grass (lawn outside the cellar windows)
const CIRCUIT_GREEN := Color("#3d5a3a")  # Circuit-board green (electronics workbench)
const GUARD_GREEN := Color("#4a4f3f")  # Guard-green canvas (backpack, kit)
const GRID_FILLED := Color("#35302a")  # A filled square in the bag grid
const GUARD_GREEN_DARK := Color("#41463a")  # Backpack flap and front pocket
const COPPER_DARK := Color("#b8662e")  # Darker copper: medal centre, motor windings
const BRASS_DARK := Color("#c8a050")  # Dull brass: every other coin in the stack
const ALUMINIUM_LIGHT := Color("#c4c8c9")  # Bright aluminium: spoon bowls

# Depot 6 (#376), hand-added from MOODBOARD section 2 / depot 6 art sheet; all hexes are already in the moodboard table.
const BRICK_RED := Color("#94543c")  # Red brick of the depot works, halls and sheds (depot 6 shells; the stove brick BRICK is a shade off)
const BRICK_DARK := Color("#743c2b")  # Darker bricks: pilasters, chimneys, boiler-house stack (depot 6)
const SILICATE := Color("#85837b")  # Grey silicate brick: office, huts, canteen, back rooms (depot 6)
const PLASTER := Color("#b5b1a0")  # Dirty whitewash: garage wall, paint store, sandbox (depot 6)
const TAR := Color("#2a2926")  # Tar-paper roofs (depot 6)
const ASPHALT := Color("#3e3e3a")  # Worn grey asphalt of the depot roads (depot 6)
const FENCE_GREY := Color("#7a7870")  # Fence posts and gate posts, transformer fence (depot 6)
const GRASS_DARK := Color("#383d2e")  # Darker grass shade: thicket patches and bushes (depot 6)
const GRASS_LIGHT := Color("#434934")  # Lighter grass shade: allotment plots (depot 6)
const GLASS_DIRTY := Color("#3a4448")  # Dirty window glass: the saw-roof glazing (depot 6)
const GLASS_BLOCK := Color("#7f9590")  # Pale dirty greenish-grey glass blocks (luksfer) in the back-room and annex walls (depot 6, #579)
const STEEL_DARK := Color("#2b2d27")  # Dark steel: rails, tanks cladding, transformer box, roof posts (depot 6)
const COAL := Color("#14160f")  # Coal heap, black wheels (depot 6)
const MUD := Color("#2b2520")  # Mud of the ditch banks (depot 6)
const BALLAST := Color("#3a3d36")  # Ballast under the rails (depot 6)
const CINDER := Color("#45403a")  # Dark ash-grey clinker: the cinder shoulder along depot 6 roads (#559)
const OXIDE_RED := Color("#6e3b2c")  # Faded oxide-red of old wagons in the graveyard (depot 6)
const LOCO_GREEN := Color("#3f5a4a")  # Shunter / coach green (depot 6 wagons and loco, stage 4)
const BIRCH_MARK := Color("#1e1d1b")  # Black marks on birch bark, thin birch branches (depot 6 groves, #490)
const ROBINIA_BARK := Color("#332c24")  # Dark furrowed bark of the black locust, shrub twigs (depot 6 groves, #490)
const LOCUST_POD := Color("#4a3f2e")  # Hanging seed pods of the black locust (depot 6 groves, #490)
const CAB_GLASS := Color("#1a1f22")  # Shunter cab windows, darker than the dirty glass (depot 6 loco, #493)
const WARNING_BLACK := Color("#1e1d1b")  # Black half of the shunter buffer-beam warning stripes (depot 6, #493)

# PS1 texture pack (#472): dirty colours for the brick, plaster, roof and wall textures (docs/PS1_TEXTURES.md); also in MOODBOARD section 2.
const SOOT := Color("#2f2a26")  # PS1 pack (#472): soot-black brick, fire soot
const BRICK_SOOT := Color("#4f2f26")  # PS1 pack (#472): sooty dark brick
const BRICK_LIGHT := Color("#a96548")  # PS1 pack (#472): sun-faded light brick
const SILICATE_DARK := Color("#6c6b63")  # PS1 pack (#472): shaded silicate brick
const SILICATE_LIGHT := Color("#aaa690")  # PS1 pack (#472): cream-grey silicate brick
const WHITEWASH_LIGHT := Color("#c8c4b0")  # PS1 pack (#472): fresh whitewash patches, tile highlight
const WHITEWASH_DARK := Color("#918e7e")  # PS1 pack (#472): damp or old whitewash, distemper stains
const CONCRETE_LIGHT := Color("#a4a299")  # PS1 pack (#472): pale cement render and panel concrete
const MORTAR_DARK := Color("#4a4540")  # Sooty brown-grey mortar of brick_dark (chimneys, #481)
const MORTAR_GREY := Color("#74736f")  # Wear layers (#481): neutral grey brick mortar (no green cast), the brick_weathered wall
const OIL_GREEN_DARK := Color("#2d4136")  # PS1 pack (#472): dark oil-paint green (lamperia shade)
const OIL_GREEN_LIGHT := Color("#5c7762")  # PS1 pack (#472): glossy oil-paint green highlights (lamperia)
const WALLPAPER_LIGHT := Color("#a89c70")  # PS1 pack (#472): faded wallpaper, lightest
const WALLPAPER := Color("#8a7f5a")  # PS1 pack (#472): yellowed wallpaper
const WALLPAPER_DARK := Color("#6a6044")  # PS1 pack (#472): wallpaper pattern ink
const VARNISH := Color("#6e4e30")  # PS1 pack (#472): darkened varnish of pine boards (boazeria)
const VARNISH_LIGHT := Color("#86603a")  # PS1 pack (#472): worn pine varnish
const FELT_BLACK := Color("#1e1e1b")  # PS1 pack (#472): tar roofing felt, darkest
const FELT_GREY := Color("#403f3a")  # PS1 pack (#472): weathered roofing felt, lap seams
const ETERNIT_DARK := Color("#5c5e58")  # PS1 pack (#472): fibre-cement roof, wave troughs
const ETERNIT := Color("#7d7f78")  # PS1 pack (#472): fibre-cement (eternit) roof
const ETERNIT_LIGHT := Color("#9a9c92")  # PS1 pack (#472): fibre-cement wave crests
const MOSS := Color("#4f5a3a")  # PS1 pack (#472): moss on roofs and fences
const MOSS_LIGHT := Color("#6a7548")  # PS1 pack (#472): fresh moss
const LICHEN := Color("#8c9a74")  # PS1 pack (#472): pale lichen patches
const RUST_BRIGHT := Color("#86512c")  # PS1 pack (#472): orange-brown rust on tin and seams
const SAFETY_YELLOW_FADED := Color("#b39a4a")  # PS1 pack (#472): faded yellow safety line on the station platform (MOODBOARD section 2)
const DITCH_WATER := Color("#262b22")  # PS1 pack (#472): still swampy ditch water (MOODBOARD section 2)
const PAINT_GREEN_FADED := Color("#6a7466")  # PS1 pack (#472): faded grey-green paint on old tin
const WOOL := Color("#9a8a5c")  # PS1 pack (#475): yellowish mineral wool showing through torn pipe wrap
const WOOL_DARK := Color("#6e6244")  # PS1 pack (#475): mineral wool in shadow; also the shaded side of faded yellow pipe paint
const LAMPERIA_GREEN := Color("#4f6b4c")  # Oil-paint green lamperia (lower 1.4 m of the wall) inside the depot 6 office and gatehouses (MOODBOARD section 2)
const LAMPERIA_LINE := Color("#2f4a2e")  # Dark line on top of the lamperia (depot 6 office and gatehouses; the darker edge of circuit green in section 2)
const LAMPERIA_PALE := Color("#9ab5a0")  # Pale dulled mint oil paint: lamperia (painted lower wall), photo textures #648 (MOODBOARD section 2)
const FLOORBOARDS := Color("#4f3d2b")  # Worn floorboards of the depot 6 office rooms (MOODBOARD section 2)


# Railway guard (#534): the colours of the OKT guard model, from src/data/guards.js; also in MOODBOARD section 2.
const GUARD_COAT := Color("#262a31")  # Railway guard: black quilted work jacket (bushlat), his sleeves and kaban's coat
const GUARD_COAT_DARK := Color("#1a1c21")  # Railway guard: jacket, dark: pockets, hem, collar tab, flap edges
const GUARD_QUILT := Color("#14161a")  # Railway guard: jacket quilting seams
const GUARD_COLLAR_FUR := Color("#4a4038")  # Railway guard: fake-fur collar
const GUARD_ZIP := Color("#5a5d62")  # Railway guard: zip, keys, whistle, zip pull
const GUARD_PATCH := Color("#111113")  # Railway guard: OKHRANA patch on the chest (black)
const GUARD_PATCH_TEXT := Color("#c9a93a")  # Railway guard: Yellow stripe of the OKHRANA patch, the armband stripe, the tidy guard's badge
const GUARD_BRASS := Color("#9a8a4e")  # Railway guard: brass: cap cord, wings, belt ring, key ring, pin (dull, not shiny)
const GUARD_TRACKSUIT := Color("#1f2433")  # Railway guard: tracksuit bottoms
const GUARD_STRIPE := Color("#d2d4d6")  # Railway guard: tracksuit side stripes
const GUARD_BOOTS := Color("#1a1816")  # Railway guard: boots
const GUARD_SWEATER := Color("#59564f")  # Railway guard: knitted sweater (kaban's belly) and neck collar
const GUARD_BELT := Color("#241f1a")  # Railway guard: belt, torch end cap, whistle cord
const GUARD_BUCKLE := Color("#6a6c6e")  # Railway guard: belt buckle
const GUARD_CUFF := Color("#1c1e22")  # Railway guard: sleeve cuffs
const GUARD_ARMBAND := Color("#2c3a63")  # Railway guard: OKT armband on the guard's left sleeve (navy)
const GUARD_RIBBON := Color("#8a3a30")  # Railway guard: labour-veteran pin ribbon (faded red)
const GUARD_BOTTLE := Color("#42603c")  # Railway guard: Bottle in the guard's pocket (green glass)
const GUARD_TORCH := Color("#74786b")  # Railway guard: torch body and whistle (grey-olive metal)
const GUARD_CAP_CROWN := Color("#1d2129")  # Railway guard: railway cap crown (dark navy)
const GUARD_CAP_CROWN_TOP := Color("#232832")  # Railway guard: railway cap crown top
const GUARD_CAP_BAND := Color("#111214")  # Railway guard: cap band
const GUARD_CAP_PEAK := Color("#0d0d0e")  # Railway guard: cap lacquered peak
const GUARD_COCKADE := Color("#2f5a3a")  # Railway guard: cap cockade centre (dull green)
const GUARD_FUR := Color("#6a6054")  # Railway guard: ushanka fake fur (suchar)
const GUARD_FUR_DARK := Color("#4a4339")  # Railway guard: ushanka tie strings and knot
const GUARD_HAT_TOP := Color("#232427")  # Railway guard: ushanka leatherette crown
const GUARD_SKIN_SWOLLEN := Color("#a8604c")  # Railway guard: Kaban skin (swollen, red)
const GUARD_SKIN_SWOLLEN_SHADE := Color("#8a4536")  # Railway guard: Kaban skin shade: bags under the eyes, neck, double chin
const GUARD_SKIN_DRIED := Color("#8d7059")  # Railway guard: Suchar and musor skin (dried, sallow)
const GUARD_SKIN_DRIED_SHADE := Color("#6e5747")  # Railway guard: Suchar and musor skin shade: eye sockets, cheek hollows
const GUARD_NOSE := Color("#bd6a50")  # Railway guard: bulbous nose
const GUARD_NOSE_TIP := Color("#c9533c")  # Railway guard: red nose tip
const GUARD_CAPILLARIES := Color("#b4503c")  # Railway guard: Kaban burst capillaries on the cheeks
const GUARD_STUBBLE := Color("#4a4238")  # Railway guard: stubble over the jaw and cheeks; the dark grey-brown for boot tongues too
const GUARD_EYE := Color("#24201c")  # Railway guard: pupil
const GUARD_MOUTH := Color("#5a3228")  # Railway guard: mouth, frown lines, crow's feet
const GUARD_EYE_WHITE := Color("#cbbd9c")  # Railway guard: eye white (yellowed, never white)
const GUARD_BROW := Color("#4e463c")  # Railway guard: eyebrows
const GUARD_HAIR := Color("#8c877c")  # Railway guard: hair (grey, at the temples and the back of the head)
const GUARD_MOUSTACHE := Color("#5e5244")  # Railway guard: moustache
const GUARD_NOSTRIL := Color("#4a2620")  # Railway guard: nostrils
const GUARD_LIP := Color("#8a4a3c")  # Railway guard: lower lip
const GUARD_VEINS := Color("#8e2f26")  # Railway guard: burst cheek veins
const GUARD_GOLD_TOOTH := Color("#d4a83a")  # Railway guard: Suchar gold tooth
const GUARD_LENS := Color("#fff1c8")  # Railway guard: torch lens when on: warm cream, drawn unshaded as a fake glow
const GUARD_LENS_OFF := Color("#3a3c36")  # Railway guard: torch lens when switched off
const GUARD_SMOKE := Color("#9a978c")  # Railway guard: cigarette smoke and ash
const GUARD_EMBER := Color("#ffb060")  # Railway guard: tip of the papirosa while he draws on it, drawn unshaded
const GUARD_EMBER_DIM := Color("#4a1a10")  # Railway guard: tip of the papirosa between drags
const GUARD_BATON := Color("#1b1b1d")  # Railway guard: black rubber baton
const GUARD_BATON_GRIP := Color("#2c2926")  # Railway guard: baton grip, guard ring, tip
const GUARD_TIDY_COAT := Color("#1c2638")  # Railway guard: Kapiszon (young guard) neat navy coat
const GUARD_TIDY_COAT_DARK := Color("#141b29")  # Railway guard: Kapiszon coat, dark; his trousers
const GUARD_TIDY_BELT := Color("#0e0e10")  # Railway guard: Kapiszon belt
const GUARD_TIDY_CAP_CROWN := Color("#1a2336")  # Railway guard: Kapiszon cap crown
const GUARD_TIDY_CAP_TOP := Color("#222d44")  # Railway guard: Kapiszon cap crown top
const GUARD_SKIN_YOUNG := Color("#c08a6c")  # Railway guard: Kapiszon young skin
const GUARD_SKIN_YOUNG_SHADE := Color("#a06f55")  # Railway guard: Kapiszon young skin shade
const GUARD_OLD_COAT := Color("#3b4650")  # Railway guard: Musor (old militiaman) worn grey-blue coat
const GUARD_OLD_COAT_DARK := Color("#2c353d")  # Railway guard: Musor coat, dark
const GUARD_OLD_CAP_CROWN := Color("#48535c")  # Railway guard: Musor big flat cap crown
const GUARD_OLD_CAP_TOP := Color("#56626b")  # Railway guard: Musor cap top
const GUARD_OLD_TROUSERS := Color("#2a2f36")  # Railway guard: Musor trousers
const GUARD_BATON_WHITE := Color("#d9d8d0")  # Railway guard: Musor white rubber baton
const GUARD_BATON_WHITE_GRIP := Color("#a9a89e")  # Railway guard: Musor white baton grip
const GUARD_CUFF_STEEL := Color("#8f9296")  # Railway guard: Handcuff steel
const GUARD_HOLSTER := Color("#2a1f16")  # Railway guard: Kapiszon leather holster
const GUARD_REVOLVER_GRIP := Color("#4a3524")  # Railway guard: Kapiszon revolver grip in the holster

# The guard's dog (#542): the same hexes as the JS dog (GUARD_COLORS.dog / dogMuzzle); added to MOODBOARD section 2.
const DOG_COAT := Color("#6d5a42")  # Guard's dog: coat (worn dull brown), legs, ears, tail
const DOG_MUZZLE := Color("#7d6a52")  # Guard's dog: muzzle and the pale rib strips

# Kloszard (bum) figure, temporary friend model of multiplayer M1 (#546); added to MOODBOARD section 2.
const BUM_TROUSERS := Color("#3b372f")  # Kloszard figure: Baggy, mud-dark trousers of the temporary kloszard figure
const BUM_PATCH_A := Color("#5a5444")  # Kloszard figure: Khaki patch sewn on a knee or an elbow
const BUM_PATCH_B := Color("#4d4350")  # Kloszard figure: Dull plum-grey patch on a knee or an elbow
const BUM_BEANIE_A := Color("#4a3b36")  # Kloszard figure: Knit beanie, dusty brown
const BUM_BEANIE_B := Color("#3f4a52")  # Kloszard figure: Knit beanie, faded blue-grey
const BUM_CAP := Color("#3a342c")  # Kloszard figure: Worn flat cap
const BUM_SCARF := Color("#6d3a30")  # Kloszard figure: Faded brick-red knitted scarf

# Railway worker (#1102): the colours of WORKER_COLORS in data/railWorker.json that no guard has; also in MOODBOARD section 2.
# His pen, eyes, mouth, stubble, grey and dark hair are the guards' GUARD_ARMBAND, _EYE_WHITE, _EYE, _MOUTH, _STUBBLE, _HAIR.
const WORKER_COAT := Color("#222b3d")  # Railway worker: navy quilted jacket (kufajka), sleeves, collar
const WORKER_QUILT := Color("#171e2d")  # Railway worker: quilting lines and knitted cuffs
const WORKER_TROUSERS := Color("#1f2636")  # Railway worker: baggy navy trousers
const WORKER_BOOTS := Color("#171514")  # Railway worker: chunky boots
const WORKER_BOOT_SOLE := Color("#0e0d0c")  # Railway worker: boot soles
const WORKER_VEST := Color("#a8623a")  # Railway worker: hi-vis vest, washed out and dirty, never neon
const WORKER_VEST_DARK := Color("#8a4e2f")  # Railway worker: vest seams, zip and chest pocket
const WORKER_REFLECT := Color("#9a9890")  # Railway worker: dull reflective stripes
const WORKER_HAT_WHITE := Color("#c9c6b8")  # Railway worker: hard hat, faded white
const WORKER_HAT_ORANGE := Color("#b0703f")  # Railway worker: hard hat, faded orange
const WORKER_HAT_BAND := Color("#5a5850")  # Railway worker: sweatband under the hat's rim
const WORKER_GLOVE := Color("#7a7260")  # Railway worker: canvas work gloves
const WORKER_NOTEBOOK := Color("#8f8a78")  # Railway worker: notebook in the vest pocket
const WORKER_NOSTRIL := Color("#2a1c16")  # Railway worker: nostrils
const WORKER_GLASSES := Color("#1c1a18")  # Railway worker: thin glasses frames
const WORKER_RUDDY := Color("#a4503e")  # Railway worker: mixed into the skin: red cheeks and the drinker's nose

# The drunk's eye HUD (#322 / #526), hand-added from MOODBOARD section 2 (rows marked #322); all hexes are already in the table.
const EYE_SCLERA := Color("#dcc6b4")  # Dirty pinkish white of the eye
const EYE_SCLERA_RED := Color("#b8786c")  # Reddened white at the corners and when you are seen
const EYE_VEIN := Color("#8a2a24")  # Veins
const EYE_VEIN_DARK := Color("#6a1a18")  # Darkest veins
const EYE_LID_RIM := Color("#a3433a")  # Red lid rims
const EYE_SKIN := Color("#9a7262")  # Lid skin at night
const EYE_CREASE := Color("#5e4034")  # Fold line of the upper lid
const EYE_BAG := Color("#4a3330")  # Bag under the eye
const EYE_IRIS_LIGHT := Color("#93a6b2")  # Pale grey-blue iris, light fibres
const EYE_IRIS_DARK := Color("#4c5a62")  # Iris dark fibres and rim
const EYE_IRIS_WARM := Color("#8a7a5a")  # Warm ring around the pupil
const EYE_WET := Color("#e2bcac")  # Wet line on the lower lid
const NEAR_BLACK := Color("#0b0c0a")  # Pupil and the black around the eye (the hiding-spot near-black)

# Look up a ready flat material by file name (without .tres), e.g. Palette.material("brick").
static func material(material_name: String) -> StandardMaterial3D:
	return load("res://materials/%s.tres" % material_name) as StandardMaterial3D

# A colour stored as a plain 0xRRGGBB number in godot/data/*.json (net.json PLAYER_COLOURS): the one place that may turn a number into a colour.
static func from_rgb_int(rgb: int) -> Color:
	return Color.hex((rgb << 8) | 0xff)

# Cable runs (cable_run.gd, #644); also in MOODBOARD section 2.
const CORD_ORANGE := Color("#d9792b")  # Orange sheath of the extension cord (cable_run.gd)
const PHONE_GREY := Color("#7d8086")  # Grey sheath of the telephone cable (cable_run.gd)
const CABLE_BLACK := Color("#1c1c1c")  # Black sheath of the copper and aluminium power cables (also the fallback) (cable_run.gd)
const COAX_CREAM := Color("#e6e3d6")  # Off-white sheath of the coax cable (cable_run.gd)
const BLUEPRINT := Color("#4a6a8a")  # Faded blueprint paper on the elevator build board (elevator_drawing_art.gd, #688); same hex as the shunting signal's blue lens
const LEAD_GREY := Color("#55585a")  # Dull lead sheath of the lead-covered cable (cable_run.gd)
const PLASTER_GROOVE := Color("#332c24")  # Dark channel cut in the plaster behind a torn-out cable (cable_run.gd)
