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
const GOOD_GREEN := Color("#9fdc7a")  # The one good-news green
const WARNING_RED := Color("#d9583b")  # Warning red
const PANEL_DARK := Color("#26221b")  # Dark panel of 2D screens
const BRASS := Color("#e0b25a")  # Brass-yellow titles and buttons
const NIGHT_SKY := Color("#0e1220")  # Night sky above the courtyard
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
const STEEL_DARK := Color("#2b2d27")  # Dark steel: rails, tanks cladding, transformer box, roof posts (depot 6)
const COAL := Color("#14160f")  # Coal heap, black wheels (depot 6)
const MUD := Color("#2b2520")  # Mud of the ditch banks (depot 6)
const BALLAST := Color("#3a3d36")  # Ballast under the rails (depot 6)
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
