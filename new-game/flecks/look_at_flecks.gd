extends SceneTree
## A bare lawn with a wall, to look at effects without opening the town. Ready in a second.
## Saves twelve pictures for each second:
##     godot --path . --resolution 560x440 -s res://flecks/look_at_flecks.gd -- /tmp/out "hit ice" "fly fire@1.0@1.0@fly"
## After the name, with an @ between: seconds, how big, and how: "fly" moves it along, "to"
## joins two places, "wall" plays it on the wall, "side" turns it a quarter, "far" and "high"
## move the camera.

const WALL := 2.44

var _eye := Camera3D.new()


func _initialize() -> void:
	var asked := OS.get_cmdline_user_args()
	DirAccess.make_dir_recursive_absolute(asked[0])
	var world := WorldEnvironment.new()
	world.environment = Environment.new()
	world.environment.background_mode = Environment.BG_COLOR
	world.environment.background_color = Color(0.62, 0.74, 0.84)
	world.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	world.environment.ambient_light_color = Color(0.8, 0.8, 0.85)
	root.add_child(world)
	_box(Vector3(14, 0.1, 14), Vector3(0, -0.05, 0), Color(0.38, 0.41, 0.19))
	_box(Vector3(0.3, 2.6, 5.0), Vector3(WALL + 0.16, 1.3, 1.5), Color(0.86, 0.82, 0.74))
	_box(Vector3(0.3, 2.6, 3.4), Vector3(WALL + 0.16, 1.3, -3.2), Color(0.36, 0.30, 0.27))
	var sun := DirectionalLight3D.new()
	sun.rotation = Vector3(-0.9, 0.7, 0)
	root.add_child(sun)
	root.add_child(_eye)
	_eye.fov = 40
	await process_frame
	for one in asked.slice(1):
		var facts := one.split("@")
		await _film(asked[0], facts[0], float(facts[1]) if facts.size() > 1 else 1.0, float(facts[2]) if facts.size() > 2 else 1.0, facts[3] if facts.size() > 3 else "")
	quit()


func _box(size: Vector3, at: Vector3, color: Color) -> void:
	var part := MeshInstance3D.new()
	part.mesh = BoxMesh.new()
	(part.mesh as BoxMesh).size = size
	var skin := StandardMaterial3D.new()
	skin.albedo_color = color
	part.material_override = skin
	part.position = at
	root.add_child(part)


func _film(out: String, what: String, seconds: float, big: float, how: String) -> void:
	_eye.look_at_from_position(Vector3(-11.0 if how == "far" else -6.0, 1.8, 0.3), Vector3(0, 1.9 if how == "high" else 1.1, 0.3))
	Flecks.set_clock(100.0)
	var made: Flecks
	match how:
		"wall":
			_eye.look_at_from_position(Vector3(-1.6, 1.9, -1.6), Vector3(WALL, 1.2, 1.2))
			made = Flecks.burst(what, Vector3(WALL, 1.2, 1.2), big, Vector3.LEFT)
		"to":
			made = Flecks.between(what, Vector3(-0.4, 1.25, -2.4), Vector3(0, 0.15, 0.6), big)
		"side":
			made = Flecks.burst(what, Vector3.ZERO, big, Vector3.UP, Vector3.RIGHT)
		_:
			made = Flecks.burst(what, Vector3.ZERO, big)
	root.add_child(made)
	# What goes on has been going on for a while.
	var from := 2.0 if FleckRecipes.goes_on(what) and how != "fly" else 0.0
	for n in int(seconds * Flecks.DRAWINGS):
		var t := n / Flecks.DRAWINGS
		Flecks.set_clock(100.0 + from + t)
		if how == "fly":
			made.going = Vector3(0, 2.2 - 9.8 * fmod(t, 0.75), 9.0)
			made.global_position = Vector3(-0.4, 1.15 + 2.2 * fmod(t, 0.75) - 4.9 * pow(fmod(t, 0.75), 2.0), -3.2 + 9.0 * fmod(t, 0.75))
		await process_frame
		root.get_texture().get_image().save_png("%s/%s_%02d.png" % [out, what.replace(" ", "_"), n])
		if not is_instance_valid(made):
			return
	made.free()
