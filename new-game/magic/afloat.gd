class_name Afloat
extends Node3D
## A stone that a spell has raised, lifted all out of the ground so that it hangs a little
## above it. It bobs, and it can turn. Whoever stands on it goes along, and so does the iron
## that sticks to it. When its time is up it settles where it was.

## Seconds to come out of the ground, and to go back into it.
const UP_IN := 1.1
const DOWN_IN := 1.4
## How far it bobs, in metres, and seconds from one time to the next.
const BOBS := 0.02
const EVERY := 2.8
## How deep a stone stands in the ground, and how far its belly hangs below that.
const ROOTED := 0.3
const BELLY := 0.13

static var all: Array[Afloat] = []

var mound: Mound
## Metres from the ground to its belly.
var high := 0.12
var spell: LastingSpell
## What is seen to go on beneath it.
var under := ""
## How far round it is turned, for whatever turns it.
var yaw := 0.0

var _foot := Vector3.ZERO
var _up := 0.0
var _age := 0.0
var _going := false
var _belly: MeshInstance3D
var _beneath: Flecks


## What holds this stone up, or null if it stands on the ground.
static func on(stone: Mound) -> Afloat:
	for one in all:
		if one.mound == stone and not one._going:
			return one
	return null


## Lifts a stone out of the ground. One that hangs there already stays as long again.
static func raise(stone: Mound, spot: Acts.Spot, above: float, clock: LastingSpell) -> Afloat:
	var one := on(stone)
	if one:
		one.spell.renew(clock.lasts)
		return one
	one = Afloat.new()
	one.mound = stone
	one.high = above
	one.spell = clock
	one.under = "ripples" if spot.brings("water") else ""
	one.position = stone.position
	spot.world.add_child(one)
	return one


func _ready() -> void:
	all.append(self)
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	_foot = mound.position
	yaw = mound.rotation.y
	spell.join(self)
	spell.ended.connect(finish)
	# What grew on it held on to the ground.
	Growth.clear(_foot + Vector3.UP * mound.tall, mound.wide * 0.8)
	_belly = MeshInstance3D.new()
	_belly.mesh = _underside()
	_belly.material_override = mound.skin
	mound.add_child(_belly)
	add_child(Flecks.burst("dust", _foot + Vector3.UP * 0.05, clampf(mound.wide, 0.5, 1.5)))
	if under != "":
		_beneath = Flecks.lasting(under, _foot + Vector3.UP * 0.03, clampf(mound.wide * 1.2, 0.5, 2.0))
		add_child(_beneath)
	var up := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	up.tween_property(self, "_up", 1.0, UP_IN).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


func _exit_tree() -> void:
	all.erase(self)


## How far it is out of the ground when it hangs.
func rises() -> float:
	return ROOTED + BELLY + high


func _physics_process(delta: float) -> void:
	if Matter.current.paused:
		return
	# Split or sunk, there is nothing to hold up.
	if not is_instance_valid(mound) or not Mound.all.has(mound):
		_leave()
		return
	_age += delta
	var to := Transform3D(Basis(Vector3.UP, yaw), _foot + Vector3.UP * (rises() + BOBS * sin(_age * TAU / EVERY)) * _up)
	var by := to * mound.global_transform.affine_inverse()
	mound.carry(to)
	var magnet := MagnetStone.on(mound)
	if magnet:
		magnet.go_along(by)


## It settles, and stands in the ground again.
func finish() -> void:
	if _going:
		return
	_going = true
	if is_instance_valid(spell):
		spell.part(self)
	if _beneath:
		_beneath.finish()
	var down := create_tween().set_process_mode(Tween.TWEEN_PROCESS_PHYSICS)
	down.tween_property(self, "_up", 0.0, DOWN_IN).set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)
	down.tween_callback(_leave)


func _leave() -> void:
	if is_instance_valid(_belly):
		_belly.queue_free()
	queue_free()


## The stone ends in a flat ring where it went into the ground. This closes it from below,
## as rough as a stone is that has never been dug out.
func _underside() -> ArrayMesh:
	var sides := 9 if mound.wide < 2.0 else 13 if mound.wide < 4.0 else 17
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	var rings: Array[PackedVector3Array] = []
	for ring: Vector2 in [Vector2(1.0, 0.0), Vector2(0.62, 0.7)]:
		var points := PackedVector3Array()
		for n in sides:
			var out := mound.wide * ring.x * (1.0 + 0.07 * sin(n * 2.4)) * (1.0 if ring.y == 0.0 else 1.0 + 0.12 * sin(n * 4.1))
			points.append(Vector3(cos(TAU * n / sides) * out, -ROOTED - BELLY * ring.y * (1.0 + 0.3 * sin(n * 1.7)), sin(TAU * n / sides) * out))
		rings.append(points)
	var tip := Vector3(0.0, -ROOTED - BELLY, 0.0)
	for n in sides:
		var next := (n + 1) % sides
		for corner: Vector3 in [rings[0][n], rings[1][n], rings[0][next], rings[0][next], rings[1][n], rings[1][next], rings[1][n], tip, rings[1][next]]:
			tool.set_uv(Vector2(corner.x, corner.z))
			tool.add_vertex(corner)
	tool.generate_normals()
	return tool.commit()
