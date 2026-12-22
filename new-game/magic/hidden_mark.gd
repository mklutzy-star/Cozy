class_name HiddenMark
extends MeshInstance3D
## One of the eight signs that somebody has drawn round the town in ink that can't be seen.
## It shows in the light of a spell, and only there.

## In front of which wall each of them is: a place, and the way from there to the wall.
const PLACES := {
	# By the smithy, the bath house, the windmill, the barn, the harbour light, the great
	# warehouse and the North Postern, and over the fireplace in the detective's own house,
	# next to a bookcase that is a door.
	"fire": [Vector3(390.38, 12.79, -44.83), Vector3(-0.052, 0, -0.999)],
	"water": [Vector3(161.52, 9.39, -16.19), Vector3(-0.986, 0, 0.17)],
	"wind": [Vector3(70.35, 14.9, -98.4), Vector3(-0.94, 0, -0.342)],
	"nature": [Vector3(79.56, 8.92, -59.74), Vector3(-0.906, 0, -0.423)],
	"light": [Vector3(131.5, 19.04, 126.93), Vector3(-1, 0, 0)],
	"dark": [Vector3(222.25, 4.61, 75.21), Vector3(0.997, 0, -0.082)],
	"earth": [Vector3(310, 15.63, -157.4), Vector3(-1, 0, 0)],
	"space": [Vector3(399.92, 13.7, 3.53), Vector3(-0.053, 0, 0.9986)],
}
const SIZE := 0.34
const THICK := 0.055
## How far from its place the wall can be, and how far off the wall it is drawn.
const FAR := 6.0
const OFF := 0.012
## Seconds to show, and how long the ink takes to go again.
const SHOWS := 0.8
const GOES := 2.5
const FILE := "user://signs.json"

static var all: Array[HiddenMark] = []
## The ones that have been found, by element, also the last time the game was played.
static var found: Array = []
static var hud: Hud

var element := ""

var _shown := 0.0
var _paint := ShaderMaterial.new()


func _enter_tree() -> void:
	all.append(self)


func _exit_tree() -> void:
	all.erase(self)


## Puts them where they belong.
static func lay_out(world: Node3D, screen: Hud) -> void:
	hud = screen
	var kept: Variant = JSON.parse_string(FileAccess.get_file_as_string(FILE)) if FileAccess.file_exists(FILE) else null
	found = kept if kept is Array else []
	for id: String in PLACES:
		var from: Vector3 = PLACES[id][0]
		var wall := Matter.current.ray(from, from + (PLACES[id][1] as Vector3) * FAR, Matter.GROUND)
		if wall:
			var mark := HiddenMark.new()
			mark.element = id
			mark.transform = Transform3D(Basis.looking_at(-wall.normal), wall.position + wall.normal * OFF)
			world.add_child(mark)


func _ready() -> void:
	mesh = Shapes.glyph(PageMarks.strokes(element), SIZE, THICK)
	_paint.shader = load("res://magic/look/sign.gdshader")
	_paint.set_shader_parameter("color", PageMarks.color(element))
	_paint.set_shader_parameter("pale", PageMarks.color(element, "pale"))
	material_override = _paint
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	visible = false


func _process(delta: float) -> void:
	var lit := Shine.on(global_position)
	_shown = minf(_shown + delta / SHOWS, minf(lit * 3.0, 1.0)) if lit > 0.02 else maxf(_shown - delta / GOES, 0.0)
	visible = _shown > 0.0
	_paint.set_shader_parameter("shown", _shown)
	if _shown > 0.9 and not found.has(element):
		_be_found()


func _be_found() -> void:
	found.append(element)
	var file := FileAccess.open(FILE, FileAccess.WRITE)
	if file:
		file.store_string(JSON.stringify(found))
	hud.say("A sign in hidden ink", "The sign of %s. Somebody who knew the craft left it here. You have found %d of %d." % [element, found.size(), PLACES.size()])
