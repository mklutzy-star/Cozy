extends SceneTree
## Makes the ball of every mix there is, changes it in every way that a spell can, breaks
## it, and checks that everything goes away again. Run with a screen to see the cost too:
## godot --path . -s tests/test_looks.gd (or with --headless for the checks alone).

## More parts than this would make a wall of forty slow.
const MOST_PARTS := 9

var _bad := 0
var _checks := 0
var _stage := Node3D.new()


func _initialize() -> void:
	root.add_child(_stage)
	current_scene = _stage
	var camera := Camera3D.new()
	camera.position = Vector3(0, 0, 9)
	_stage.add_child(camera)
	await process_frame
	var before := _stage.get_child_count()
	for from in range(1, 256, 32):
		for bits in range(from, mini(from + 32, 256)):
			for apart: bool in [false, true]:
				_one(_mix(bits, apart), bits)
		await process_frame
	await _all_gone(before, "after the balls")
	for from in range(1, 256, 16):
		for bits in range(from, mini(from + 16, 256)):
			_shapes(_mix(bits, false), bits)
		await process_frame
	await _all_gone(before, "after the walls and the arrows")
	for from in range(1, 256, 32):
		for bits in range(from, mini(from + 32, 256)):
			var ball := _mix(bits, false)
			_stage.add_child(SpellLook.burst(ball, 0.25, Vector3(0, -1, 0), [Vector3.UP, Vector3.BACK, Vector3.FORWARD, Vector3.LEFT, Vector3.DOWN][bits % 5]))
			assert(SpellLook.skin_of_ring(ball) != null)
			var beam := SpellLook.beam(ball, 0.9 if ball.is_solid() else 0.2)
			_stage.add_child(beam)
			for long: float in [0.0, 0.4, 7.3, 21.0, 60.0]:
				beam.length = long
				check(beam.length > 0.0 and beam.length <= SpellBeam.MOST, "a beam of %s metres" % long)
			var carrier := Node3D.new()
			_stage.add_child(carrier)
			beam.reparent(carrier)
			beam.leave(0.05)
			beam.leave(0.05)
			carrier.queue_free()
		await process_frame
	await _all_gone(before, "after bursts, rings and beams")
	await _reactions(before)
	await _wall(before)
	print("%d checks, %d failed" % [_checks, _bad])
	quit(1 if _bad else 0)


func check(good: bool, what: String) -> void:
	_checks += 1
	if not good:
		_bad += 1
		if _bad < 20:
			printerr("failed: ", what)


func _mix(bits: int, apart: bool) -> Ball:
	var ball := Ball.of(Ball.ELEMENTS.filter(func(element: String) -> bool: return bits >> Ball.ELEMENTS.find(element) & 1))
	ball.apart = apart
	return ball


## What is drawn of it now, without what goes away at the end of this frame.
func _parts_of(look: Node) -> Array:
	return look.find_children("*", "GeometryInstance3D", true, false).filter(func(part: Node) -> bool:
		var node := part
		while node != look:
			if node.is_queued_for_deletion():
				return false
			node = node.get_parent()
		return true)


func _one(ball: Ball, bits: int) -> void:
	var name := ball.key()
	var look := SpellLook.new(ball, 0.25)
	_stage.add_child(look)
	var parts := _parts_of(look)
	check(parts.size() >= 1 and parts.size() <= MOST_PARTS, "%s has %d parts" % [name, parts.size()])
	for part: GeometryInstance3D in parts:
		check(part.material_override != null, name + " has a part without a material")
	check(look.find_children("*", "Light3D", true, false).is_empty(), name + " has a light of its own")
	check(look.glow >= 0.0 and look.glow <= 1.7, name + " glows too much")
	check((look.glow > 0.0) == ((ball.has("fire") or ball.has("light")) and not ball.has("dark")), name + " glows when it shouldn't, or doesn't when it should")
	# Another of the same shares everything with it.
	var twin := SpellLook.new(ball, 1.0)
	_stage.add_child(twin)
	var others := _parts_of(twin)
	check(others.size() == parts.size(), name + " and its twin differ")
	for n in mini(parts.size(), others.size()):
		check(parts[n].material_override == others[n].material_override, name + " doesn't share its materials")
	# It moves, grows, gets stronger, and turns into something else.
	look.arrow = bits % 2 == 0
	look.going = Vector3(0, 0, -30)
	look.radius = 1.7
	look.strong = bits % 4
	check(_parts_of(look).size() == parts.size() + int(bits % 4 > 0) + 1, name + " has no tail or no ring")
	look.going = Vector3.ZERO
	look.radius = 0.03
	look.ball = _mix(256 - bits, bits % 3 == 0)
	look.going = Vector3(2, 0, 0)
	check(_parts_of(look).size() >= 1, name + " is empty after it changed")
	look.leave(0.05)
	look.leave(0.05)
	# One goes out after the thing that carried it is gone.
	var carrier := Node3D.new()
	_stage.add_child(carrier)
	twin.reparent(carrier)
	twin.leave(0.05)
	carrier.queue_free()


## Every mix as a piece of a wall, wherever in the wall it is, as an arrow, and as a ball
## again.
func _shapes(ball: Ball, bits: int) -> void:
	var name := ball.key()
	var look := SpellLook.new(ball, 0.25)
	_stage.add_child(look)
	var as_ball := _parts_of(look).size()
	for where in 16:
		@warning_ignore("integer_division")
		look.stand_as(Vector3(1.9, 1.9, 1.9), Vector3(where % 4, where / 4, bits % 3) * 1.9, where & 1 > 0, where & 2 > 0, where & 4 > 0, where & 8 > 0)
		var parts := _parts_of(look)
		check(parts.size() >= 1 and parts.size() <= MOST_PARTS, "a piece of %s has %d parts" % [name, parts.size()])
		for part: GeometryInstance3D in parts:
			check(part.material_override != null, "a piece of %s has a part without a material" % name)
		check(look.form == SpellLook.Form.BLOCK, name + " is no piece of a wall")
	check(look.find_children("*", "Light3D", true, false).is_empty(), "a piece of %s has a light of its own" % name)
	look.strong = bits % 4
	look.radius = 1.1
	look.fly_as_arrow()
	look.going = Vector3(3, 2, -30)
	var flying := _parts_of(look)
	check(flying.size() >= 2 and flying.size() <= MOST_PARTS + 1, "an arrow of %s has %d parts" % [name, flying.size()])
	for part: GeometryInstance3D in flying:
		check(part.material_override != null or part is Trail3D, "an arrow of %s has a part without a material" % name)
	look.going = Vector3.ZERO
	look.strong = 0
	look.be_a_ball()
	check(look.form == SpellLook.Form.BALL, name + " is no ball again")
	check(_parts_of(look).size() == as_ball + 1, "%s has %d parts as a ball again, and had %d" % [name, _parts_of(look).size() - 1, as_ball])
	look.leave(0.05)


## Every mix meets every element, and each kind of burst that comes of that is made once.
## There is something to see each time, never more of it at once than a tablet can draw,
## and all of it goes away again.
func _reactions(before: int) -> void:
	var pairs := {}
	for bits in range(1, 256):
		var was := _mix(bits, false)
		for element: String in Ball.ELEMENTS:
			var came := Ball.of([element])
			var made := was.makes_with(came)
			var kind: String = LookReaction.SHOWN_AS.get(made[0], "ripple") if made else "nothing new"
			if not pairs.has(kind):
				pairs[kind] = [was, came, made]
	check(pairs.size() >= 17, "only %d kinds of burst are ever seen" % pairs.size())
	for kind: String in pairs:
		var made: Array[String] = pairs[kind][2]
		var shown: Node3D = null
		for tries in 600:
			shown = LookReaction.burst(pairs[kind][0], pairs[kind][1], made, 0.3, Vector3(0, 1, 0))
			if shown:
				break
			await physics_frame
		check(shown != null and shown.get_child_count() >= 2, "there is nothing to see for %s" % kind)
		if shown:
			_stage.add_child(shown)
	await _all_gone(before, "after the reactions")
	await physics_frame
	var at_once := 0
	for n in 40:
		var one := LookReaction.burst(Ball.of(["fire"]), Ball.of(["water"]), ["steam"], 0.3, Vector3.ZERO)
		if one:
			at_once += 1
			_stage.add_child(one)
	check(at_once > 0 and at_once <= LookReaction.MOST, "%d bursts in one tick" % at_once)
	await _all_gone(before, "after forty reactions at once")


func _all_gone(before: int, when: String) -> void:
	for n in 600:
		if _stage.get_child_count() <= before:
			break
		await process_frame
		if n % 10 == 9:
			await create_timer(0.05).timeout
	check(_stage.get_child_count() <= before, "%d things are left %s" % [_stage.get_child_count() - before, when])


## The most that one page can make: forty at once, as balls and as the pieces of a wall.
func _wall(before: int) -> void:
	for those: Array in [["fire"], ["earth"], ["earth", "nature"], ["water", "wind"], ["earth", "water", "nature", "wind"], Ball.ELEMENTS]:
		for as_pieces: bool in [false, true]:
			for n in 40:
				var look := SpellLook.new(Ball.of(those), 0.3)
				@warning_ignore("integer_division")
				var at := Vector3i(n % 8, n / 8, 0)
				look.position = (Vector3(at) - Vector3(3.5, 2.0, 0.0)) * 0.57
				if as_pieces:
					look.stand_as(Vector3.ONE * 1.9, look.position / 0.3, at.y == 4, at.y == 0, at.x == 0, at.x == 7)
				_stage.add_child(look)
			for n in 3:
				await process_frame
			if DisplayServer.get_name() != "headless":
				await RenderingServer.frame_post_draw
				print("40 %s of %s: %d draw calls, %d triangles" % ["pieces" if as_pieces else "balls", "+".join(those), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_DRAW_CALLS_IN_FRAME), RenderingServer.get_rendering_info(RenderingServer.RENDERING_INFO_TOTAL_PRIMITIVES_IN_FRAME)])
			for look: Node in _stage.get_children():
				if look is SpellLook:
					look.leave(0.05)
			await _all_gone(before, "after a wall of " + "+".join(those))
