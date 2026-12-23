class_name BookInHand
extends Node
## The detective opens their book: they hold it in the left hand, the camera looks over
## their shoulder, and the pages cover the screen while everything else waits.

## How the left hand holds the open book.
const OPEN_BOOK := Transform3D(Basis(Vector3.RIGHT, 0.75), Vector3(0.103, 0.045, -0.011))

@export var player: Player
@export var hud: Hud

var book := OpenBook.new()

var _in_hand := MeshInstance3D.new()


func _ready() -> void:
	hud.add_child(book)
	book.closed.connect(close)
	_in_hand.mesh = ItemModels.mesh("book_open")
	_in_hand.material_override = ItemModels.material()
	_in_hand.transform = OPEN_BOOK
	_in_hand.visible = false
	player.model.left_hand.add_child(_in_hand)


func open() -> void:
	if hud.book:
		return
	player.busy = true
	player.model.stance = "read"
	player.model.right_hand.visible = false
	_in_hand.visible = true
	player.look_over_shoulder(true)
	Matter.current.paused = true
	hud.book = book
	book.open()


func close() -> void:
	book.close()
	hud.book = null
	Matter.current.paused = false
	_in_hand.visible = false
	player.model.right_hand.visible = true
	player.model.stance = ""
	player.busy = false
	player.look_over_shoulder(false)
