class_name DebugMenu
extends Node
## A menu for testing: a spell maker, pages that are ready to cast, and every item, sorted
## by kind. Tap one to get it. It only exists in debug builds, so a released game won't
## have it.

## [title, things]. "full:" gives something full of water. The first two make pages.
const KINDS := [
	["Spell maker", []],
	["Test pages", []],
	["Writing", ["book", "quill", "ink", "paper"]],
	["Vessels", ["pail", "full:pail", "jug", "full:jug"]],
	["Broken jug", ["shard_1", "shard_2", "shard_3", "shard_4", "slip"]],
	["Others", ["candle", "lantern", "glow_stone", "plant", "besom", "locket", "thread"]],
	["Scenery", ["chair", "leaf"]],
]
## Pages to try: [name, what is on it]. After the @ comes the side, in degrees clockwise
## from the top, and "out" for a symbol outside the ring.
const PAGES := [
	["Fire ball", "fire push@0"],
	["Water ball", "water push@0"],
	["Stone wall", "earth spread@90 stasis@180 raise@315"],
	["Wall of fire", "fire spread@90 stasis@180 raise@315"],
	["Up to the roof", "earth nature enlarge@0 raise@315"],
	["Every way", "fire push@0 push@45 push@90 push@135 push@180 push@225 push@270 push@315"],
	["Fire arrow", "fire bolt@0"],
	["All eight", "fire water earth wind nature light dark space stasis@180"],
	["Keyhole door", "space small@90 push@0 push@180 enlarge@0out stasis@180out"],
	["Two windows", "space light enlarge@90 push@0 push@180 stasis@180out"],
	["Shields", "space orbit@90"],
	["Under the sea", "space wind enlarge@0"],
	["Swim in it", "space water enlarge@0 stasis@180"],
	["Bridge", "earth laser@0"],
	["Lighthouse", "light laser@0 orbit@90 stasis@180"],
	["Lamplighter", "fire homing@0 homing@90 homing@270"],
	["Every candle", "fire push@0 area@180out"],
	["Footprints", "light push@0"],
	["Memory", "light dark push@0"],
	["Rainbow", "light water wind push@0"],
	["Mend the jug", "earth pull@180"],
	["Ink", "water dark push@0"],
	["Beanstalk", "nature strength@90 push@0"],
	["Walk on water", "water wind orbit@90 linger@180"],
]
const WIDE := 1002.0
const COLUMNS := 8

@export var player: Player
@export var hud: Hud
@export var market: Market
@export var pages: PageCaster

var open_button := RoundButton.new("Debug", 36.0)
var tabs: Array[DebugTab] = []
var cells: Array[DebugCell] = []
var empty_button := DebugTab.new("Empty my bag")
var maker := SpellMaker.new()

var _panel := TouchZone.new()
var _kind := 0


func _ready() -> void:
	if not OS.is_debug_build():
		queue_free()
		return
	hud.add_button(open_button, Vector2(18, 18))
	open_button.pressed.connect(func() -> void: hud.open_panel(null if _panel.visible else _panel))
	_panel.size = Vector2(WIDE, 270)
	_panel.visible = false
	_panel.draw.connect(_draw_panel)
	_panel.visibility_changed.connect(_on_shown)
	hud.add_panel(_panel, 96.0)
	var left := 16.0
	for n in KINDS.size():
		var tab := DebugTab.new(KINDS[n][0])
		tab.position = Vector2(left, 14)
		left += tab.size.x + 8.0
		tab.tapped.connect(_show_kind.bind(n))
		tabs.append(tab)
		_panel.add_child(tab)
	empty_button.tapped.connect(_empty_bag)
	_panel.add_child(empty_button)
	maker.position = Vector2(16, 74)
	maker.made.connect(_give_page)
	_panel.add_child(maker)


func _on_shown() -> void:
	open_button.text = "Close" if _panel.visible else "Debug"
	# The pictures are only made once somebody looks.
	if _panel.visible and cells.is_empty():
		_show_kind(_kind)


func _show_kind(kind: int) -> void:
	_kind = kind
	for n in tabs.size():
		tabs[n].on = n == kind
		tabs[n].queue_redraw()
	for cell in cells:
		cell.queue_free()
	cells.clear()
	maker.visible = kind == 0
	empty_button.visible = kind > 1
	match kind:
		0:
			_panel.size.y = maker.position.y + SpellMaker.SIZE.y + 16.0
		1:
			for one: Array in PAGES:
				_add_cell(one[0], PageInk.for_slot(marks_of(one[1])), _give_page.bind(marks_of(one[1])))
		_:
			for what: String in KINDS[kind][1]:
				var sample := _make(what)
				var title: String = sample.facts.name
				_add_cell("Full " + title.to_lower() if sample.litres > 0.0 else title, ItemIcons.current.icon(sample), _give.bind(what))
				sample.free()
	if cells:
		_panel.size.y = cells[-1].position.y + DebugCell.SIZE.y + 66.0
	empty_button.position = _panel.size - empty_button.size - Vector2(16, 14)
	_panel.queue_redraw()


func _add_cell(title: String, picture: Texture2D, tapped: Callable) -> void:
	var cell := DebugCell.new(title, picture)
	var n := cells.size()
	@warning_ignore("integer_division")
	cell.position = Vector2(16.0 + (DebugCell.SIZE.x + 8.0) * (n % COLUMNS), 74.0 + (DebugCell.SIZE.y + 8.0) * (n / COLUMNS))
	cell.tapped.connect(tapped)
	cells.append(cell)
	_panel.add_child(cell)


# --- Pages ----------------------------------------------------------------------------

## What a line of PAGES puts on a page: {id, at} for each.
static func marks_of(line: String) -> Array[Dictionary]:
	var marks: Array[Dictionary] = []
	var elements := Array(line.split(" ")).filter(PageMarks.is_element)
	var seats: Array = PageSheet.seats(elements.size()).spots
	for n in elements.size():
		marks.append({id = elements[n], at = seats[n]})
	for word in line.split(" "):
		if not PageMarks.is_element(word):
			var side := word.get_slice("@", 1)
			marks.append({id = word.get_slice("@", 0), at = Vector2.UP.rotated(deg_to_rad(side.to_float())) * (SpellMaker.OUTSIDE if side.ends_with("out") else SpellMaker.INSIDE)})
	return marks


## The page goes into the book, unless it is there already, and then to hand.
func _give_page(marks: Array[Dictionary]) -> void:
	var page: BookPages.Page = null
	for other in BookPages.all:
		if other.ringed == marks:
			page = other
	if page == null:
		page = BookPages.Page.new()
		page.marks = marks
		page.close_ring()
		BookPages.all.append(page)
		BookPages.save()
	if pages.put_in_reach(page) < 0:
		hud.say("Your bag is full", "Tap Empty my bag, or put something down.")
		return
	hud.open_panel(null)
	hud.say(BookPages.name_of(page.plan().ball), page.plan().words())


# --- Items ----------------------------------------------------------------------------

func _make(what: String) -> Thing:
	var thing := Items.make(what.trim_prefix("full:"))
	if what.begins_with("full:"):
		thing.set_water(thing.facts.litres)
	return thing


func _give(what: String) -> void:
	var thing := _make(what)
	var title: String = thing.facts.name
	thing.position = player.global_position + player.facing() * 1.3 + Vector3.UP * 0.6
	thing.home = thing.position
	market.add_child(thing)
	if thing.facts.has("fixed"):
		hud.say(title, "Too awkward to carry, so it's on the ground in front of you.")
	elif Inventory.current.take(thing):
		hud.say(title, "Added to what you carry.")
	else:
		Matter.current.remove(thing)
		hud.say("Your bag is full", "Tap Empty my bag, or put something down.")


func _empty_bag() -> void:
	for thing: Thing in Inventory.current.slots.duplicate():
		if thing:
			Inventory.current.lose(thing)
	hud.say("Your bag is empty")


func _draw_panel() -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = Color(Hud.INK, 0.9)
	box.set_corner_radius_all(14)
	_panel.draw_style_box(box, Rect2(Vector2.ZERO, _panel.size))
	if _kind > 0:
		_panel.draw_string(Hud.font(), Vector2(18, _panel.size.y - 28), "Tap a page to get it. It goes into the book as well." if _kind == 1 else "Tap a thing to get it.", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Hud.CREAM)
