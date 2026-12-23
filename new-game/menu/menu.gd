class_name Menu
extends CanvasLayer
## What is there before the game: the church on its hill, and a Play button. After Play a
## bar fills while the island and the town get ready behind the church, and when they are,
## the church gives way to the game.
##
## Getting ready has three steps, and the bar shows all of them. The island and the town
## are read from storage, which goes on in the background while the church still moves.
## Then they are set out, which takes a moment in which nothing can be drawn. Then every
## effect is drawn once (magic/warm_up.gd), so that the first spell doesn't stutter.
##
## Neither this script nor MenuView names anything of the game. If they did, the game's
## scripts would be read in before the menu could be shown, which is the wait that the
## menu is there to fill.
##
## The tests open main.tscn themselves, and so does anybody who runs that scene alone.

const GAME := "res://main.tscn"
## Whatever takes a while when the game starts joins this group and has a `share`, which
## says how far it has come, from 0 to 1. The church stays until all of them have done.
const GETTING_READY := &"getting_ready"
## How full the bar is when everything has been read, and when it has been set out.
const READ := 0.8
const SET_OUT := 0.88
## The longest that it waits for the effects, and how long the church takes to fade, in seconds.
const PATIENCE := 12.0
const FADES := 0.8
## Frames that the game is given before the church begins to fade, whatever else.
const AT_LEAST := 12

enum Step { WAITING, READING, SETTING_OUT, WARMING, OPENING, FAILED }

var step := Step.WAITING
## How full the bar is, from 0 to 1. It never goes back.
var done := 0.0

var _view: MenuView
var _is_down := false
var _since := 0.0
var _frames := 0


func _ready() -> void:
	# Over everything that the game draws.
	layer = 100
	_view = MenuView.new()
	_view.menu = self
	add_child(_view)


func _input(event: InputEvent) -> void:
	var touch := event as InputEventScreenTouch
	if step == Step.FAILED:
		# A touch anywhere tries again.
		if touch and not touch.pressed or event.is_action_pressed("ui_accept"):
			play()
	elif step == Step.WAITING:
		if touch and touch.pressed:
			_is_down = _view.is_on_play(touch.position)
			_view.is_pressed = _is_down
		elif touch:
			if _is_down and _view.is_on_play(touch.position):
				play()
			_is_down = false
			_view.is_pressed = false
		elif event.is_action_pressed("ui_accept"):
			play()
	# Nothing in the game hears of a touch until the church has gone.
	get_viewport().set_input_as_handled()


## Begins to get the game ready. The church stays until it is.
func play() -> void:
	if step != Step.WAITING and step != Step.FAILED:
		return
	done = 0.0
	if ResourceLoader.load_threaded_request(GAME, "PackedScene", true) == OK:
		step = Step.READING
	else:
		step = Step.FAILED


func _process(delta: float) -> void:
	_since += delta
	match step:
		Step.READING:
			var read := []
			match ResourceLoader.load_threaded_get_status(GAME, read):
				ResourceLoader.THREAD_LOAD_IN_PROGRESS:
					_fill(READ * (read[0] as float))
				ResourceLoader.THREAD_LOAD_LOADED:
					_fill(READ)
					step = Step.SETTING_OUT
					_set_out()
				_:
					step = Step.FAILED
		Step.WARMING:
			_frames += 1
			var how_ready := _how_ready()
			_fill(SET_OUT + (1.0 - SET_OUT) * how_ready)
			if (how_ready >= 1.0 or _since > PATIENCE) and _frames >= AT_LEAST:
				_fill(1.0)
				step = Step.OPENING
				_since = 0.0
		Step.OPENING:
			_view.modulate.a = 1.0 - smoothstep(0.0, FADES, _since)
			if _since >= FADES:
				queue_free()


func _fill(so_far: float) -> void:
	done = maxf(done, so_far)


## How far the slowest of those that are getting ready has come.
func _how_ready() -> float:
	var least := 1.0
	for one in get_tree().get_nodes_in_group(GETTING_READY):
		var share: Variant = one.get(&"share")
		if share is float:
			least = minf(least, share as float)
	return least


## Sets the game out under the church. That happens in one go, so the words that say so
## are drawn first.
func _set_out() -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	var read := ResourceLoader.load_threaded_get(GAME) as PackedScene
	if read == null:
		step = Step.FAILED
		return
	var game := read.instantiate()
	get_tree().root.add_child(game)
	get_tree().current_scene = game
	# Last under the root, so that it is the first to hear of a touch.
	get_tree().root.move_child(self, -1)
	_fill(SET_OUT)
	_since = 0.0
	_frames = 0
	step = Step.WARMING
