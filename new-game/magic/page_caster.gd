class_name PageCaster
extends Node3D
## The book of marks in the detective's hands. They open it to put spells together, and
## hold it open at a page to cast the spell there. A page is never used up.

## How the left hand holds the open book, and where the right page lies on it.
const OPEN_BOOK := Transform3D(Basis(Vector3.RIGHT, 0.75), Vector3(0.103, 0.045, -0.011))
const RIGHT_PAGE := Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0.108, 0.033, 0))
const SHEET := Vector2(0.2, 0.25)
## How the right arm winds up and lets go, as stances of DetectiveModel. The left one
## holds the book.
const GESTURES := {
	"throw": ["wound", "thrust"], "raise": ["low", "raise"], "put": ["wound", "halt"], "drop": ["wound", "cup"], "spread": ["across", "swept"],
}
## Colour of the ring and the symbols once they light up.
const GOLD := Color("ffe2a0")

@export var player: Player
@export var hud: Hud
@export var market: Market

var book := SpellPage.new()

var _open_book := MeshInstance3D.new()
var _outlines := PageAim.new()


func _ready() -> void:
	hud.add_child(book)
	book.closed.connect(_stop)
	book.taken.connect(_on_taken)
	_open_book.mesh = ItemModels.mesh("book_open")
	_open_book.material_override = ItemModels.material()
	_open_book.transform = OPEN_BOOK
	_open_book.visible = false
	player.model.left_hand.add_child(_open_book)
	add_child(_outlines)
	player.camera().add_child(WarmUp.new())
	# The walls have to be there first.
	await get_tree().physics_frame
	await get_tree().physics_frame
	HiddenMark.lay_out(get_parent(), hud)


func _process(_delta: float) -> void:
	if hud.page:
		player.model.pen = book.sheet.pen().limit_length(1.2)


# --- The book ---------------------------------------------------------------------------

## Opens the book. Without a quill or ink it can only be looked through.
func begin() -> void:
	if Inventory.current.find("book") == null:
		hud.say("You need the book of marks", "Look on the market table.")
		return
	var missing: Array[String] = []
	if Inventory.current.find("quill") == null:
		missing.append("a quill")
	if Inventory.current.ink() == null:
		missing.append("ink")
	book.missing = " and ".join(missing)
	_take_up_quill()
	player.busy = true
	player.model.stance = "write"
	_open_book.visible = true
	player.look_over_shoulder(true)
	Matter.current.paused = true
	hud.page = book
	book.open()


## If they were holding the book, the quill comes to hand instead.
func _take_up_quill() -> void:
	var inventory := Inventory.current
	var quill := inventory.slots.find(inventory.find("quill"))
	if quill < 0 or inventory.find("quill") == null:
		return
	if quill >= Inventory.HOTBAR:
		var slot := maxi(inventory.selected, 0)
		inventory.swap(quill, slot)
		quill = slot
	if quill != inventory.selected:
		inventory.select(quill)


func _stop() -> void:
	book.close()
	hud.page = null
	Matter.current.paused = false
	player.model.pen = Vector2.ZERO
	_open_book.visible = false
	player.model.stance = ""
	player.busy = false
	player.look_over_shoulder(false)


# --- Pages on the hotbar -----------------------------------------------------------------

## The spell goes to the hotbar. Its page stays where it is, in the book.
func _on_taken(page: BookPages.Page, is_new: bool) -> void:
	if is_new:
		Inventory.current.use_dip()
	var copy := book.copy()
	_stop()
	var slot := put_in_reach(page)
	if slot < 0:
		copy.free()
		hud.say("Your bag is full", "The spell is safe on page %d of the book." % (BookPages.all.find(page) + 1))
		return
	hud.send_to_slot(copy, slot)
	var title: String = Inventory.current.slots[slot].facts.name
	if slot < Inventory.HOTBAR:
		hud.say(title, "Point the crosshair, hold Cast to aim, and let go.")
	else:
		hud.say(title, "It's in your bag. Tap it there to bring it to the hotbar.")


## Puts a page into a slot, ready to cast, and says which one. -1 if there is no room.
func put_in_reach(page: BookPages.Page) -> int:
	var inventory := Inventory.current
	var item := item_of(page)
	if item == null:
		item = Items.make("page")
		item.facts.page = page
		market.add_child(item)
		if not inventory.take(item):
			Matter.current.remove(item)
			return -1
	dress(item)
	var slot := inventory.slots.find(item)
	if slot < Inventory.HOTBAR and slot != inventory.selected:
		inventory.select(slot)
	inventory.changed.emit()
	return slot


static func item_of(page: BookPages.Page) -> Thing:
	for thing in Inventory.current.slots:
		if thing and thing.facts.get("page") == page:
			return thing
	return null


## Shows on an item what is on its page.
static func dress(item: Thing) -> void:
	var page: BookPages.Page = item.facts.page
	var plan := page.plan()
	item.facts.plan = plan
	item.facts.name = BookPages.name_of(plan.ball)
	item.note = plan.words()
	item.picture = PageInk.for_slot(page.ringed)
	var ink := item.look.get_node_or_null("Ink") as MeshInstance3D
	if ink == null:
		ink = MeshInstance3D.new()
		ink.name = "Ink"
		ink.mesh = QuadMesh.new()
		(ink.mesh as QuadMesh).size = SHEET
		ink.transform = RIGHT_PAGE
		ink.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ink.material_override = ShaderMaterial.new()
		(ink.material_override as ShaderMaterial).shader = load("res://magic/page_ink.gdshader")
		item.look.add_child(ink)
	var skin: ShaderMaterial = ink.material_override
	skin.set_shader_parameter("ink", ImageTexture.create_from_image(PageInk.for_shader(page.ringed)))
	skin.set_shader_parameter("tints", ImageTexture.create_from_image(PageInk.for_colors(page.ringed, GOLD)))


## A page that is dragged off the hotbar goes back into the book.
func put_back(item: Thing) -> void:
	var number := BookPages.all.find(item.facts.page) + 1
	Inventory.current.lose(item)
	hud.say("Back in the book", "You can take it out again from page %d." % number)


# --- Casting a page ----------------------------------------------------------------------

## What the page would do where the crosshair is.
func aim_at(item: Thing, aim: Aim) -> Dictionary:
	var casting := PageCast.new(item.facts.plan, player, self, market, hud)
	var target := casting.look(aim)
	target.casting = casting
	target.color = PageMarks.mixed(casting.plan.ball)
	return target


## Outlines of what would be there. An empty target takes them away.
func show_outlines(target: Dictionary) -> void:
	if target.has("groups"):
		_outlines.show_for(target.groups, target.casting.plan.ball.falls(), target.color)
	else:
		_outlines.clear()


## A ball that stays in the hand and shines or pours where they point, until Cast is
## tapped again.
func in_hand() -> SpellBall:
	for ball in SpellBall.all:
		if ball.group.how == "hand" and ball.is_there():
			return ball
	return null


## The drawing lifts off the page as a seal of light, hangs before the detective, and
## gathers into the spell. The page keeps its place in the book.
func cast(item: Thing, target: Dictionary) -> void:
	var casting: PageCast = target.casting
	var orders := casting.plan.first
	var ink: MeshInstance3D = item.look.get_node("Ink")
	var skin: ShaderMaterial = ink.material_override
	var model := player.model
	var gesture: Array = GESTURES["throw" if orders.goes() else "raise" if orders.up > 1 else "put" if orders.stays or orders.lasers else "spread" if orders.balls() > 1 or orders.orbits else "drop"]
	var words := {color = target.color, pale = GOLD}
	player.busy = true
	player.casting = true
	hud.say(item.facts.name)
	_turn_to(target.at)
	model.reads = true
	model.haste = 16.0
	model.stance = "ready"
	await _wait(0.2)

	var seal := Seal.new(skin.get_shader_parameter("ink"), words)
	seal.tint(skin.get_shader_parameter("tints"))
	add_child(seal)
	# By now something else can be in their hand.
	var sheet: Node3D = ink if is_instance_valid(ink) and ink.is_inside_tree() else model.left_hand
	seal.global_transform = sheet.global_transform.orthonormalized().scaled_local(Vector3.ONE * SHEET.y)
	seal.wake(0.34)
	var burn := create_tween()
	burn.tween_method(func(amount: float) -> void: skin.set_shader_parameter("burn", amount), 0.0, 1.0, 0.85)
	burn.tween_interval(0.25)
	burn.tween_method(func(amount: float) -> void: skin.set_shader_parameter("burn", amount), 1.0, 2.0, 0.9)
	burn.tween_callback(func() -> void: skin.set_shader_parameter("burn", 0.0))
	model.stance = gesture[0]
	model.stir = 0.45
	var face := Basis(Vector3.UP, model.global_rotation.y)
	var before := player.global_position + face * Vector3(0.0, 1.22, -0.8)
	seal.go(Transform3D(face.scaled(Vector3.ONE * Seal.HANGS), before), 0.44)
	add_child(Shapes.gathering(before, words.color, 22, 1.0, 0.44))
	await _wait(0.46)

	model.haste = 26.0
	model.stance = gesture[1]
	player.arm().shake(0.05)
	add_child(Shapes.flash(before, words.color, 2.2, 5.0, 0.35))
	await _send(seal, target.groups)
	casting.begin(target, model.right_hand.global_position)
	await _wait(0.4)
	model.haste = 9.0
	model.stance = ""
	model.reads = false
	player.casting = false
	player.busy = false


## It lies down where a wall will rise, or else draws together where the spell begins.
func _send(seal: Seal, groups: Array[PageCast.Group]) -> void:
	var group := groups[0]
	var face := seal.global_basis.orthonormalized()
	if group.how == "stand" and group.on_ground:
		var foot := group.middle()
		var ground := Matter.current.ray(foot + Vector3.UP * 0.1, foot + Vector3.DOWN * 6.0, PageCast.SOLID)
		var at: Vector3 = ground.position if ground else foot
		var reach := clampf(maxf(group.radius * 1.6, group.spots[0].distance_to(group.spots[-1]) * 0.5), 0.6, 2.2)
		var flat := Basis(Vector3.UP, face.get_euler().y) * Basis(Vector3.RIGHT, -PI / 2.0)
		await seal.go(Transform3D(flat.scaled(Vector3.ONE * reach * 2.0), at + Vector3.UP * 0.05), clampf(seal.global_position.distance_to(at) / 24.0, 0.12, 0.34), Tween.EASE_OUT, Tween.TRANS_CUBIC).finished
		seal.lie_down(at, Vector3.UP, reach, Vector3(-face.z.x, 0, -face.z.z))
		seal.leave(0.85, 0.5)
		return
	var to := player.model.right_hand.global_position + player.facing() * 0.15 if group.how in ["float", "drop", "hand", "circle"] else group.middle()
	await seal.go(Transform3D(face.scaled(Vector3.ONE * 0.12), to), clampf(seal.global_position.distance_to(to) / 24.0, 0.14, 0.3), Tween.EASE_IN, Tween.TRANS_CUBIC, 0.5).finished
	seal.queue_free()


func _turn_to(at: Vector3) -> void:
	var way := at - player.global_position
	if Vector2(way.x, way.z).length() > 0.5 and not player.seat:
		var turn := player.model.rotation.y
		create_tween().tween_property(player.model, "rotation:y", turn + angle_difference(turn, atan2(-way.x, -way.z)), 0.18)


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
