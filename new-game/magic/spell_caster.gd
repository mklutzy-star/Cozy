class_name SpellCaster
extends Node3D
## Draws spells and casts them. A drawn sheet is an item like any other. Cast,
## the ink burns through it and the effect begins where the crosshair was.

const SHEET := Vector2(0.2, 0.25)

@export var player: Player
@export var hud: Hud
@export var market: Market

var page := SpellPage.new()
var _sheet := MeshInstance3D.new()
var _sheet_skin := ShaderMaterial.new()


func _ready() -> void:
	page.visible = false
	hud.add_child(page)
	page.closed.connect(_stop_drawing)
	page.paper.mark_read.connect(_on_mark_read)
	page.paper.ring_closed.connect(_keep)
	page.paper.signs_read.connect(_on_signs_read)
	page.paper.hint.connect(hud.say)
	var quad := QuadMesh.new()
	quad.size = SHEET
	_sheet.mesh = quad
	_sheet_skin.shader = load("res://magic/burning_sheet.gdshader")
	_sheet.material_override = _sheet_skin
	_sheet.visible = false
	player.model.left_hand.add_child(_sheet)


func _process(_delta: float) -> void:
	if page.visible:
		player.model.pen = page.paper.pen.limit_length(1.2)


## Takes out a sheet and opens the page, if there is ink and paper.
func begin() -> void:
	var missing: Array[String] = []
	for id: String in ["ink", "paper"]:
		if Inventory.current.find(id) == null:
			missing.append(id)
	if not missing.is_empty():
		hud.say("You need " + " and ".join(missing), "Look on the market table.")
		return
	if Inventory.current.slots.find(null) < 0:
		hud.say("Your bag is full", "Make room for the spell first.")
		return
	player.busy = true
	player.model.stance = "write"
	_sheet_skin.set_shader_parameter("burn", 0.0)
	_sheet_skin.set_shader_parameter("element", SpellBook.SPELLS.size())
	_sheet_skin.set_shader_parameter("ink", null)
	_hold_sheet_in(player.model.left_hand)
	_sheet.transform = Transform3D(Basis.from_euler(Vector3(-0.35, 0, 0)), Vector3(0.09, -0.04, -0.1))
	_sheet.visible = true
	player.look_over_shoulder(true)
	Matter.current.paused = true
	hud.page = page
	page.open()
	hud.say("Draw a mark", "Then draw a ring around it. Tap a mark below to see it on the paper.")


func _on_mark_read(spell: String) -> void:
	var words: Dictionary = SpellBook.SPELLS[spell]
	hud.say("%s: %s" % [words.element, words.name], words.does + " Add a sign to change it, or draw the ring.")


func _on_signs_read(sign_name: String, count: int) -> void:
	var spell := page.paper.mark
	if SpellBook.SIGNED.has(spell + "+" + sign_name):
		var words := SpellBook.words(spell, sign_name)
		hud.say(words.name if count < 2 else "%s, %d signs" % [words.name, count], words.does + " Now draw the ring.")
	else:
		page.paper.forget_signs()
		hud.say("Nothing happens to the ink", "%s doesn't change %s yet." % [SignReader.NAMES[sign_name], SpellBook.SPELLS[spell].name])


func _stop_drawing() -> void:
	_close_page()
	_sheet.visible = false
	player.model.stance = ""
	player.busy = false
	player.look_over_shoulder(false)


func _close_page() -> void:
	page.visible = false
	hud.page = null
	Matter.current.paused = false
	player.model.pen = Vector2.ZERO


## The ring is closed: the drawn sheet goes into the bag, ready to cast.
func _keep() -> void:
	var signs := SignReader.strongest(page.paper.sign_strokes())
	var drawn := _make_spell(page.paper.mark, page.paper.strokes(), signs[0], signs[1])
	var words := SpellBook.words(page.paper.mark, signs[0])
	Inventory.current.use_sheet_and_dip()
	_stop_drawing()
	market.add_child(drawn)
	Inventory.current.take(drawn)
	var slot := Inventory.current.slots.find(drawn)
	if slot < Inventory.HOTBAR:
		Inventory.current.select(slot)
		hud.say(words.name, "Point the crosshair, hold Cast to aim, and let go. Or keep it for later.")
	else:
		hud.say(words.name, "It's in your bag. Tap it there to bring it to the hotbar.")


## A spell with its mark drawn perfectly, for testing.
func ready_made(spell: String, sign_name := "") -> Thing:
	var strokes: Array[PackedVector2Array] = []
	for line: PackedVector2Array in MarkReader.marks[spell]:
		strokes.append(line * Transform2D(0.0, Vector2.ONE * 0.6, 0.0, Vector2.ZERO))
	if sign_name:
		strokes.append_array(SignReader.model(sign_name))
	var ring := PackedVector2Array()
	for n in 49:
		ring.append(Vector2.from_angle(TAU * n / 48.0))
	strokes.append(ring)
	return _make_spell(spell, strokes, sign_name, 1)


## A drawn sheet as an item.
func _make_spell(spell: String, strokes: Array[PackedVector2Array], sign_name: String, power: int) -> Thing:
	var words := SpellBook.words(spell, sign_name)
	var ink := _ink_on_sheet(strokes)
	var drawn := Items.make("spell")
	drawn.facts.spell = spell
	drawn.facts.sign = sign_name
	drawn.facts.power = power
	drawn.facts.name = words.name
	drawn.note = words.does + " Hold Cast to aim, and let go to cast."
	drawn.skin = _sheet_skin.duplicate()
	drawn.skin.set_shader_parameter("ink", ImageTexture.create_from_image(ink))
	drawn.skin.set_shader_parameter("glow", words.color)
	drawn.skin.set_shader_parameter("element", SpellBook.SPELLS.keys().find(spell))
	drawn.skin.set_shader_parameter("burn", 0.0)
	drawn.mesh.mesh = _sheet.mesh
	drawn.mesh.material_override = drawn.skin
	drawn.picture = _picture(ink, words.color)
	drawn.home = player.global_position + Vector3.UP * 0.5
	return drawn


## Casts a drawn spell, and uses it up.
func cast(drawn: Thing, target: Dictionary) -> void:
	var spell: String = drawn.facts.spell
	var sign_name: String = drawn.facts.sign
	var power: int = drawn.facts.power
	var words := SpellBook.words(spell, sign_name)
	player.busy = true
	for name_of_it: String in ["ink", "glow", "element"]:
		_sheet_skin.set_shader_parameter(name_of_it, drawn.skin.get_shader_parameter(name_of_it))
	_sheet_skin.set_shader_parameter("burn", 0.0)
	_hold_sheet_in(player.model.right_hand)
	_sheet.transform = drawn.look.transform
	_sheet.visible = true
	Inventory.current.lose(drawn)
	hud.say(words.name)
	var way: Vector3 = target.at - player.global_position
	if Vector2(way.x, way.z).length() > 0.3:
		var turn := player.model.rotation.y
		create_tween().tween_property(player.model, "rotation:y", turn + angle_difference(turn, atan2(-way.x, -way.z)), 0.2)
	# The detective holds the sheet out at arm's length, mark facing them.
	player.model.stance = "cast"
	await get_tree().create_timer(0.4).timeout
	var burn := create_tween()
	burn.tween_method(_burn, 0.0, 1.0, 1.1)
	if spell in ["fire", "spirit", "barrier", "nature"]:
		add_child(Shapes.burst(_sheet.global_position, words.color, 10, 0.02, 0.5, 0.8))
	await get_tree().create_timer(0.4).timeout
	if spell in ["fire", "water", "earth"] and sign_name != "push":
		await _send_spark(target.at + target.get("normal", Vector3.UP) * 0.12, words.color)
	if sign_name:
		SpellEffects.play_signed(spell + "+" + sign_name, power, target, self, _sheet.global_position)
		if spell == "wind":
			_tear_up(target.at)
		await get_tree().create_timer(0.6).timeout
		_leave_behind(spell)
	elif words.has("keeps_paper"):
		SpellEffects.play(spell, target, self, _let_sheet_go(words))
	else:
		SpellEffects.play(spell, target, self, null)
		if spell == "wind":
			_tear_up(target.at)
		await get_tree().create_timer(0.6).timeout
		_leave_behind(spell)
	_sheet.visible = false
	await get_tree().create_timer(0.25).timeout
	player.model.stance = ""
	player.busy = false


## A fleck of the burning ink flies from the sheet to where the spell lands.
func _send_spark(to: Vector3, color: Color) -> void:
	var spark := MeshInstance3D.new()
	var ball := SphereMesh.new()
	ball.radius = 0.035
	ball.height = 0.07
	ball.radial_segments = 6
	ball.rings = 3
	spark.mesh = ball
	spark.material_override = Shapes.flat(color)
	spark.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	add_child(spark)
	var from := _sheet.global_position
	var high := from.distance_to(to) * 0.08
	var fly := create_tween()
	fly.tween_method(func(t: float) -> void: spark.global_position = from.lerp(to, t) + Vector3.UP * high * sin(t * PI),
		0.0, 1.0, clampf(from.distance_to(to) / 14.0, 0.1, 0.6))
	await fly.finished
	spark.queue_free()


## The left hand holds it to be drawn on, the right hand to be cast.
func _hold_sheet_in(hand: Node3D) -> void:
	_sheet.reparent(hand, false)
	_sheet.reset_physics_interpolation()


func _burn(amount: float) -> void:
	_sheet_skin.set_shader_parameter("burn", amount)


## The sheet leaves the hand and stays in the world for as long as the spell.
func _let_sheet_go(words: Dictionary) -> Thing:
	var sheet := Items.make("spell_sheet")
	var skin: ShaderMaterial = _sheet_skin.duplicate()
	sheet.mesh.mesh = _sheet.mesh
	sheet.mesh.material_override = skin
	sheet.skin = skin
	sheet.freeze = true
	sheet.spell_on = true
	sheet.facts.name = "%s paper" % words.name
	sheet.note = "Somebody cast %s with this. Its mark is burnt right through." % words.name
	sheet.transform = _sheet.global_transform.orthonormalized()
	sheet.home = player.global_position + Vector3.UP * 0.5
	market.add_child(sheet)
	_sheet.visible = false
	var burn := create_tween()
	burn.tween_method(func(amount: float) -> void: skin.set_shader_parameter("burn", amount), 0.5, 1.0, 0.7)
	return sheet


## Sweep's sheet tears into strips, which blow away with everything else.
func _tear_up(heap: Vector3) -> void:
	_sheet.visible = false
	var from := _sheet.global_transform.orthonormalized()
	for n in 5:
		var strip := Items.make("strip")
		var bit := BoxMesh.new()
		bit.size = Vector3(0.034, 0.003, 0.24)
		strip.mesh.mesh = bit
		strip.mesh.material_override = Shapes.flat(Color("d9cfb8"), 1.0, true)
		strip.transform = from.translated_local(Vector3((n - 2) * 0.04, 0, 0))
		strip.home = strip.position
		market.add_child(strip)
		strip.linear_velocity = (heap - strip.position).normalized() * 2.0 + Vector3.UP * randf_range(0.5, 1.5)
		strip.angular_velocity = Vector3(randf_range(-6, 6), randf_range(-6, 6), randf_range(-6, 6))
		_clear_later(strip, 120.0)


## What a used-up sheet leaves: ash, a lump of pulp or clay dust.
func _leave_behind(spell: String) -> void:
	var at := _sheet.global_position
	match spell:
		"fire":
			add_child(Shapes.burst(at, Color("3a322e"), 9, 0.03, 0.2, 1.0, 1.5, 3.0))
			_leave_dust(at, Color("3a3532"))
		"earth":
			add_child(Shapes.burst(at, Color("b98a62"), 10, 0.03, 0.1, 0.8, 1.5, 6.0))
			_leave_dust(at, Color("a87a55"))
		"water":
			var pulp := Items.make("pulp")
			var lump := SphereMesh.new()
			lump.radius = 0.05
			lump.height = 0.04
			lump.radial_segments = 7
			lump.rings = 3
			pulp.mesh.mesh = lump
			pulp.mesh.position.y = 0.015
			pulp.mesh.material_override = Shapes.flat(Color("a9b0ad"), 1.0, true)
			pulp.position = at
			pulp.home = at
			market.add_child(pulp)
			_clear_later(pulp, 90.0)


func _leave_dust(from: Vector3, color: Color) -> void:
	var hit := Matter.current.ray(from, from + Vector3.DOWN * 3.0, Matter.GROUND | Matter.BIG)
	if hit.is_empty():
		return
	var dust := MeshInstance3D.new()
	dust.mesh = Shapes.disc()
	dust.scale = Vector3(0.07, 1, 0.05)
	dust.material_override = Shapes.flat(color, 1.0, true)
	add_child(dust)
	dust.global_position = hit.position + Vector3.UP * 0.006
	get_tree().create_timer(120.0).timeout.connect(dust.queue_free)


func _clear_later(thing: Thing, seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
	if is_instance_valid(thing):
		Matter.current.remove(thing)


## The drawing as the sheet's shader reads it. Red holds the ink,
## green how near a line is, blue the order the lines were drawn in.
func _ink_on_sheet(strokes: Array[PackedVector2Array]) -> Image:
	const SIDE := 64
	var ink := Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RGB8)
	var order := Image.create_empty(SIDE, SIDE, false, Image.FORMAT_RGB8)
	for line in strokes.size():
		var stroke := strokes[line]
		for n in stroke.size():
			var age := (line + float(n) / stroke.size()) / strokes.size()
			var from := stroke[maxi(n - 1, 0)]
			var steps := ceili(from.distance_to(stroke[n]) * 30.0) + 1
			for k in steps:
				var at := (from.lerp(stroke[n], float(k) / steps) / SpellPaper.EDGE + Vector2.ONE) * SIDE / 2.0
				ink.fill_rect(Rect2i(Vector2i(at) - Vector2i.ONE, Vector2i(2, 2)), Color.WHITE)
				order.fill_rect(Rect2i(Vector2i(at) - Vector2i.ONE, Vector2i(2, 2)), Color(age, 0, 0))
	var near: Image = ink.duplicate()
	near.resize(10, 10, Image.INTERPOLATE_BILINEAR)
	near.resize(SIDE, SIDE, Image.INTERPOLATE_CUBIC)
	for y in SIDE:
		for x in SIDE:
			ink.set_pixel(x, y, Color(ink.get_pixel(x, y).r, near.get_pixel(x, y).r, order.get_pixel(x, y).r))
	return ink


## The sheet as seen in a slot: the drawing on paper, edged in the spell's colour.
func _picture(ink: Image, color: Color) -> Texture2D:
	var side := ink.get_width()
	var sheet := Image.create_empty(side, side, false, Image.FORMAT_RGBA8)
	for y in side:
		for x in range(6, side - 6):
			var edge := x < 9 or x > side - 10 or y < 3 or y > side - 4
			sheet.set_pixel(x, y, color if edge else (Hud.INK if ink.get_pixel(x, y).r > 0.5 else Color("e6dcc0")))
	return ImageTexture.create_from_image(sheet)
