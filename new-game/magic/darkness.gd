class_name Darkness
extends Aura
## The dark that a spell spreads: a ball of it, black from outside and from inside. Lamps
## and fires in it give no light until it lifts. Nobody can see what is in there but
## whoever cast it, and they only while they are in it too.

## How much of it is left with other elements in the ball, and how dark that gets.
const MIXED := 0.6
const DUSK := 0.72
## How far from the detective a cloak of it reaches, and how much light it takes. They have
## to see where they are going.
const CLOAK := 1.5
const SHADE := 0.55
## How high the flames round it are at most, and as a share of how far it reaches. They
## stand this far apart, in metres.
const FLAMES := 0.9
const FLAME := 0.24
const APART := 1.9
## Seconds between two looks at which flames are in it.
const LOOKS := 0.2
## Drawn after everything else.
const LAST := 100

static var all: Array[Darkness] = []
## The flames that are hidden now.
static var _hushed: Array[Flame] = []

## False for what is only dusk, and lets lamps and fires shine.
var is_black := true

var _since_look := INF
var _part := MeshInstance3D.new()
var _paint := ShaderMaterial.new()
var _flames := 0.0
var _is_within := false
var _sees := 0.0


func _enter_tree() -> void:
	all.append(self)


func _exit_tree() -> void:
	all.erase(self)
	_hush()


func _ready() -> void:
	super()
	var box := BoxMesh.new()
	box.size = Vector3.ONE * 2.0
	_part.mesh = box
	_paint.shader = load("res://magic/look/darkness.gdshader")
	_paint.render_priority = LAST
	_part.material_override = _paint
	_part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_part.visible = false
	add_child(_part)


func _measure() -> void:
	reach = ball.strength("hide", size, power)
	is_black = ball.kinds() == 1
	var most := 1.0
	if not is_black:
		# Black flames and night flowers have to be seen in it.
		reach *= MIXED
		most = DUSK
	var piece := carrier as SpellBall
	if piece and piece.stuck_in is Thing:
		# An arrow of it only puts what it went into in the shade.
		reach = piece.stuck_in.half_size() * 1.6 + 0.12
		is_black = false
		most = DUSK
	elif piece and piece.group.how == "circle" and piece.group.circles == cast.player:
		reach = CLOAK * sqrt(power)
		is_black = false
		most = SHADE
	elif piece:
		reach += PageCast.edge(piece.group) - piece.group.radius
	_paint.set_shader_parameter("deep", sqrt(power) * maxf(4.0 / reach, 1.0))
	_paint.set_shader_parameter("most", most)
	_flames = minf(reach * FLAME, FLAMES)
	_paint.set_shader_parameter("many", floorf(TAU * reach / minf(APART, reach * 0.8)))


## True where it is too dark to see a hand.
static func covers(at: Vector3) -> bool:
	return all.any(func(one: Darkness) -> bool: return one.is_black and one.is_here(at))


func _go(delta: float) -> void:
	_since_look += delta
	if _since_look > LOOKS:
		_since_look = 0.0
		_hush()


## Flames in the dark can't be seen, and give no light. They burn on all the same.
static func _hush() -> void:
	for flame: Variant in _hushed:
		if is_instance_valid(flame) and not covers(flame.global_position):
			flame.visible = true
	_hushed = _hushed.filter(func(flame: Variant) -> bool: return is_instance_valid(flame) and not flame.visible)
	for flame in Flame.all:
		if flame.visible and flame.is_inside_tree() and covers(flame.global_position):
			flame.visible = false
			_hushed.append(flame)


func _process(delta: float) -> void:
	var big := now()
	_part.visible = big > 0.05
	_part.scale = Vector3.ONE * (big + _flames)
	_paint.set_shader_parameter("reach", big)
	_paint.set_shader_parameter("flames", _flames * sqrt(grown))
	var eye := get_viewport().get_camera_3d()
	if eye == null:
		return
	var off := (eye.global_position - global_position).abs()
	var within := maxf(off.x, maxf(off.y, off.z)) < big + _flames + 0.3
	if within != _is_within:
		_is_within = within
		_paint.shader = load("res://magic/look/darkness_within.gdshader" if within else "res://magic/look/darkness.gdshader")
	var chest := cast.player.global_position + Vector3.UP * 1.1
	_sees = move_toward(_sees, 1.0 if is_black and is_here(chest) else 0.0, delta * 2.5)
	_paint.set_shader_parameter("sees", _sees)
