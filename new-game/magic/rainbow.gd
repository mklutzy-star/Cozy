class_name Rainbow
extends Left
## A bow of colours from under a rain cloud to something hidden. It draws itself from one
## end to the other, and gold comes up out of the ground where it ends. It is only light,
## so nothing touches it.

const STEPS := 72
## How high it goes, as a share of how far it reaches, and no less and no more than this.
const RISES := 0.5
const LOW := 2.3
const HIGH := 26.0
## How wide the band is in the middle, by how long the bow is, in metres. Its ends are
## narrower.
const WIDE := Vector2(0.45, 3.2)
const LONGEST := 120.0
## Seconds to draw itself, by the same, and to go.
const DRAWS_IN := Vector2(1.1, 2.4)
const GOES_IN := 1.2
## Metres from the middle of the cloud to its near end.
const STARTS := 0.6
## With nothing to find it is as small as this.
const ALONE := 3.2

var ends_at := Vector3.ZERO

var _skin := ShaderMaterial.new()
var _long := 0.0
var _gold: Flecks


## From under a cloud to whatever is hidden nearest. With nothing hidden near there it is a
## small one that ends nowhere.
static func draw_over(spot: Acts.Spot, clock: LastingSpell) -> bool:
	var cloud := Cloud.over(spot.at)
	var from := cloud.global_position if cloud else spot.at
	var ground := Matter.current.ray(from + Vector3.UP * 0.3, from + Vector3.DOWN * 8.0, Matter.GROUND)
	if ground:
		from = ground.position
	var found := Hidden.nearest(from)
	var bow := Rainbow.new()
	bow.what = "rainbow"
	bow.spell = clock
	bow.caster = spot.caster
	if found:
		bow.ends_at = found.at
		spot.say("A rainbow", found.words)
	else:
		var aside := (spot.caster.facing() if spot.caster else Vector3.FORWARD).cross(Vector3.UP)
		bow.ends_at = from + aside * ALONE
		from -= aside * ALONE
		spot.say("A rainbow", "It ends in the grass. Nothing is hidden near here.")
	var way := Vector3(bow.ends_at.x - from.x, 0.0, bow.ends_at.z - from.z)
	bow.position = from + way.normalized() * minf(STARTS, way.length() * 0.2)
	bow._gold = Flecks.lasting("rainbow end", bow.ends_at) if found else null
	spot.world.add_child(bow)
	return true


func tags() -> Array:
	return []


func holds(_at: Vector3) -> bool:
	return false


func most() -> int:
	return 2


func _begin() -> void:
	var to := ends_at - position
	var share := clampf(to.length() / LONGEST, 0.0, 1.0)
	var wide := lerpf(WIDE.x, WIDE.y, share)
	_skin.shader = load("res://magic/rainbow.gdshader")
	var tones := PackedVector3Array()
	for tone: String in FleckRecipes.TONES.rainbow:
		var color := Color(tone)
		tones.append(Vector3(color.r, color.g, color.b))
	_skin.set_shader_parameter("tones", tones)
	_skin.set_shader_parameter("wide", wide)
	_skin.set_shader_parameter("drawn", 0.0)
	var part := MeshInstance3D.new()
	part.mesh = _bow(to)
	_skin.set_shader_parameter("full_length", _long)
	part.material_override = _skin
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	part.custom_aabb = part.mesh.get_aabb().grow(wide)
	add_child(part)
	var draws := create_tween()
	draws.tween_property(_skin, "shader_parameter/drawn", _long + 1.0, lerpf(DRAWS_IN.x, DRAWS_IN.y, share)).from(0.0).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	if _gold:
		draws.tween_callback(_strike_gold)


func _strike_gold() -> void:
	add_child(_gold)
	var glow := Glow.new(Color("ffd24a"), 0.9, 3.5)
	glow.position = ends_at - position + Vector3.UP * 0.5
	add_child(glow)


## It goes as it came, from the near end on.
func _end() -> void:
	var goes := create_tween()
	goes.tween_property(_skin, "shader_parameter/gone", _long + 1.0, GOES_IN).from(0.0)
	if _gold and _gold.is_inside_tree():
		_gold.finish()
	goes.tween_callback(queue_free)


## The line that it goes along, twice: UV.x is how far along it a place is, in metres, and
## UV.y which side of it. NORMAL is out of the bow and TANGENT along it. The shader makes a
## band of the two that always faces whoever looks.
func _bow(to: Vector3) -> ArrayMesh:
	var half := Vector2(to.x, to.z).length() * 0.5
	var tall := clampf(half * RISES * 2.0, LOW, HIGH)
	var way := Vector3(to.x, 0.0, to.z).normalized()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	var before := Vector3.ZERO
	for n in STEPS + 1:
		var turn := PI * n / STEPS
		var share := (1.0 - cos(turn)) * 0.5
		var at := way * half * 2.0 * share + Vector3.UP * (tall * sin(turn) + to.y * share)
		var along := (way * half * sin(turn) + Vector3.UP * (tall * cos(turn) + to.y * 0.5 * sin(turn))).normalized()
		var out := (-way * tall * cos(turn) + Vector3.UP * half * sin(turn)).normalized()
		_long += at.distance_to(before)
		before = at
		for side in 2:
			tool.set_uv(Vector2(_long, side))
			tool.set_normal(out)
			tool.set_tangent(Plane(along, 1.0))
			tool.add_vertex(at)
	return tool.commit()
