class_name ItemSlot
extends TouchZone

signal tapped(slot: ItemSlot)
signal dragged(slot: ItemSlot, at: Vector2)
signal dropped(slot: ItemSlot, at: Vector2)

const SIDE := 72.0

var index := 0
var _from := Vector2.ZERO
var _moving := false


func _init(slot := 0) -> void:
	super()
	index = slot
	size = Vector2.ONE * SIDE


func touch_down(at: Vector2) -> void:
	_from = at
	_moving = false


func touch_move(at: Vector2) -> void:
	if at.distance_to(_from) > 18.0 and Inventory.current.slots[index]:
		_moving = true
	if _moving:
		dragged.emit(self, at)


func touch_up(at: Vector2) -> void:
	if _moving:
		dropped.emit(self, at)
	else:
		tapped.emit(self)
	_moving = false
	queue_redraw()


func _draw() -> void:
	var thing := Inventory.current.slots[index]
	var chosen := thing != null and index == Inventory.current.selected
	var box := StyleBoxFlat.new()
	box.bg_color = Color(Hud.INK, 0.95) if chosen else Hud.NIGHT
	box.set_corner_radius_all(9)
	box.set_border_width_all(3 if chosen else 2)
	box.border_color = Hud.CREAM if chosen else Color(Hud.CREAM, 0.35)
	draw_style_box(box, Rect2(Vector2.ZERO, size))
	if thing == null:
		return
	draw_texture_rect(ItemIcons.current.icon(thing), Rect2(Vector2(5, 5), size - Vector2(10, 10)), false, Color(1, 1, 1, 0.3 if _moving else 1.0))
	var badge := thing.badge()
	if badge:
		draw_string_outline(Hud.font(), Vector2(4, size.y - 7), badge, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 10, 15, 5, Hud.INK)
		draw_string(Hud.font(), Vector2(4, size.y - 7), badge, HORIZONTAL_ALIGNMENT_RIGHT, size.x - 10, 15, Hud.CREAM)
