class_name PageCaster
extends Node3D
## The book of marks in the detective's hands. They open it to put lines together, and
## hold it open at a page to cast the line there. A page is never used up.

## How the left hand holds the open book, and where the right page lies on it.
const OPEN_BOOK := Transform3D(Basis(Vector3.RIGHT, 0.75), Vector3(0.103, 0.045, -0.011))
const RIGHT_PAGE := Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0.108, 0.033, 0))
const SHEET := Vector2(0.2, 0.25)
## Colour of the marks that aren't elements, once the page lights up.
const GOLD := Color("ffe2a0")
## What to do with a page that has just come to hand, for each how.
const HOW_TO := {"touch": "Stand by what you mean, point the crosshair at it and tap Cast.", "throw": "Hold Cast to aim, and let go.", "self": "Tap Cast."}

@export var player: Player
@export var hud: Hud
@export var market: Market

var book := SpellPage.new()

var _open_book := MeshInstance3D.new()
var _mark := AimMark.new()
## The line that was cast last, while it is still about.
var _cast: LineCast


func _ready() -> void:
	hud.add_child(book)
	book.closed.connect(_stop)
	book.taken.connect(_on_taken)
	_open_book.mesh = ItemModels.mesh("book_open")
	_open_book.material_override = ItemModels.material()
	_open_book.transform = OPEN_BOOK
	_open_book.visible = false
	player.model.left_hand.add_child(_open_book)
	add_child(_mark)
	player.camera().add_child(WarmUp.new())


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
		hud.say(title, HOW_TO[page.read().how])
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
	var line := page.read()
	item.facts.line = line
	item.facts.name = line.title()
	item.note = line.says()
	item.picture = PageInk.for_slot(page.done)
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
	skin.set_shader_parameter("ink", ImageTexture.create_from_image(PageInk.for_shader(page.done)))
	skin.set_shader_parameter("tints", ImageTexture.create_from_image(PageInk.for_colors(page.done, GOLD)))
	skin.set_shader_parameter("inks", ImageTexture.create_from_image(PageInk.for_inks(page.done)))


## A page that is dragged off the hotbar goes back into the book.
func put_back(item: Thing) -> void:
	var number := BookPages.all.find(item.facts.page) + 1
	Inventory.current.lose(item)
	hud.say("Back in the book", "You can take it out again from page %d." % number)


# --- Casting a page ----------------------------------------------------------------------

## Whether a page is aimed first: Cast is held, and it goes when the button is let go.
## Otherwise it is cast as soon as the button is pressed.
func aims(item: Thing) -> bool:
	return (item.facts.line as SpellLine).how == "throw"


## What the page would do where the crosshair is, from LineCast.look.
func aim_at(item: Thing, aim: Aim) -> Dictionary:
	return LineCast.look(item.facts.line, player, aim)


## Shows where it would land. An empty target takes that away.
func show_aim(target: Dictionary) -> void:
	_mark.show_for(target)


## True while a line goes on for as long as Cast is held.
func is_holding() -> bool:
	return is_instance_valid(_cast) and _cast.is_held_on()


## How the arms are held for the line that is in the hand now, or "".
func stance() -> String:
	return _cast.stance if is_instance_valid(_cast) else ""


## Cast has been let go.
func let_go() -> void:
	if is_instance_valid(_cast):
		_cast.let_go()


## Casts the line on a page. Nothing is used up: the page stays in the book.
func cast(item: Thing, aim: Aim) -> void:
	# One line at a time is in the hand.
	if is_instance_valid(_cast) and _cast.in_hand:
		return
	var line: SpellLine = item.facts.line
	if not line.is_ready():
		hud.say("This page can't be cast", "A line needs how it goes, and at least one element.")
		return
	_cast = LineCast.new()
	_cast.line = line
	_cast.player = player
	_cast.hud = hud
	_cast.world = Matter.current
	_cast.target = LineCast.look(line, player, aim)
	# A thrown line goes when Cast is let go. The others go while it is still held.
	_cast.held = line.how != "throw"
	var ink := item.look.get_node_or_null("Ink") as MeshInstance3D
	if ink:
		_cast.ink = ink.material_override
	add_child(_cast)
