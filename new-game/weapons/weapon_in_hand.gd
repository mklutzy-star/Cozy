class_name WeaponInHand
extends Node3D
## A weapon while somebody holds it, with parts that move. `works` in a FightPose says how
## far each of them has. What x, y and z stand for:
##   bow       how far it is drawn; 1 while there is an arrow; nothing
##   crossbow  how far back the string is; how far up the lever; how much the hand is on it
##   gun       how far back the hammer is; how far it is broken open; shots it has turned by
##   dagger    1 while it is held with the point down, out of the bottom of the hand
## The others have no such parts.

## The arrow lies this high above the middle of the grip. The string is this far behind it
## at rest, and this much further when the bow is fully drawn.
const NOCK := Vector3(0, 0.068, 0.15)
const DRAWS := 0.44
const RESTS_AT := Vector3(-0.017, 0.068, 0)
## Half the crossbow's string at rest, and how far back the catch holds it.
const MIDDLE := Vector3(0, 0.037, -0.338)
const SPANS := 0.258
const KNOB := Vector3(0, 0.0, 0.235)
const LIFTS := 1.6
const STRING_THICK := 0.0024
## From an arrow's middle, or a bolt's, to where the string goes in.
const ARROW_NOCK := 0.306
const BOLT_NOCK := 0.125

var id := ""

var _whole: MeshInstance3D
## The two halves of the string, and what lies on it.
var _strings: Array[MeshInstance3D] = []
var _shaft: MeshInstance3D
var _halves := Vector2.ZERO
var _tips: Array[Vector3] = []
var _drawn := -1.0


func _init(weapon: String, skin: Material) -> void:
	id = weapon
	_whole = ItemModels.in_parts(ItemModels.FROM_ARMS + weapon)
	add_child(_whole)
	if id in ["bow", "crossbow"]:
		_string_up()
	for part: MeshInstance3D in find_children("*", "MeshInstance3D", true, false):
		part.material_override = skin


## Moves the parts. `other_hand` is where the second hand is, seen from the weapon.
func work(works: Vector3, other_hand: Vector3) -> void:
	match id:
		"bow":
			_bend(works.x)
			_shaft.visible = works.y > 0.5
			var nock := nock_at(works.x) if works.x > 0.0 else other_hand
			var way := (RESTS_AT - nock).normalized()
			_shaft.transform = Transform3D(Basis.looking_at(way, Vector3.UP if absf(way.y) < 0.95 else Vector3.BACK), nock + way * ARROW_NOCK)
		"crossbow":
			_bend(works.x)
			_part("crossbow_lever").rotation.x = -LIFTS * works.y
			_shaft.visible = works.x > 0.95 and works.y < 0.35
			_shaft.position = MIDDLE + Vector3(0, 0.003, SPANS * works.x - BOLT_NOCK)
		"gun":
			_part("gun_hammer").rotation.x = 0.65 * works.x
			_part("gun_barrel").rotation.x = -1.25 * works.y
			_part("gun_cylinder").rotation.z = works.z * TAU / 6.0


## Puts the second hand on whatever it moves.
func guide(pose: FightPose) -> void:
	if id == "bow":
		pose.on = nock_at(pose.works.x) - pose.by
	elif id == "crossbow":
		var lever := _part("crossbow_lever").position
		var knob := lever + Basis(Vector3.RIGHT, -LIFTS * pose.works.y) * KNOB
		pose.on = Vector3.ZERO.lerp(knob, pose.works.z) - pose.by


static func nock_at(draw: float) -> Vector3:
	return NOCK + Vector3(0, 0, DRAWS * draw)


func _part(called: String) -> Node3D:
	return _whole.find_child(called, true, false)


# --- Strings ---------------------------------------------------------------------------

## Swaps the string for one in two halves, and lays an arrow or a bolt on it.
func _string_up() -> void:
	var old: MeshInstance3D = _part(id + "_string")
	var colour: Vector2 = old.mesh.surface_get_arrays(0)[Mesh.ARRAY_TEX_UV][0]
	old.free()
	for n in 2:
		var half := MeshInstance3D.new()
		half.mesh = _thread(colour)
		add_child(half)
		_strings.append(half)
	_shaft = ItemModels.in_parts(ItemModels.FROM_ARMS + ("arrow" if id == "bow" else "bolt"))
	add_child(_shaft)
	_tips = [_tip(0, 0.0), _tip(1, 0.0)]
	var middle := _pulled_to(0.0)
	_halves = Vector2(_tips[0].distance_to(middle), _tips[1].distance_to(middle))
	_bend(0.0)


## Three sides round a line from the origin to the top, one metre long.
func _thread(colour: Vector2) -> ArrayMesh:
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	for n in 3:
		var one := Vector3(cos(TAU * n / 3.0), 0, sin(TAU * n / 3.0))
		var two := Vector3(cos(TAU * (n + 1) / 3.0), 0, sin(TAU * (n + 1) / 3.0))
		for corner: Vector3 in [one, one + Vector3.UP, two, two, one + Vector3.UP, two + Vector3.UP]:
			tool.set_uv(colour)
			tool.set_uv2(Vector2.ZERO)
			tool.set_normal((one + two).normalized())
			tool.add_vertex(corner)
	return tool.commit()


func _pulled_to(share: float) -> Vector3:
	return nock_at(share) if id == "bow" else MIDDLE + Vector3(0, 0, SPANS * share)


## The string doesn't stretch, so the arms bend until their tips are close enough to it.
func _bend(share: float) -> void:
	if share == _drawn:
		return
	_drawn = share
	var middle := _pulled_to(share)
	for side in 2:
		var least := 0.0
		var most := 0.9
		for tries in 9:
			var by := (least + most) / 2.0
			if _tip(side, by).distance_to(middle) > _halves[side]:
				least = by
			else:
				most = by
		_tips[side] = _tip(side, least if share > 0.0 else 0.0)
		_lay(_strings[side], _tips[side], middle)


## Bends one arm by an angle at each of its joints, and gives where its tip is then.
func _tip(side: int, by: float) -> Vector3:
	if id == "crossbow":
		var arm := _part("crossbow_left" if side == 0 else "crossbow_right")
		arm.rotation.y = by if side == 0 else -by
		return arm.transform * (Vector3(-0.309 if side == 0 else 0.309, 0.002, 0.043))
	var way := 1.0 if side == 0 else -1.0
	var at := Vector3(0, way * 0.276, 0.0)
	var joint := _part("bow_up_3" if side == 0 else "bow_low_3")
	# The end of the last piece of the arm, which curves on a little.
	at.z = NOCK.z - _z_of(joint)
	while joint != _whole:
		joint.rotation.x = by * way
		at = joint.transform * at
		joint = joint.get_parent()
	return at


func _z_of(joint: Node3D) -> float:
	var z := 0.0
	while joint != _whole:
		z += joint.position.z
		joint = joint.get_parent()
	return z


func _lay(thread: MeshInstance3D, from: Vector3, to: Vector3) -> void:
	var way := to - from
	var side := way.cross(Vector3.RIGHT if absf(way.normalized().x) < 0.9 else Vector3.UP).normalized() * STRING_THICK
	thread.transform = Transform3D(Basis(side, way, side.cross(way.normalized())), from)
