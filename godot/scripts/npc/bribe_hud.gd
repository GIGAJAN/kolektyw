# The player's side of a bribe (#1117, guard_bribe.gd; a child of the player, made when first needed): the offer low under the
# crosshair "[E] Daj w łapę: 40 rub.   5 s", and "Przymykają oko: 24 s" at the top while it is bought (moodboard, Raid HUD:
# the raid's pixel letters, paper and the guards' dull brass). While E belongs to the guard, the player carries the meta
# "bribe_offer" and interactor.gd uses nothing under the crosshair.
extends "res://scripts/hud_pixel.gd"

const ControlsScript := preload("res://scripts/controls.gd")
const Market := preload("res://scripts/market_logic.gd")
const E_TAKEN := &"bribe_offer"
const BELOW := 110.0   # screen px under the crosshair: on his coat, not across the face of the man you are talking to
const TOP := 14.0

var on_pay := Callable()
var offer_left := 0.0
var peace_left := 0.0
var offer_label: Label
var peace_label: Label
var _price := 0

static func of(player: Node) -> CanvasLayer:
	var hud := player.get_node_or_null("BribeHud") as CanvasLayer
	if hud == null:
		hud = (load("res://scripts/npc/bribe_hud.gd") as GDScript).new()
		hud.name = "BribeHud"
		player.add_child(hud)
	return hud

func _ready() -> void:
	layer = 2
	offer_label = words(Palette.TEXT_PAPER)
	peace_label = words(Palette.GUARD_BRASS)
	_write()

## "offer" | "offerOver" | "peace" | "peaceOver" (GuardBribe, or the host's word on a guest).
func news(what: String, seconds: float, price: int) -> void:
	match what:
		"offer":
			offer_left = seconds
			_price = price
			get_parent().set_meta(E_TAKEN, true)
		"offerOver":
			offer_left = 0.0
		"peace":
			peace_left = seconds
		"peaceOver":
			peace_left = 0.0
	_write()

func _physics_process(dt: float) -> void:
	offer_left = maxf(0.0, offer_left - dt)
	peace_left = maxf(0.0, peace_left - dt)
	# Kept until the key is up: the press that paid must not also open whatever he is looking at.
	if offer_left <= 0.0 and get_parent().has_meta(E_TAKEN) and not Input.is_action_pressed("interact"):
		get_parent().remove_meta(E_TAKEN)
	_write()

func _unhandled_input(event: InputEvent) -> void:
	if offer_left > 0.0 and on_pay.is_valid() and event.is_action_pressed("interact"):
		on_pay.call()
		get_viewport().set_input_as_handled()

func _lay_out() -> void:
	_write()

func _write() -> void:
	if offer_label == null:
		return
	offer_label.visible = offer_left > 0.0
	if offer_label.visible:
		var text := "[%s] Daj w łapę: %s   %d s" % [ControlsScript.label("interact"), Market.rub_text(float(_price)), ceili(offer_left - 0.001)]
		put(offer_label, text, pic.x * 0.5, floorf(pic.y * 0.5) + units(Vector2(0, BELOW)).y)
	peace_label.visible = peace_left > 0.0
	if peace_label.visible:
		put(peace_label, "Przymykają oko: %d s" % ceili(peace_left - 0.001), pic.x * 0.5, units(Vector2(0, TOP)).y)
