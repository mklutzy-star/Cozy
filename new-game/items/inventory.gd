class_name Inventory
extends Node
## What the detective carries: 8 hotbar slots, then 24 in the bag.

signal changed

const HOTBAR := 8
const SIZE := 32

static var current: Inventory

var slots: Array[Thing] = []
var selected := -1


func _enter_tree() -> void:
	current = self
	slots.resize(SIZE)


func held() -> Thing:
	return slots[selected] if selected >= 0 else null


## The first thing carried with this id, or that helps this spell.
func find(id: String) -> Thing:
	for thing in slots:
		if thing and (thing.id == id or thing.facts.get("helps", "") == id):
			return thing
	return null


## Takes a thing out of the world. False if there is no room.
func take(thing: Thing) -> bool:
	if thing.facts.has("most"):
		for mine in slots:
			if mine and mine.id == thing.id and mine.count + thing.count <= int(mine.facts.most):
				mine.count += thing.count
				mine.weigh()
				Matter.current.remove(thing)
				changed.emit()
				return true
	var free := slots.find(null)
	if free < 0:
		return false
	thing.outline(false)
	thing.freeze = false
	thing.stuck = 0.0
	thing.came_from = thing.global_position
	thing.story = "This is where you picked it up."
	thing.get_parent().remove_child(thing)
	slots[free] = thing
	changed.emit()
	return true


func select(slot: int) -> void:
	selected = -1 if slot == selected or slots[slot] == null else slot
	changed.emit()


func swap(from: int, to: int) -> void:
	var held_now := held()
	var moved := slots[from]
	slots[from] = slots[to]
	slots[to] = moved
	# The hand keeps hold of the same thing if it is still on the hotbar.
	selected = slots.find(held_now) if held_now else -1
	if selected >= HOTBAR:
		selected = -1
	changed.emit()


## Takes a thing out of its slot, ready to be put in the world.
func let_go(slot: int) -> Thing:
	var thing := slots[slot]
	slots[slot] = null
	if slot == selected:
		selected = -1
	changed.emit()
	return thing


## Removes a thing that has been used up.
func lose(thing: Thing) -> void:
	var slot := slots.find(thing)
	if slot >= 0:
		let_go(slot)
	Matter.current.remove(thing)


## The first bottle that still has ink in it.
func ink() -> Thing:
	for thing in slots:
		if thing and thing.id == "ink" and thing.dips > 0:
			return thing
	return null


## Making a spell takes a dip of ink. An empty bottle can be filled again.
func use_dip() -> void:
	ink().dips -= 1
	changed.emit()
