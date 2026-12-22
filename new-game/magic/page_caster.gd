class_name PageCaster
extends Node3D
## The book of marks in the detective's hands. They open it to put spells together, and
## hold it open at a page to cast the spell there. A page is never used up.

## How the left hand holds the open book, and where the right page lies on it.
const OPEN_BOOK := Transform3D(Basis(Vector3.RIGHT, 0.75), Vector3(0.103, 0.045, -0.011))
const RIGHT_PAGE := Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0.108, 0.033, 0))
const SHEET := Vector2(0.2, 0.25)

@export var player: Player
@export var hud: Hud
@export var market: Market

var book := SpellPage.new()

var _open_book := MeshInstance3D.new()


func _ready() -> void:
	hud.add_child(book)
	book.closed.connect(_stop)
	book.taken.connect(_on_taken)
	_open_book.mesh = ItemModels.mesh("book_open")
	_open_book.material_override = ItemModels.material()
	_open_book.transform = OPEN_BOOK
	_open_book.visible = false
	player.model.left_hand.add_child(_open_book)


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
	for need: Array in [["quill", "a quill"], ["ink", "ink"]]:
		if Inventory.current.find(need[0]) == null:
			missing.append(need[1])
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
	item.facts.name = BookPages.name_of(plan.ball)
	item.note = plan.words()
	item.picture = PageInk.for_slot(page.ringed)


## A page that is dragged off the hotbar goes back into the book.
func put_back(item: Thing) -> void:
	var number := BookPages.all.find(item.facts.page) + 1
	Inventory.current.lose(item)
	hud.say("Back in the book", "You can take it out again from page %d." % number)
