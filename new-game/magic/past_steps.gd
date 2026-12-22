class_name PastSteps
extends Node
## Remembers where the detective has walked in the last few minutes, for Keep
## company to show. Anybody else who walks the town can have one too.

const EVERY := 0.1
## Five minutes.
const MOST := 3000
## Anything newer than this is still "now".
const PAST := 60

@export var player: Player

var spots := PackedVector3Array()
var turns := PackedFloat32Array()
var speeds := PackedFloat32Array()
var _since := 0.0


func _physics_process(delta: float) -> void:
	if Matter.current.paused:
		return
	_since += delta
	if _since < EVERY:
		return
	_since = 0.0
	# Drop a minute at a time, not one step at a time.
	if spots.size() >= MOST + 600:
		spots = spots.slice(600)
		turns = turns.slice(600)
		speeds = speeds.slice(600)
	spots.append(player.global_position)
	turns.append(player.model.global_rotation.y)
	speeds.append(Vector2(player.velocity.x, player.velocity.z).length())


## The moment they last passed this close to a spot, or -1.
func find(at: Vector3, within: float) -> int:
	var best := -1
	var least := within
	for n in range(spots.size() - PAST, -1, -1):
		var away := spots[n].distance_to(at)
		if away < least:
			least = away
			best = n
		elif best >= 0 and away > within:
			break
	return best


func seconds_ago(moment: int) -> int:
	return int((spots.size() - moment) * EVERY)
