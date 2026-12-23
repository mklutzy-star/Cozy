class_name FrostFlowers
extends Left
## Flowers of ice. Sap that freezes splits its stem and comes out in ribbons, thinner than
## paper, that curl as they grow. These open in the ice where a spell has brought plants to
## it, and they are gone as soon as something warm comes near. See docs/research/leftovers.md.

## Petals of a flower, pieces of a petal, and how wide one is for its height.
const PETALS := 9
const PIECES := 7
const WIDE := 0.17
## Seconds from the first flower that opens to the last.
const OPEN_IN := 0.9
## They melt where it is this warm, in so many seconds.
const WARM := 0.3
const MELTS_IN := 1.6
const LOOKS_EVERY := 0.4
const DROPS := 9

var many := 9
var tall := 0.3
## They stand on ice that floats, and go when that does.
var on_water := false

var _skin := ShaderMaterial.new()
var _places := PackedVector3Array()
var _age := 0.0
var _since := 0.0


static func open_on(spot: Acts.Spot, with: Dictionary) -> bool:
	var ground := spot.below(3.0)
	if ground.is_empty():
		return false
	var there := Left.at_spot(ground.position, "frost flowers")
	if there:
		there.finish()
	var flowers := FrostFlowers.new()
	flowers.what = "frost flowers"
	flowers.many = roundi((with.many as float) * clampf(spot.reach / Cards.REACH, 1.0, 2.5))
	flowers.tall = with.tall
	flowers.reach = with.get("reach", 1.0) + maxf(spot.reach - Cards.REACH, 0.0)
	flowers.high = flowers.tall + 0.2
	flowers.on_water = Ice.holds(ground.position)
	flowers.caster = spot.caster
	flowers.position = ground.position
	spot.world.add_child(flowers)
	return true


func _begin() -> void:
	var dice := RandomNumberGenerator.new()
	dice.randomize()
	var tool := SurfaceTool.new()
	tool.begin(Mesh.PRIMITIVE_TRIANGLES)
	tool.set_smooth_group(-1)
	for n in many:
		# Spread evenly from the middle outwards, the tallest in the middle.
		var far := sqrt((n + 0.35) / many) * reach * 0.92
		var out := Vector2.from_angle(n * 2.4 + position.x) * far
		var at := Vector3(out.x, 0.0, out.y) + Vector3(dice.randf_range(-0.06, 0.06), 0.0, dice.randf_range(-0.06, 0.06))
		var hit := Matter.current.ray(global_position + at + Vector3.UP * 0.6, global_position + at + Vector3.DOWN * 0.8, Matter.GROUND | Matter.BIG)
		if hit.is_empty():
			continue
		at = hit.position - global_position
		_places.append(hit.position)
		_add_flower(tool, at, tall * dice.randf_range(0.7, 1.15) * (1.1 - 0.35 * far / reach), OPEN_IN * n / many, dice)
	tool.generate_normals()
	var part := MeshInstance3D.new()
	part.mesh = tool.commit()
	_skin.shader = load("res://magic/frost_flower.gdshader")
	part.material_override = _skin
	part.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(part)
	Matter.current.heated.connect(_on_heated)


## One flower: ribbons that lean out of its middle and curl over, some to the left and some
## to the right. UV2 is when it opens, and how far up it a corner is. CUSTOM0 is its foot.
func _add_flower(tool: SurfaceTool, foot: Vector3, high_up: float, opens: float, dice: RandomNumberGenerator) -> void:
	tool.set_custom_format(0, SurfaceTool.CUSTOM_RGB_FLOAT)
	tool.set_custom(0, Color(foot.x, foot.y, foot.z))
	for n in PETALS:
		var is_inner := n % 3 == 2
		var turn := TAU * n / PETALS + dice.randf_range(-0.25, 0.25)
		var out := Vector3(cos(turn), 0.0, sin(turn))
		var side := Vector3(-out.z, 0.0, out.x)
		var long := high_up * dice.randf_range(0.9, 1.25) * (0.75 if is_inner else 1.15)
		var lean := dice.randf_range(0.15, 0.35) if is_inner else dice.randf_range(0.5, 0.85)
		var curl := dice.randf_range(2.6, 4.4)
		var twist := dice.randf_range(-0.6, 0.6)
		var at := foot + out * high_up * 0.05
		var way := lean
		var before: Array[Vector3] = []
		for k in PIECES + 1:
			var share := float(k) / PIECES
			var wide := long * WIDE * (0.55 + 0.9 * share) * (1.0 if k < PIECES else 0.3)
			var across := (side + Vector3.UP * twist * share).normalized() * wide
			var row: Array[Vector3] = [at - across, at + across]
			if before:
				for corner: Array in [[before[0], 0.0, k - 1], [row[0], 0.0, k], [before[1], 1.0, k - 1], [row[0], 0.0, k], [row[1], 1.0, k], [before[1], 1.0, k - 1]]:
					tool.set_uv(Vector2(corner[1] as float, float(corner[2] as int) / PIECES))
					tool.set_uv2(Vector2(opens, float(n) / PETALS))
					tool.add_vertex(corner[0] as Vector3)
			before = row
			at += (out * sin(way) + Vector3.UP * cos(way)) * long / PIECES
			# It curls more towards its tip.
			way += curl / PIECES * share * 1.7


func _on_heated(at: Vector3) -> void:
	if at.distance_to(global_position) < reach + 0.4:
		finish()


func _process(delta: float) -> void:
	if Matter.current.paused:
		return
	_age += delta
	_skin.set_shader_parameter("now", _age)
	_since += delta
	if _since < LOOKS_EVERY or is_over:
		return
	_since = 0.0
	if Matter.current.warmth_at(global_position) > WARM or on_water and not Ice.holds(global_position):
		finish()


func _end() -> void:
	var goes := create_tween()
	goes.tween_method(func(share: float) -> void: _skin.set_shader_parameter("melted", share), 0.0, 1.0, MELTS_IN)
	goes.tween_callback(queue_free)
	for n in mini(DROPS, _places.size()):
		Matter.current.water.add_drop(_places[n] + Vector3.UP * tall * 0.6, Vector3.ZERO, 0.02)
