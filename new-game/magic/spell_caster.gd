class_name SpellCaster
extends Node3D
## Draws spells and casts them. A drawn sheet is an item like any other. Cast,
## the ink burns through it and the effect begins where the crosshair was.

const SHEET := Vector2(0.2, 0.25)
## How the left hand holds the book to draw in, and where the sheet lies on it.
const OPEN_BOOK := Transform3D(Basis(Vector3.RIGHT, 0.75), Vector3(0.103, 0.045, -0.011))
const RIGHT_PAGE := Transform3D(Basis(Vector3.RIGHT, -PI / 2.0), Vector3(0.108, 0.033, 0))
## How the arms wind up and then let a spell go, as stances of DetectiveModel.
const GESTURES := {
	"throw": ["wound", "thrust"], "press": ["raise", "press"], "raise": ["low", "raise"], "cup": ["wound", "cup"],
	"halt": ["wound", "halt"], "shut": ["wide", "shut"], "part": ["shut", "wide"], "sweep": ["across", "swept"], "blow": ["cup", "wide"],
}

## What it takes to draw a spell.
const NEEDED := {"book": "the book of marks", "quill": "a quill", "ink": "ink", "paper": "paper"}

@export var player: Player
@export var hud: Hud
@export var market: Market

var page := SpellPage.new()
var steps := PastSteps.new()
var _sheet := MeshInstance3D.new()
var _open_book := MeshInstance3D.new()
var _sheet_skin := ShaderMaterial.new()


func _ready() -> void:
	steps.player = player
	add_child(steps)
	hud.add_child(page)
	page.closed.connect(_stop_drawing)
	page.paper.ring_closed.connect(_keep)
	page.paper.hint.connect(hud.say)
	page.hint.connect(hud.say)
	var quad := QuadMesh.new()
	quad.size = SHEET
	_sheet.mesh = quad
	_sheet_skin.shader = load("res://magic/burning_sheet.gdshader")
	_sheet.material_override = _sheet_skin
	_sheet.visible = false
	player.model.left_hand.add_child(_sheet)
	_open_book.mesh = ItemModels.mesh("book_open")
	_open_book.material_override = ItemModels.material()
	_open_book.transform = OPEN_BOOK
	_open_book.visible = false
	player.model.left_hand.add_child(_open_book)
	player.camera().add_child(WarmUp.new())


func _process(_delta: float) -> void:
	if hud.page:
		player.model.pen = page.paper.pen.limit_length(1.2)


## Opens the book at a clean sheet, if they carry everything it takes.
func begin() -> void:
	var missing: Array[String] = []
	for id: String in NEEDED:
		if Inventory.current.find(id) == null:
			missing.append(NEEDED[id])
	if not missing.is_empty():
		var last: String = missing.pop_back()
		hud.say("You need %s" % (last if missing.is_empty() else "%s and %s" % [", ".join(missing), last]), "Look on the market table.")
		return
	if Inventory.current.slots.find(null) < 0:
		hud.say("Your bag is full", "Make room for the spell first.")
		return
	_take_up_quill()
	player.busy = true
	player.model.stance = "write"
	_sheet_skin.set_shader_parameter("burn", 0.0)
	_sheet_skin.set_shader_parameter("element", SpellBook.SPELLS.size())
	_sheet_skin.set_shader_parameter("ink", null)
	_hold_sheet_in(player.model.left_hand)
	_sheet.transform = OPEN_BOOK * RIGHT_PAGE
	_sheet.visible = true
	_open_book.visible = true
	player.look_over_shoulder(true)
	Matter.current.paused = true
	hud.page = page
	page.open()


## If they were holding the book, the quill comes to hand instead.
func _take_up_quill() -> void:
	var inventory := Inventory.current
	var quill := inventory.slots.find(inventory.find("quill"))
	if quill >= Inventory.HOTBAR:
		var slot := inventory.selected
		inventory.swap(quill, slot)
		quill = slot
	if quill != inventory.selected:
		inventory.select(quill)


func _stop_drawing() -> void:
	_close_page()
	_sheet.visible = false
	_open_book.visible = false
	player.model.stance = ""
	player.busy = false
	player.look_over_shoulder(false)


func _close_page() -> void:
	page.close()
	hud.page = null
	Matter.current.paused = false
	player.model.pen = Vector2.ZERO


## The ring is closed: the drawn sheet goes into the bag, ready to cast.
func _keep() -> void:
	var paper := page.paper
	var its_sign := paper.sign_drawn()
	var drawn := _make_spell(paper.mark, paper.strokes(), its_sign[0], its_sign[1], paper.modifiers(), paper.lean())
	Inventory.current.use_sheet_and_dip()
	_stop_drawing()
	market.add_child(drawn)
	Inventory.current.take(drawn)
	var slot := Inventory.current.slots.find(drawn)
	hud.send_to_slot(page.tear_out(), slot)
	if slot < Inventory.HOTBAR:
		Inventory.current.select(slot)
		hud.say(drawn.facts.name, "Point the crosshair, hold Cast to aim, and let go. Or keep it for later.")
	else:
		hud.say(drawn.facts.name, "It's in your bag. Tap it there to bring it to the hotbar.")


## A spell drawn perfectly, for testing.
func ready_made(spell: String, sign_name := "", modifiers: Array[String] = []) -> Thing:
	var strokes: Array[PackedVector2Array] = []
	for line: PackedVector2Array in MarkReader.marks[spell]:
		strokes.append(line * Transform2D(0.0, Vector2.ONE * SpellPaper.MARK, 0.0, Vector2.ZERO))
	var guides := SymbolGuides.new()
	guides.make_room(strokes)
	guides.choose(sign_name)
	for id in modifiers:
		guides.add(id)
	for symbol in guides.placed():
		strokes.append_array(Symbols.at(symbol.id, symbol.place))
	var ring := PackedVector2Array()
	for n in 49:
		ring.append(Vector2.from_angle(TAU * n / 48.0))
	strokes.append(ring)
	var made := _make_spell(spell, strokes, sign_name, 1, guides.modifiers())
	guides.free()
	return made


## A drawn sheet as an item.
func _make_spell(spell: String, strokes: Array[PackedVector2Array], sign_name: String, power: int, modifiers: Array[Dictionary], lean := Vector2.ZERO) -> Thing:
	var words := SpellBook.words(spell, sign_name)
	var ink := _ink_on_sheet(strokes)
	var drawn := Items.make("spell")
	drawn.facts.spell = spell
	drawn.facts.sign = sign_name
	drawn.facts.power = power
	drawn.facts.modifiers = modifiers
	drawn.facts.lean = lean
	drawn.facts.name = Manner.title(spell, sign_name, modifiers)
	drawn.note = (words.does if modifiers.is_empty() else Manner.sentence(spell, sign_name, modifiers)) + " Hold Cast to aim, and let go to cast."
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


## Casts a drawn spell, and uses it up. The drawing lifts off the sheet as a seal
## of light, and lies down where the spell lands.
func cast(drawn: Thing, target: Dictionary) -> void:
	var spell: String = drawn.facts.spell
	var sign_name: String = drawn.facts.sign
	var power: int = drawn.facts.power
	var words := SpellBook.words(spell, sign_name)
	var model := player.model
	var gesture: Array = GESTURES[words.gesture]
	player.busy = true
	player.casting = true
	for name_of_it: String in ["ink", "glow", "element"]:
		_sheet_skin.set_shader_parameter(name_of_it, drawn.skin.get_shader_parameter(name_of_it))
	_sheet_skin.set_shader_parameter("burn", 0.0)
	_hold_sheet_in(model.right_hand)
	_sheet.transform = drawn.look.transform
	_sheet.visible = true
	Inventory.current.lose(drawn)
	hud.say(words.name)
	_turn_to(target.at)
	model.haste = 16.0
	model.stance = "ready"
	await _wait(0.2)

	# The lines light up in the order they were drawn, and leave the paper.
	var seal := Seal.new(_sheet_skin.get_shader_parameter("ink"), words)
	add_child(seal)
	seal.global_transform = _sheet.global_transform.orthonormalized().scaled_local(Vector3.ONE * SHEET.y)
	seal.wake(0.34)
	create_tween().tween_method(_burn, 0.0, 1.0, 1.1)
	model.stance = gesture[0]
	model.stir = 0.45
	var face := Basis(Vector3.UP, model.global_rotation.y)
	var before := player.global_position + face * Vector3(0.0, 1.22, -0.8)
	seal.go(Transform3D(face.scaled(Vector3.ONE * Seal.HANGS), before), 0.44)
	add_child(Shapes.gathering(before, words.color, 22, 1.0, 0.44))
	await _wait(0.46)

	model.haste = 26.0
	model.stance = gesture[1]
	player.arm().shake(0.05)
	add_child(Shapes.flash(before, words.color, 2.2, 5.0, 0.35))
	add_child(Shapes.sparks(before, words.pale, 10, 2.4, 0.45, 0.026, 1.5))
	await _send(seal, target, words)
	var hand := _sheet.global_position
	SpellEffects.cast(spell, sign_name, power, target, self, _let_sheet_go(words) if words.get("keeps_paper", false) else null, hand)
	if spell == "wind":
		_tear_up(target.at)
	await _wait(0.4)
	if not words.get("keeps_paper", false):
		_leave_behind(spell)
	_sheet.visible = false
	model.haste = 9.0
	model.stance = ""
	player.casting = false
	player.busy = false


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _turn_to(at: Vector3) -> void:
	var way := at - player.global_position
	if Vector2(way.x, way.z).length() > 0.3:
		var turn := player.model.rotation.y
		create_tween().tween_property(player.model, "rotation:y", turn + angle_difference(turn, atan2(-way.x, -way.z)), 0.18)


## The seal goes to where the spell lands.
func _send(seal: Seal, target: Dictionary, words: Dictionary) -> void:
	var from := seal.global_position
	var face := seal.global_basis.orthonormalized()
	match target.get("seal", words.get("seal", "land")):
		"throw":
			# It stays where it is, and the spell goes off through it.
			seal.go(Transform3D(face.scaled(Vector3.ONE * Seal.HANGS * 1.45), from + (target.at - from).normalized() * 0.5), 0.3, Tween.EASE_OUT, Tween.TRANS_CUBIC)
			seal.leave(0.26, 0.04)
		"hands":
			var hands := (player.model.right_hand.global_position + player.model.left_hand.global_position) / 2.0 + player.facing() * 0.12
			await seal.go(Transform3D(face.scaled(Vector3.ONE * 0.12), hands), 0.24, Tween.EASE_IN, Tween.TRANS_CUBIC, 1.0).finished
			seal.queue_free()
		"fill":
			var gap: Dictionary = target.gap
			var turn: Basis = gap.turn if face.z.dot((gap.turn as Basis).z) > 0.0 else (gap.turn as Basis) * Basis(Vector3.UP, PI)
			var across := minf(gap.wide, gap.tall) * SpellPaper.EDGE
			await seal.go(Transform3D(turn.scaled(Vector3.ONE * across), gap.at + Vector3.UP * gap.tall / 2.0), _flight(from, target.at), Tween.EASE_OUT, Tween.TRANS_CUBIC).finished
			seal.leave(0.9, 0.5)
		_:
			var at: Vector3 = target.at
			var normal: Vector3 = target.get("normal", Vector3.UP)
			var reach: float = clampf(target.get("wide", 0.5), 0.45, 1.6)
			var stays := 1.2
			var past: Array[RID] = []
			if target.has("door"):
				normal = -(target.door as Transform3D).basis.z
				at += Vector3.UP * 1.2
				reach = 0.9
				stays = 0.0
			elif target.things:
				var thing: Thing = target.things[0]
				if is_instance_valid(thing) and thing.is_inside_tree():
					reach = clampf(thing.half_size() * 1.3, 0.35, 0.9)
					past.append(thing.get_rid())
					var under := Matter.current.ray(thing.middle(), thing.middle() + Vector3.DOWN * 2.0, Matter.GROUND | Matter.BIG, past)
					at = under.position if under else thing.global_position
			var flat := Shapes.upright_on(normal) * Basis(Vector3.RIGHT, -PI / 2.0)
			await seal.go(Transform3D(flat.scaled(Vector3.ONE * reach * 2.0 * SpellPaper.EDGE), at + normal * 0.06), _flight(from, at), Tween.EASE_IN, Tween.TRANS_QUAD, 0.5).finished
			seal.lie_down(at, normal, reach, player.facing() if normal.y > 0.5 else Vector3.UP, target.has("open_water"), past)
			seal.leave(0.8, stays)
			add_child(Shapes.sparks(at + normal * 0.08, words.pale, 14, 2.0 + reach, 0.5, 0.03, 5.0))
			add_child(Shapes.flash(at + normal * 0.5, words.color, 1.8, 4.0, 0.4))


func _flight(from: Vector3, to: Vector3) -> float:
	return clampf(from.distance_to(to) / 24.0, 0.12, 0.34)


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
			var dots := ceili(from.distance_to(stroke[n]) * 30.0) + 1
			for k in dots:
				var at := (from.lerp(stroke[n], float(k) / dots) / SpellPaper.EDGE + Vector2.ONE) * SIDE / 2.0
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
