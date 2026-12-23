class_name FightMove
extends RefCounted
## A move with a weapon: a row of poses with a time for each, and a smooth way through
## them. It is written down in Weapons.

var name := ""
## Everything else that Weapons says about it.
var facts: Dictionary
var long := 0.0

var _times := PackedFloat32Array()
var _poses: Array[FightPose] = []
## How fast it passes each pose, in poses a second.
var _paces := PackedFloat32Array()


## `rest` is how the weapon is held before anything is said about it.
func _init(called: String, its_facts: Dictionary, rest: FightPose) -> void:
	name = called
	facts = its_facts
	var last := rest
	for words: Dictionary in facts.poses:
		last = last.copy().read(words)
		_times.append(words.at_time)
		_poses.append(last)
	long = _times[-1]
	for n in _times.size():
		if n == 0 or n == _times.size() - 1 or (facts.poses[n] as Dictionary).has("still"):
			_paces.append(0.0)
		else:
			# Between the paces on either side, and never so fast that it would turn back.
			_paces.append(2.0 / (_times[n + 1] - _times[n - 1]))


func pose_at(time: float) -> FightPose:
	var pose := FightPose.new()
	var n := clampi(_times.bsearch(time, false) - 1, 0, maxi(_times.size() - 2, 0))
	if _times.size() == 1 or time >= long:
		pose.mix(_poses[-1], 1.0)
		return pose
	var step := _times[n + 1] - _times[n]
	var s := clampf((time - _times[n]) / step, 0.0, 1.0)
	var share := s * s * (3.0 - 2.0 * s) + step * _paces[n] * s * (1.0 - s) * (1.0 - s) - step * _paces[n + 1] * s * s * (1.0 - s)
	pose.curve(_poses[maxi(n - 1, 0)], _poses[n], _poses[n + 1], _poses[mini(n + 2, _poses.size() - 1)], clampf(share, 0.0, 1.0))
	return pose
