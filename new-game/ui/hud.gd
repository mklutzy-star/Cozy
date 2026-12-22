class_name Hud
extends CanvasLayer
## The hotbar, the bag and the action buttons. Fingers are followed here rather
## than with Godot's own buttons, which only hear the first finger down.

const CREAM := Color("f3eee0")
const INK := Color("1b2236")
const NIGHT := Color(0.106, 0.133, 0.212, 0.78)
const SEA := Color("12262b")
const GAP := 8.0

signal act_pressed
signal act_released
signal take_pressed
signal put_down(slot: int)

@export var walk_stick: Control
@export var player: Player

var act := RoundButton.new("", 52.0)
var take := RoundButton.new("Take", 42.0)
var bag := RoundButton.new("Bag", 38.0)
## Shown while aiming. Letting go on it, or tapping it, keeps the spell.
var cancel := RoundButton.new("Cancel", 44.0)
var crosshair := Crosshair.new()
var slots: Array[ItemSlot] = []
## The open book, while it covers the game. Only it gets touches then.
var page: SpellPage: set = _set_page

var _root := Control.new()
var _bag_panel := Control.new()
var _open_panel: Control
var _ghost := TextureRect.new()
var _title := Label.new()
var _body := Label.new()
var _say_for := 0.0
var _fingers: Dictionary[int, TouchZone] = {}
var _dials: Array[SpellDial] = []
## Covers the screen for a moment, under the words.
var _cover := ColorRect.new()
## The stars that they go through in a door in space.
var _stars := ColorRect.new()


static func font() -> Font:
	return ThemeDB.fallback_font


## Writes centred text around a height, making it smaller if it is too wide.
static func label(on: CanvasItem, text: String, at: Vector2, width: float, points: int, color: Color) -> void:
	while points > 10 and font().get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, points).x > width - 10.0:
		points -= 1
	on.draw_string(font(), at + Vector2(0, points * 0.36), text, HORIZONTAL_ALIGNMENT_CENTER, width, points, color)


func _ready() -> void:
	layer = 2
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_root)
	_cover.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_cover.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_cover.color = Color(SEA, 0.0)
	_root.add_child(_cover)
	_stars.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stars.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_stars.material = ShaderMaterial.new()
	(_stars.material as ShaderMaterial).shader = load("res://ui/star_wipe.gdshader")
	_root.add_child(_stars)
	# Drawn once at the start, so that the first door doesn't stutter.
	get_tree().create_timer(0.4).timeout.connect(_stars.hide)
	_root.draw.connect(_draw_panel)
	_bag_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_bag_panel.visible = false
	for n in Inventory.SIZE:
		var slot := ItemSlot.new(n)
		slot.tapped.connect(_on_slot_tapped)
		slot.dragged.connect(_on_slot_dragged)
		slot.dropped.connect(_on_slot_dropped)
		slots.append(slot)
		(_root if n < Inventory.HOTBAR else _bag_panel).add_child(slot)
	_root.add_child(crosshair)
	_root.move_child(crosshair, 0)
	_root.add_child(_bag_panel)
	cancel.visible = false
	for button: RoundButton in [act, take, bag, cancel]:
		_root.add_child(button)
	act.pressed.connect(act_pressed.emit)
	act.released.connect(act_released.emit)
	take.pressed.connect(take_pressed.emit)
	bag.pressed.connect(_toggle_bag)
	for text: Label in [_title, _body]:
		text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		text.add_theme_color_override("font_color", CREAM)
		text.add_theme_color_override("font_outline_color", INK)
		text.add_theme_constant_override("outline_size", 8)
		_root.add_child(text)
	_title.add_theme_font_size_override("font_size", 26)
	_body.add_theme_font_size_override("font_size", 19)
	_ghost.size = Vector2.ONE * 72.0
	_ghost.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ghost.visible = false
	_root.add_child(_ghost)
	Inventory.current.changed.connect(refresh)
	_root.resized.connect(_arrange)
	if player:
		player.sank.connect(_bring_ashore)
	_arrange()


func _process(delta: float) -> void:
	_say_for -= delta
	_title.modulate.a = clampf(_say_for * 2.0, 0.0, 1.0)
	_body.modulate.a = _title.modulate.a
	_show_dials()


## One dial for each spell that is still going, along the top.
func _show_dials() -> void:
	for dial in _dials.duplicate():
		if not is_instance_valid(dial.spell):
			_dials.erase(dial)
			dial.queue_free()
	for spell in LastingSpell.all:
		if not _dials.any(func(dial: SpellDial) -> bool: return dial.spell == spell):
			var dial := SpellDial.new(spell)
			_dials.append(dial)
			_root.add_child(dial)
	for n in _dials.size():
		_dials[n].position = Vector2(104.0 + (SpellDial.RADIUS * 2.0 + 10.0) * n, 28.0)


## The screen goes dark as the water closes over them, and clears on dry land.
func _bring_ashore() -> void:
	var fade := create_tween()
	fade.tween_property(_cover, "color:a", 1.0, 0.45)
	fade.tween_callback(func() -> void:
		player.climb_out()
		say("You climb out of the water"))
	fade.tween_interval(0.25)
	fade.tween_property(_cover, "color:a", 0.0, 0.7)


## Stars fill the screen from here. Behind them `then` is done, and they clear again.
func star_wipe(from: Vector2, then: Callable) -> void:
	var skin: ShaderMaterial = _stars.material
	skin.set_shader_parameter("size", _stars.size)
	skin.set_shader_parameter("middle", from.clamp(Vector2.ZERO, _stars.size))
	skin.set_shader_parameter("full", 0.0)
	skin.set_shader_parameter("clear", 0.0)
	_stars.show()
	var wipe := create_tween().set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	wipe.tween_property(skin, "shader_parameter/full", 1.0, 0.2).from(0.0)
	wipe.tween_callback(then)
	wipe.tween_interval(0.06)
	wipe.tween_property(skin, "shader_parameter/clear", 1.0, 0.36).from(0.0)
	wipe.tween_callback(_stars.hide)


## Shows a line at the top for a few seconds, or writes it in the open book.
func say(title: String, body := "") -> void:
	_title.text = title
	_body.text = body
	_say_for = 3.0 + body.length() * 0.045
	if page:
		page.say(title, body)


## Something flat flies from where it is on the screen into a slot.
func send_to_slot(flat: Control, slot: int) -> void:
	var goal: Rect2 = slots[slot].get_global_rect() if slot < Inventory.HOTBAR else bag.get_global_rect()
	flat.pivot_offset = flat.size / 2.0
	add_child(flat)
	var flight := create_tween().set_parallel().set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
	flight.tween_property(flat, "position", goal.get_center() - flat.size / 2.0, 0.55)
	flight.tween_property(flat, "scale", Vector2.ONE * goal.size.y / flat.size.y, 0.55)
	flight.tween_property(flat, "rotation", 0.3, 0.22).set_ease(Tween.EASE_OUT)
	flight.tween_property(flat, "rotation", 0.0, 0.33).set_delay(0.22)
	flight.chain().tween_callback(flat.queue_free)


func refresh() -> void:
	for slot in slots:
		slot.queue_redraw()


func panel_open() -> bool:
	return _open_panel != null


## Opens the bag or another panel over the game, closing any other. Null closes.
func open_panel(panel: Control) -> void:
	if _open_panel:
		_open_panel.visible = false
	_open_panel = panel
	if panel:
		panel.visible = true
	crosshair.visible = panel == null
	bag.text = "Close" if _bag_panel.visible else "Bag"
	_root.queue_redraw()


## Adds a button at a corner of the screen, for parts of the game kept elsewhere.
func add_button(button: RoundButton, at: Vector2) -> void:
	button.position = at
	_root.add_child(button)


## Adds a panel, centred, this far from the top.
func add_panel(panel: Control, top: float) -> void:
	_root.add_child(panel)
	var centre := func() -> void: panel.position = Vector2((_root.size.x - panel.size.x) / 2.0, top)
	_root.resized.connect(centre)
	centre.call()


func _set_page(value: SpellPage) -> void:
	page = value
	_lift_fingers()
	_root.visible = page == null
	if walk_stick:
		walk_stick.visible = page == null
	# What was last said was about the page.
	_say_for = 0.0


func _arrange() -> void:
	var wide := _root.size
	var step := ItemSlot.SIDE + GAP
	var left := wide.x / 2.0 - (step * 8.0 - GAP) / 2.0
	for n in Inventory.HOTBAR:
		slots[n].position = Vector2(left + step * n, wide.y - ItemSlot.SIDE - 18.0)
	for n in range(Inventory.HOTBAR, Inventory.SIZE):
		var k := n - Inventory.HOTBAR
		@warning_ignore("integer_division")
		slots[n].position = Vector2(wide.x / 2.0 - (step * 6.0 - GAP) / 2.0 + step * (k % 6), wide.y - 480.0 + step * (k / 6))
	act.position = Vector2(wide.x - 134.0, wide.y - 146.0)
	bag.position = Vector2(wide.x - 226.0, wide.y - 98.0)
	take.position = Vector2(wide.x - 124.0, wide.y - 244.0)
	cancel.position = Vector2(wide.x - 124.0, 96.0)
	crosshair.position = wide / 2.0
	for text: Label in [_title, _body]:
		text.size = Vector2(wide.x - 40.0, 40)
		text.autowrap_mode = TextServer.AUTOWRAP_WORD
	_title.position = Vector2(20, 26)
	_body.position = Vector2(20, 62)


func _draw_panel() -> void:
	if not _bag_panel.visible:
		return
	var step := ItemSlot.SIDE + GAP
	var box := StyleBoxFlat.new()
	box.bg_color = Color(INK, 0.86)
	box.set_corner_radius_all(14)
	_root.draw_style_box(box, Rect2(_root.size.x / 2.0 - step * 3.0 - 14.0, _root.size.y - 536.0, step * 6.0 + 20.0, step * 4.0 + 72.0))
	label(_root, "Bag. Drag things out to put them down.", Vector2(_root.size.x / 2.0 - step * 3.0, _root.size.y - 508.0), step * 6.0, 18, CREAM)


func _toggle_bag() -> void:
	open_panel(null if _bag_panel.visible else _bag_panel)


# --- Slots --------------------------------------------------------------------

func _on_slot_tapped(slot: ItemSlot) -> void:
	var inventory := Inventory.current
	var thing := inventory.slots[slot.index]
	if slot.index < Inventory.HOTBAR:
		inventory.select(slot.index)
		thing = inventory.held()
	elif thing:
		# A tap in the bag brings it to a free place on the hotbar.
		var free := inventory.slots.find(null)
		if free >= 0 and free < Inventory.HOTBAR:
			inventory.swap(slot.index, free)
	if thing:
		say(thing.facts.name, thing.about())


func _on_slot_dragged(slot: ItemSlot, at: Vector2) -> void:
	_ghost.texture = ItemIcons.current.icon(Inventory.current.slots[slot.index])
	_ghost.position = at - _ghost.size / 2.0
	_ghost.visible = true


func _on_slot_dropped(slot: ItemSlot, at: Vector2) -> void:
	_ghost.visible = false
	for other in slots:
		if other.is_visible_in_tree() and other.get_global_rect().grow(GAP / 2.0).has_point(at):
			Inventory.current.swap(slot.index, other.index)
			return
	put_down.emit(slot.index)


# --- Fingers ------------------------------------------------------------------

func _input(event: InputEvent) -> void:
	if event is InputEventScreenTouch:
		if event.pressed:
			var zone := _zone_at(event.position)
			if zone:
				_fingers[event.index] = zone
				zone.touch_down(event.position)
			if zone or page:
				get_viewport().set_input_as_handled()
		elif _fingers.has(event.index):
			var zone := _fingers[event.index]
			_fingers.erase(event.index)
			zone.touch_up(event.position)
			get_viewport().set_input_as_handled()
	elif event is InputEventScreenDrag and _fingers.has(event.index):
		_fingers[event.index].touch_move(event.position)
		get_viewport().set_input_as_handled()


func _zone_at(at: Vector2) -> TouchZone:
	# A palm that comes down while a finger drags something does nothing.
	if page and page.sheet.carrying():
		return null
	var zones := (page if page else _root).find_children("*", "TouchZone", true, false)
	zones.reverse()
	for zone: TouchZone in zones:
		if zone.is_visible_in_tree() and zone.get_global_rect().grow(4.0).has_point(at) and not _fingers.values().has(zone):
			return zone
	return null


func _lift_fingers() -> void:
	var held := _fingers.duplicate()
	_fingers.clear()
	for zone: TouchZone in held.values():
		if zone is RoundButton:
			zone.touch_up(Vector2.ZERO)
