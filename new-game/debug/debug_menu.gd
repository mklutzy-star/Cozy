class_name DebugMenu
extends Node
## A menu for testing: every item and ready-drawn spell, sorted by kind. Tap one
## to get it. It only exists in debug builds, so a released game won't have it.

## [title, things]. "spell:" gives a drawn spell, with its modifiers after an @.
## "full:" gives it full of water.
const KINDS := [
	["Basic spells", ["spell:fire", "spell:water", "spell:earth", "spell:wind", "spell:spirit", "spell:barrier", "spell:nature",
		"spell:fire+rest", "spell:water+rest", "spell:earth+part", "spell:wind+pull", "spell:spirit+join", "spell:barrier+pull", "spell:nature+rise"]],
	["Other spells", ["spell:fire+push", "spell:water+push", "spell:earth+rise", "spell:wind+push", "spell:wind+rise"]],
	["Modifiers", ["spell:earth+part@linger", "spell:barrier@flash", "spell:earth+rise@keep", "spell:wind+push@knot", "spell:barrier@parcel", "spell:fire@leap"]],
	["Writing", ["book", "quill", "ink", "paper"]],
	["Spell helpers", ["lantern", "pail", "slip", "besom", "locket", "thread", "plant"]],
	["Vessels", ["pail", "full:pail", "jug", "full:jug", "candle", "lantern"]],
	["Broken jug", ["shard_1", "shard_2", "shard_3", "shard_4"]],
	["Scenery", ["chair", "leaf"]],
]
const WIDE := 1002.0
const COLUMNS := 8

@export var player: Player
@export var hud: Hud
@export var market: Market
@export var caster: SpellCaster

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
	var wanted: Array = KINDS[kind][1]
	_panel.size.y = 140.0 + (DebugCell.SIZE.y + 8.0) * ceilf(wanted.size() / float(COLUMNS))
	empty_button.position = _panel.size - empty_button.size - Vector2(16, 14)
	_panel.queue_redraw()
	for n in wanted.size():
		var sample := _make(wanted[n])
		var title: String = sample.facts.name
		if sample.litres > 0.0:
			title = "Full " + title.to_lower()
		var cell := DebugCell.new(title, ItemIcons.current.icon(sample))
		sample.free()
		@warning_ignore("integer_division")
		cell.position = Vector2(16.0 + (DebugCell.SIZE.x + 8.0) * (n % COLUMNS), 74.0 + (DebugCell.SIZE.y + 8.0) * (n / COLUMNS))
		cell.tapped.connect(_give.bind(wanted[n]))
		cells.append(cell)
		_panel.add_child(cell)


func _make(what: String) -> Thing:
	if what.begins_with("spell:"):
		var halves := what.trim_prefix("spell:").split("@")
		var parts := halves[0].split("+")
		var modifiers: Array[String] = []
		if halves.size() > 1:
			modifiers.assign(halves[1].split(","))
		return caster.ready_made(parts[0], parts[1] if parts.size() > 1 else "", modifiers)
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
	_panel.draw_string(Hud.font(), Vector2(18, _panel.size.y - 28), "Tap a thing to get it.", HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Hud.CREAM)
