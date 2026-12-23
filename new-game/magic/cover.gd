class_name Cover
extends Node3D
## Something that lies on the ground and on what stands there: snow, ash or dust. It comes
## from the middle outwards, every foot leaves its print in it, and it thins out in the end.
## Snow goes to water, sooner beside a fire.

## Seconds that each stays, before Longer.
const STAYS := {"snow": 120.0, "ash": 90.0, "dust": 60.0}
## The three tones that each is drawn in, as FleckRecipes has them: light, middle and dark.
const TONES := {"snow": ["snow", 1, 2, 4], "ash": ["soot", 2, 3, 5], "dust": ["sand", 2, 3, 5]}
## It is worked out in this many squares across.
const SIDE := 48
## It looks at what is underneath in this many places across.
const BLOCKS := 14
const MOST := 10
## Seconds that it takes to go, and how much faster beside a fire.
const GOES_IN := 9.0
const LOOKS_EVERY := 0.3
## What a foot leaves of it, from 0 to 1, and how big a foot is, in metres.
const PRESSED := 0.3
const SOLE := Vector2(0.075, 0.17)
## Litres of water that snow leaves for each square metre, and the most that it leaves.
const LEAVES := 1.2
const MOST_WATER := 9.0
const MELTS_IN := 14

static var all: Array[Cover] = []

var what := "snow"
## How thick it is, in metres, and how far it reaches.
var thick := 0.06
var reach := 1.5
## Seconds that it takes to come, and that it stays.
var comes_in := 1.5
var stays := 120.0

var _skin := ShaderMaterial.new()
var _picture := Image.create_empty(SIDE, SIDE, false, Image.FORMAT_R8)
var _texture: ImageTexture
var _grown := 0.0
var _worn := 0.0
## How much it wears off in a second. 0 while it lies still.
var _wears := 0.0
var _age := 0.0
var _since_look := 0.0
var _going := false
var _drops_left := 0


## Lays some, or more on what lies there already.
static func lay(at: Vector3, its_what: String, its_thick: float, its_reach: float, over: float, seconds: float) -> Cover:
	var there := at_spot(at, its_what)
	if there and there.reach > its_reach * 0.8:
		there.refresh(seconds)
		return there
	# One kind lies on a place at a time, and the newest wins.
	for other: Cover in all.duplicate():
		if other.global_position.distance_to(at) < maxf(other.reach, its_reach) * 0.7:
			other.go()
	var cover := Cover.new()
	cover.what = its_what
	cover.thick = its_thick
	cover.reach = its_reach
	cover.comes_in = maxf(over, 0.05)
	cover.stays = seconds
	cover.position = at
	Matter.current.add_child(cover)
	return cover


## What lies on a place, of this kind.
static func at_spot(at: Vector3, its_what: String) -> Cover:
	for cover in all:
		if cover.what == its_what and not cover._going and Vector2(at.x - cover.global_position.x, at.z - cover.global_position.z).length() < cover.reach * 0.85 and absf(at.y - cover.global_position.y) < 0.8:
			return cover
	return null


## Whether anything lies over a place, and hides what is small.
static func hides(at: Vector3) -> bool:
	return TONES.keys().any(func(its: String) -> bool: return at_spot(at, its) != null)


## A foot has come down here. Every cover that lies there keeps its print.
static func tread(at: Vector3, turned: Basis) -> void:
	for cover in all:
		if absf(at.y - cover.global_position.y) < 0.8 and Vector2(at.x - cover.global_position.x, at.z - cover.global_position.z).length() < cover.reach:
			cover._press(at, turned)


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	all.append(self)
	if all.size() > MOST:
		all[0].go()
	_picture.fill(Color.WHITE)
	_texture = ImageTexture.create_from_image(_picture)
	var tones: Array = TONES[what]
	_skin.shader = load("res://magic/cover.gdshader")
	_skin.set_shader_parameter("thick", _texture)
	_skin.set_shader_parameter("squares", float(SIDE))
	_skin.set_shader_parameter("seed", randf() * 40.0)
	_skin.set_shader_parameter("high", thick)
	for n in 3:
		var tone := Color((FleckRecipes.TONES[tones[0]] as Array)[tones[n + 1]] as String)
		_skin.set_shader_parameter(["light", "middle", "dark"][n], Vector3(tone.r, tone.g, tone.b))
	_show_it()
	var sheet := MeshInstance3D.new()
	sheet.mesh = Shapes.drape(global_position, Vector3.UP, reach, BLOCKS)
	sheet.material_override = _skin
	sheet.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(sheet)
	if what == "snow":
		Matter.current.heated.connect(_on_heated)


func _exit_tree() -> void:
	all.erase(self)


## More comes down on it: the prints fill in, and it stays from now.
func refresh(seconds: float) -> void:
	stays = seconds
	_age = 0.0
	_worn = 0.0
	_wears = 0.0
	_going = false
	_picture.fill(Color.WHITE)
	_texture.update(_picture)
	_show_it()


## All of it goes in this many seconds. Snow runs off as water.
func melt(seconds: float) -> void:
	if _going:
		return
	_going = true
	_wears = (1.0 - _worn) / maxf(seconds, 0.1)
	if what == "snow":
		_drops_left = MELTS_IN


## It thins out by itself.
func go() -> void:
	melt(GOES_IN if what == "snow" else 3.0)


func _on_heated(at: Vector3) -> void:
	if at.distance_to(global_position) < reach * 0.7:
		melt(GOES_IN / Matter.FIRE_THAWS * 2.0)


func _physics_process(delta: float) -> void:
	if Matter.current.paused:
		return
	_age += delta
	if _grown < 1.0:
		_grown = minf(_grown + delta / comes_in, 1.0)
		_show_it()
	if _age > stays:
		go()
	_since_look += delta
	if what == "snow" and not _going and _since_look > LOOKS_EVERY:
		_since_look = 0.0
		if Matter.current.warmth_at(global_position) > 0.4:
			go()
	if _wears > 0.0:
		_worn += _wears * delta
		_show_it()
		_drip()
		if _worn >= 1.0:
			queue_free()


## The snow that has gone lies there as water.
func _drip() -> void:
	while _drops_left > 0 and _worn > 1.0 - float(_drops_left) / MELTS_IN:
		_drops_left -= 1
		var out := Vector2.from_angle(randf() * TAU) * sqrt(randf()) * reach * 0.8
		Matter.current.water.add_drop(global_position + Vector3(out.x, 0.2, out.y), Vector3.ZERO, minf(PI * reach * reach * LEAVES, MOST_WATER) / MELTS_IN)


func _show_it() -> void:
	_skin.set_shader_parameter("grown", _grown)
	_skin.set_shader_parameter("worn", _worn)


## Presses the squares under a foot down.
func _press(at: Vector3, turned: Basis) -> void:
	var one := reach * 2.0 / SIDE
	var middle := Vector2(at.x - global_position.x, at.z - global_position.z)
	var ahead := Vector2(-turned.z.x, -turned.z.z).normalized()
	var out := ceili(SOLE.y / one) + 1
	var cell := Vector2i(((middle / (reach * 2.0) + Vector2(0.5, 0.5)) * SIDE).floor())
	var pressed := false
	for y in range(-out, out + 1):
		for x in range(-out, out + 1):
			var there := cell + Vector2i(x, y)
			if there.x < 0 or there.y < 0 or there.x >= SIDE or there.y >= SIDE:
				continue
			var off := (Vector2(there) + Vector2(0.5, 0.5)) * one - Vector2.ONE * reach - middle
			var along := off.dot(ahead) / SOLE.y
			var aside := off.dot(ahead.orthogonal()) / SOLE.x
			if along * along + aside * aside < 1.0:
				_picture.set_pixelv(there, Color(PRESSED, 0, 0))
				pressed = true
	if pressed:
		_texture.update(_picture)
