extends SceneTree
## Starts the game as a player does: the menu with the church, a touch on Play, the bar,
## and then the game. Run with: godot --headless --path . -s tests/test_menu.gd
##
## Nothing of the game is named here but the menu, so that this can tell whether the menu
## comes up without the game having been read in.

## Scripts in the middle of the game. Whatever reads one of them in reads most of the rest.
const OF_THE_GAME := ["res://ui/hud.gd", "res://magic/book_print.gd", "res://magic/warm_up.gd", "res://magic/seven/line_cast.gd", "res://flecks/flecks.gd", "res://character/player.gd", "res://main.tscn"]

var _bad := 0
var _checks := 0


func _initialize() -> void:
	var first := ProjectSettings.get_setting("application/run/main_scene") as String
	check(first == "res://menu/menu.tscn", "the game starts with the menu (%s)" % first)
	var menu: Menu = (load(first) as PackedScene).instantiate()
	root.add_child(menu)
	current_scene = menu
	await _frames(5)
	var early := OF_THE_GAME.filter(func(path: String) -> bool: return ResourceLoader.has_cached(path))
	check(early.is_empty(), "the menu is there before any of the game has been read in %s" % [early])
	var view: MenuView = menu.get_child(0)
	var play := view.button()
	var screen := Rect2(Vector2.ZERO, root.get_visible_rect().size)
	check(screen.grow(-MenuView.BUTTON).has_point(play), "the Play button is on the screen, at %s" % play)
	check(Rect2(Vector2.ZERO, view.picture_size()).encloses(view.part_seen()), "the church covers the whole screen")
	# A touch beside the button does nothing, and neither does one that slides off it.
	_touch(play + Vector2(0, -260), true)
	_touch(play + Vector2(0, -260), false)
	_touch(play, true)
	_touch(play + Vector2(300, 0), false)
	await _frames(3)
	check(menu.step == Menu.Step.WAITING, "only a touch that ends on Play starts the game")
	_touch(play, true)
	await _frames(1)
	check(view.is_pressed, "the button shows that it is pressed")
	_touch(play, false)
	await _frames(1)
	check(menu.step == Menu.Step.READING, "a touch on Play starts to load the game")
	var last := 0.0
	var steps := {}
	var went_back := false
	var touched := false
	var began := Time.get_ticks_msec()
	while is_instance_valid(menu) and Time.get_ticks_msec() - began < 90000:
		went_back = went_back or menu.done < last
		last = menu.done
		steps[menu.step] = true
		if menu.step == Menu.Step.WARMING and not touched:
			# Under the church the game is there already. It must not hear of this.
			touched = true
			var before := _bag_is_open()
			_touch(_bag_button(), true)
			_touch(_bag_button(), false)
			await _frames(2)
			check(_bag_is_open() == before, "a touch during loading doesn't reach the game")
		await process_frame
	check(not is_instance_valid(menu), "the menu goes away in the end (%.1f s)" % ((Time.get_ticks_msec() - began) / 1000.0))
	check(not went_back, "the bar never goes back")
	check(is_equal_approx(last, 1.0), "the bar is full at the end (%.2f)" % last)
	for step: Menu.Step in [Menu.Step.READING, Menu.Step.WARMING, Menu.Step.OPENING]:
		check(steps.has(step), "it goes through %s" % (Menu.Step.keys()[step] as String).to_lower())
	check(current_scene != null and current_scene.name == "Main", "the game is what is running then")
	check(root.get_child_count() == 1, "and nothing else is left under the root (%d)" % root.get_child_count())
	if current_scene and current_scene.name == "Main":
		var getting_ready := get_nodes_in_group(Menu.GETTING_READY)
		check(not getting_ready.is_empty() and getting_ready.all(func(one: Node) -> bool: return (one.get(&"share") as float) >= 1.0), "every effect has been drawn once by then")
		var was := _bag_is_open()
		_touch(_bag_button(), true)
		_touch(_bag_button(), false)
		await _frames(3)
		check(_bag_is_open() != was, "after that the game hears touches again")
	# The menu has its own names for these, so that it need not read the game in.
	var hud := (load("res://ui/hud.gd") as Script).get_script_constant_map()
	var book := (load("res://magic/book_print.gd") as Script).get_script_constant_map()
	check(MenuView.CREAM == hud.CREAM and MenuView.INK == hud.INK and MenuView.NIGHT == hud.NIGHT and MenuView.SEA == hud.SEA, "the menu's colours are those of the game's buttons")
	check(MenuView.TYPE == book.TYPE and MenuView.HAND == book.HAND, "and its letters are the book's")
	print("%d checks, %d failed" % [_checks, _bad])
	quit(1 if _bad else 0)


func check(ok: bool, what: String) -> void:
	_checks += 1
	if not ok:
		_bad += 1
	print("   %s  %s" % ["ok    " if ok else "FAILED", what])


func _bag_is_open() -> bool:
	return (current_scene.get_node("Hud").get(&"_bag_panel") as Control).visible


func _bag_button() -> Vector2:
	return (current_scene.get_node("Hud").get(&"bag") as Control).get_global_rect().get_center()


func _touch(at: Vector2, is_down: bool) -> void:
	var touch := InputEventScreenTouch.new()
	touch.position = at
	touch.pressed = is_down
	root.push_input(touch, true)


func _frames(many: int) -> void:
	for n in many:
		await process_frame
