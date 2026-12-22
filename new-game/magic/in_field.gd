class_name InField
extends RefCounted
## What a force field does with what is in it. The skin keeps the rest of the world out, and
## everything in Ball.DOES that needs a field and goes on all the time has a function of the
## same name in here. The symbols that change a field are at the end.

const WORKS: Array[String] = ["boiler", "held_water", "air", "still", "pocket", "unseen"]
## Seconds until a boiler bursts.
const BOILS := 6.0
## How many things go into a pocket.
const MOST_IN := 8
## Into how many drops its water breaks up at most.
const MOST_DROPS := 60
## How fast a thing rises in a column, and how far below its top it hangs.
const FLOATS_UP := 1.6
const UNDER_TOP := 0.35
## How much of the detective is still to be seen in there.
const GHOST := 0.45

## The fields that have swallowed something, the newest last.
static var pockets: Array[InField] = []

var field: SpellField
## What the spell is made of. The balls themselves can be gone before their field is.
var ball: Ball

var _age := 0.0
var _due := 0.0
## What stands still in mid-air, and how it was going: [speed, spin].
var _held: Dictionary[Thing, Array] = {}
var _swallowed: Array[Thing] = []
## What another pocket has handed over. It doesn't go in again.
var _refused: Array[Thing] = []
var _hidden: Array[Thing] = []
## How much water it holds up.
var _litres := 0.0
var _is_dry := false
var _is_ghost := false


func _init(of: SpellField) -> void:
	field = of
	ball = of.ball.ball
	if _can("still"):
		Matter.current.water.stopped.append(field)
	if _can("pocket"):
		_take_over()
		pockets.append(self)


func _can(id: String) -> bool:
	return ball.can(id)


func go(delta: float) -> void:
	_age += delta
	ball = field.ball.ball
	for id in WORKS:
		if _can(id):
			call("_" + id, delta)
	var orders := field.group.orders
	if is_instance_valid(field.ball.stuck_in) and field.ball.stuck_in is Thing:
		_hold(field.ball.stuck_in)
	elif orders.up > 1 and orders.across == 1 and orders.along == 1 and field.has_body():
		_carry_up(delta)
	if orders.area > 0:
		_drive_out(PagePlan.reach(orders))


func stop() -> void:
	pockets.erase(self)
	Matter.current.water.stopped.erase(field)
	for thing: Variant in _held:
		if is_instance_valid(thing) and thing.is_inside_tree():
			thing.freeze = false
			thing.sleeping = false
			thing.linear_velocity = _held[thing][0]
			thing.angular_velocity = _held[thing][1]
	_held.clear()
	if _litres > 0.0 and not _can("boiler"):
		_spill()
	_give_back(_swallowed, field.global_position)
	for thing: Variant in _hidden:
		if is_instance_valid(thing):
			thing.look.visible = true
	if _is_ghost:
		field.cast.player.model.fade(0.0)
	if _is_dry:
		Matter.current.keep_dry(Vector3.ZERO, 0.0)


# --- What is in it ------------------------------------------------------------------------

## Fire under water with no way out for the steam. It swells and shakes, and then it bursts.
func _boiler(delta: float) -> void:
	var hot := minf(_age / BOILS, 1.0)
	field.puffed = 1.0 + 0.12 * hot + 0.035 * hot * hot * sin(_age * 41.0)
	if field.skin:
		field.skin.paint.set_shader_parameter("hot", hot)
	_due += delta * (1.0 + 8.0 * hot * hot)
	if _due > 1.0:
		_due = 0.0
		var way := Vector3(randf_range(-1, 1), randf_range(-0.3, 1), randf_range(-1, 1)).normalized()
		var leak := Shapes.sparks(field.on_skin(field.global_position + way * field.half.length()), Color("eef3f6"), 9, 1.6 + 3.0 * hot, 0.4, 0.05 + 0.05 * hot, -1.0)
		leak.direction = way
		leak.spread = 12.0
		field.cast.world.add_child(leak)
	if _age >= BOILS:
		var those := field.balls.duplicate()
		field.leave()
		for one: SpellBall in those:
			field.cast.burst(one, {position = one.global_position, normal = Vector3.UP, collider = null})


## Water with nothing round it. They swim up it, and wood floats in it.
func _held_water(_delta: float) -> void:
	_litres = ball.strength("soak", field.ball.size, field.ball.power) * field.balls.size()
	var player := field.cast.player
	if field.holds(player.global_position + Vector3.UP * 1.05):
		player.swim()
	for thing in Matter.current.things:
		if thing.is_inside_tree() and not thing.freeze and field.holds(thing.middle()):
			Matter.current.float_in(thing, field.top_at(thing.middle()))
			if thing.lit or thing.burning >= 0.0:
				Matter.current.douse(thing)


## Nothing holds it any more.
func _spill() -> void:
	var drops := clampi(roundi(_litres), 8, MOST_DROPS)
	var core := field.half - Vector3.ONE * field.bend * 0.5
	for n in drops:
		var at := Vector3(randf_range(-1, 1), randf_range(-1, 1), randf_range(-1, 1)) * core
		Matter.current.water.add_drop(field.global_transform * at, Vector3.ZERO, _litres / drops)


## An air pocket on the bed of the sea. One that they are in goes with them: that is Bubble.
func _air(_delta: float) -> void:
	if field.half.x < SpellField.ROOM or field.balls.size() > 1 or field.cast.player.bubble:
		return
	_is_dry = true
	Matter.current.keep_dry(field.global_position, field.half.x)


## Time stands still for whatever touches it, until the spell is over.
func _still(delta: float) -> void:
	for thing in Matter.current.things:
		if thing.is_inside_tree() and not thing.freeze and field.away(thing.middle()) < thing.half_size() * 0.6 + 0.08 + thing.linear_velocity.length() * delta:
			_hold(thing)


func _hold(thing: Thing) -> void:
	if _held.has(thing):
		if not thing.freeze and thing.is_inside_tree():
			# Somebody has had it in their hand since.
			_held.erase(thing)
		return
	if thing.freeze:
		return
	_held[thing] = [thing.linear_velocity, thing.angular_velocity]
	thing.freeze = true
	field.touched(field.on_skin(thing.middle()), 0.8)


## Whatever touches it goes in, and stays in there until the spell is over or another pocket
## opens.
func _pocket(_delta: float) -> void:
	for thing: Thing in Matter.current.things.duplicate():
		if _swallowed.size() >= MOST_IN:
			return
		if not thing.is_inside_tree() or thing.freeze or _refused.has(thing) or thing.mass > field.strength():
			continue
		if field.away(thing.middle()) < thing.half_size() * 0.6 + 0.1:
			_swallow(thing)


func _swallow(thing: Thing) -> void:
	_swallowed.append(thing)
	thing.outline(false)
	thing.freeze = true
	thing.collision_layer = 0
	field.touched(field.on_skin(thing.middle()), 1.0)
	var gulp := thing.create_tween().set_parallel().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	gulp.tween_property(thing.look, "scale", Vector3.ONE * 0.02, 0.3)
	gulp.tween_property(thing, "global_position", field.global_position, 0.3)
	gulp.chain().tween_callback(func() -> void:
		if thing.is_inside_tree() and thing.freeze:
			thing.get_parent().remove_child(thing))


func _give_back(those: Array[Thing], at: Vector3) -> void:
	for n in those.size():
		var thing := those[n]
		if not is_instance_valid(thing) or thing.is_queued_for_deletion():
			continue
		thing.look.scale = Vector3.ONE
		if not thing.is_inside_tree():
			field.cast.market.add_child(thing)
		thing.collision_layer = Matter.BIG if thing.facts.has("big") else Matter.SMALL
		thing.freeze = false
		var out := Vector2.from_angle(TAU * n / those.size())
		thing.global_transform = Transform3D(Basis.IDENTITY, at + Vector3(out.x, 0.3, out.y) * (0.12 * those.size()))
		thing.linear_velocity = Vector3(out.x, 2.2, out.y)
		thing.sleeping = false
		thing.reset_physics_interpolation()
		thing.create_tween().tween_property(thing.look, "scale", Vector3.ONE, 0.3).from(Vector3.ONE * 0.05).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	those.clear()


## What the last pocket still holds comes out of this one.
func _take_over() -> void:
	if pockets.is_empty() or pockets[-1]._swallowed.is_empty():
		return
	var last := pockets[-1]
	_refused.assign(last._swallowed)
	_give_back(last._swallowed, field.global_position)


## Light goes round it. From outside there is nothing to see of what is in it, and only a
## ghost of the detective, so that you still know where they are.
func _unseen(_delta: float) -> void:
	var player := field.cast.player
	var looks_in := field.away(player.camera().global_position) > 0.0
	for thing in Matter.current.things:
		var hides := looks_in and thing.is_inside_tree() and field.holds(thing.middle())
		if hides != _hidden.has(thing):
			thing.look.visible = not hides
			if hides:
				_hidden.append(thing)
			else:
				_hidden.erase(thing)
	var ghost := looks_in and field.holds(player.global_position + Vector3.UP)
	if ghost != _is_ghost:
		_is_ghost = ghost
		player.model.fade(1.0 - GHOST if ghost else 0.0)


# --- What the symbols make of it -------------------------------------------------------------

## Raise: a column that carries up whatever is in it, and them too. They end up on top.
func _carry_up(delta: float) -> void:
	var player := field.cast.player
	var feet := player.global_position
	var top := field.global_position.y + field.half.y
	var off := feet - field.global_position
	var here := field.top_at(feet)
	if Vector2(off.x, off.z).length() < maxf(field.half.x, SpellField.TAKES) and feet.y < (here if here > -INF else top) - 0.1 and off.y > -field.half.y - 0.4:
		player.lift(SpellField.RISES)
		# A thin one takes them to its middle, so that they come out on top of it.
		player.move_and_collide(Vector3(-off.x, 0, -off.z).limit_length(delta))
	for thing in Matter.current.things:
		if thing.is_inside_tree() and not thing.freeze and thing.mass <= field.strength() and field.holds(thing.middle()):
			thing.sleeping = false
			var wanted := clampf((top - UNDER_TOP - thing.middle().y) * 3.0, -FLOATS_UP, FLOATS_UP)
			thing.apply_central_force(Vector3.UP * thing.mass * (9.8 + (wanted - thing.linear_velocity.y) * 8.0))


## Area: everything loose is driven out as far as it reaches, and kept out.
func _drive_out(reach: float) -> void:
	for thing in Matter.current.things:
		if not thing.is_inside_tree() or thing.freeze or _held.has(thing):
			continue
		var off := thing.middle() - field.global_position
		var away := field.away(thing.middle())
		if away > reach or away < 0.0 or absf(off.y) > reach + field.half.y:
			continue
		off.y = 0.0
		var out := off.normalized() if off.length() > 0.02 else Vector3.RIGHT
		var short := SpellField.DRIVES * minf((reach - away) * 1.5, 1.0) - thing.linear_velocity.dot(out)
		if short > 0.0:
			thing.sleeping = false
			thing.apply_central_impulse(out * minf(short, 0.6) * minf(thing.mass, field.strength() * 0.2))
