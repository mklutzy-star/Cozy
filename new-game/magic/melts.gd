class_name Melts
extends Node
## Goes with a loose thing of snow or ice. Beside a fire that melts in seconds, and otherwise
## it takes its time. It gets smaller, drips, and is gone, and its water lies there.

## Seconds that it lasts by itself, how many times as fast it goes right beside a fire, and
## how long it still has once something hot has touched it.
const STAYS := 150.0
const BY_FIRE := 16.0
const TOUCHED := 1.4
## It is seen to get smaller over this last share of its time.
const SHRINKS := 0.4
## Litres of water that it leaves, for each kilo that it weighs, and in how many drops.
const LEAVES := 0.16
const DROPS := 12

var _thing: Thing
var _left := STAYS
var _full := STAYS
var _dripped := 0


## From now on this melts, in so many times the usual time.
static func away(thing: Thing, times := 1.0) -> void:
	var melts := Melts.new()
	melts._thing = thing
	melts._left = STAYS * times
	melts._full = STAYS * times
	thing.add_child(melts)


func _ready() -> void:
	Matter.current.heated.connect(_on_heated)


func _on_heated(at: Vector3) -> void:
	if _thing.is_inside_tree() and _thing.gap_to(at) < 0.3:
		_left = minf(_left, TOUCHED)


func _physics_process(delta: float) -> void:
	if Matter.current.paused:
		return
	var at := _thing.middle()
	_left -= delta * (1.0 + BY_FIRE * Matter.current.warmth_at(at))
	var share := clampf(_left / minf(_full * SHRINKS, 8.0), 0.0, 1.0)
	_thing.mesh.scale = Vector3.ONE * lerpf(0.25, 1.0, share)
	while _dripped < roundi((1.0 - share) * DROPS):
		_dripped += 1
		var out := Vector2.from_angle(randf() * TAU) * _thing.half_size() * 0.5
		Matter.current.water.add_drop(at + Vector3(out.x, 0.0, out.y), Vector3.ZERO, (_thing.facts.kg as float) * LEAVES / DROPS)
	if _left <= 0.0:
		set_physics_process(false)
		_thing.get_parent().add_child(Flecks.burst("meltwater", at, 0.25))
		Matter.current.remove(_thing)
