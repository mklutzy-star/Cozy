extends Node
## Takes the picture of the church that the menu shows, and writes it to menu/church.jpg.
## Open tools/take_menu_picture.tscn and run that scene alone (Run Current Scene) after the
## church or the houses round it have changed. It shows nothing and closes when it has
## done, and the editor reads the new picture in when it is back in front.
##
## If the camera moves, change SPIRE, LANTERN and GATE in menu/menu_view.gd to where those
## three are in the new picture.

## Where the camera stands, on the street below the lychgate, how high its eye is, what it
## looks at and how wide it sees.
const STANDS := Vector2(258.5, -101.5)
const EYE := 1.7
const LOOKS_AT := Vector3(247.5, 27.0, -129.0)
const ANGLE := 66.0
## Wider than a tablet's screen needs, so that the menu can move about in it.
const SIZE := Vector2i(2048, 1280)
const FILE := "res://menu/church.jpg"
## Frames before the picture is taken, so that everything near the camera has been drawn.
const WAITS := 40


func _ready() -> void:
	# The game runs in a view of its own that is as big as the picture, whatever the size
	# of the screen is.
	var view := SubViewport.new()
	view.size = SIZE
	view.own_world_3d = true
	view.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	add_child(view)
	var game: Node3D = (load("res://main.tscn") as PackedScene).instantiate()
	view.add_child(game)
	# Nothing of the game's buttons, names or the detective belongs in it.
	for layer: CanvasLayer in game.find_children("*", "CanvasLayer", true, false):
		layer.visible = false
	for words: Label3D in game.find_children("*", "Label3D", true, false):
		words.visible = false
	var player: Player = game.get_node("Player")
	var island: Island = game.get_node("Island")
	var from := Vector3(STANDS.x, island.height_at(STANDS.x, STANDS.y) + EYE, STANDS.y)
	# Out of sight under the camera, and they don't fall from there.
	player.visible = false
	player.set_physics_process(false)
	player.global_position = from + Vector3.DOWN * 60.0
	var camera := Camera3D.new()
	camera.fov = ANGLE
	camera.far = 900.0
	game.add_child(camera)
	camera.look_at_from_position(from, LOOKS_AT)
	camera.make_current()
	for frame in WAITS:
		await get_tree().process_frame
	await RenderingServer.frame_post_draw
	var failed := view.get_texture().get_image().save_jpg(FILE, 0.92)
	print("Could not write %s" % FILE if failed else "The menu's picture is in %s" % FILE)
	get_tree().quit()
