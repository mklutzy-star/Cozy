class_name DebugMenu
extends Node
## A menu for testing: pages that are ready to cast, and every item, sorted by kind. Tap
## one to get it. It only exists in debug builds, so a released game won't have it.

## [title, things]. "full:" gives something full of water. The first one makes pages.
const KINDS := [
	["Pages", []],
	["Writing", ["book", "quill", "ink", "paper"]],
	["Vessels", ["pail", "full:pail", "jug", "full:jug"]],
	["Broken jug", ["shard_1", "shard_2", "shard_3", "shard_4", "slip"]],
	["Others", ["candle", "lantern", "plant", "besom", "locket", "thread"]],
	["Scenery", ["chair", "leaf"]],
]
## Lines to try, as they would stand on a page.
const PAGES := [
	"touch fire", "touch water", "touch air", "touch ice", "touch lightning", "touch nature", "touch earth",
	"throw fire", "throw water", "throw air", "throw ice", "throw lightning", "throw nature", "throw earth",
	"self fire", "self water", "self air", "self ice", "self lightning", "self nature", "self earth",
	"throw fire stronger", "throw water wider", "throw ice longer", "throw earth stronger stronger",
	"throw stronger fire", "throw wider water", "throw longer nature", "touch longer water", "self wider fire",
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
	empty_button.visible = kind > 0
	if kind == 0:
		_add_cell("%d of %d places" % [BookPages.places, SpellLine.MOST_PLACES], PageInk.for_slot(_marks_of("longer")), _add_place)
		for one: String in PAGES:
			_add_cell(_title_of(one), PageInk.for_slot(_marks_of(one)), _give_page.bind(_marks_of(one)))
	else:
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

static func _marks_of(line: String) -> Array[String]:
	var marks: Array[String] = []
	marks.assign(line.split(" "))
	return marks


## "Throw fire stronger".
static func _title_of(line: String) -> String:
	return line[0].to_upper() + line.substr(1)


## The page goes into the book, unless it is there already, and then to hand.
func _give_page(marks: Array[String]) -> void:
	var page: BookPages.Page = null
	for other in BookPages.all:
		if other.done == marks:
			page = other
	if page == null:
		page = BookPages.made_of(marks)
		BookPages.all.append(page)
		BookPages.save()
	if pages.put_in_reach(page) < 0:
		hud.say("Your bag is full", "Tap Empty my bag, or put something down.")
		return
	hud.open_panel(null)
	hud.say(page.read().title(), page.read().says())


## One more place on every line, up to the most there will ever be, and then back to
## what the game begins with.
func _add_place() -> void:
	BookPages.places = SpellLine.PLACES if BookPages.places >= SpellLine.MOST_PLACES else BookPages.places + 1
	BookPages.save()
	_show_kind(0)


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
	_panel.draw_string(Hud.font(), Vector2(18, _panel.size.y - 28), "Tap a page to get it. It goes into the book as well." if _kind == 0 else "Tap a thing to get it.", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Hud.CREAM)
