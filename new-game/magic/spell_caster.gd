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
	Matter.current.burnt_up.connect(_on_burnt_up)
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
		strokes.append_array(Symbols.at(symbol.id, symbol.spot))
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
	var lines := ImageTexture.create_from_image(ink)
	if strokes.any(func(stroke: PackedVector2Array) -> bool: return Symbols.middle([stroke]).length() > SpellPaper.EDGE):
		lines.set_meta(Seal.CORNERS, true)
	drawn.skin.set_shader_parameter("ink", lines)
	drawn.skin.set_shader_parameter("glow", words.color)
	drawn.skin.set_shader_parameter("element", SpellBook.SPELLS.keys().find(spell))
	drawn.skin.set_shader_parameter("burn", 0.0)
	drawn.mesh.mesh = _sheet.mesh
	drawn.mesh.material_override = drawn.skin
	drawn.facts.wraps = modifiers.any(func(symbol: Dictionary) -> bool: return symbol.id == "parcel")
	var casts := Manner.of(drawn.facts).uses.size()
	if casts > 1:
		drawn.facts.casts = casts
		drawn.facts.used = 0
		drawn.look.add_child(WindKnots.new(casts, words.color))
		drawn.note += " It can be cast %d times." % casts
	drawn.picture = _picture(ink, words.color, casts if casts > 1 else 0)
	drawn.home = player.global_position + Vector3.UP * 0.5
	return drawn


## Casts a drawn spell, and uses it up. The drawing lifts off the sheet as a seal
## of light, and lies down where the spell lands.
func cast(drawn: Thing, target: Dictionary) -> void:
	var casting := Casting.of(drawn.facts, target, self)
	casting.ink = drawn.skin.get_shader_parameter("ink")
	# With knots left in its cord, the sheet stays whole and in the hand.
	var is_last: bool = drawn.facts.get("used", 0) + 1 >= drawn.facts.get("casts", 1)
	var paper: Node3D = _sheet if is_last else drawn.mesh
	var words := casting.words
	var keeps: bool = words.get("keeps_paper", false) or casting.manner.is_kept()
	var model := player.model
	var gesture: Array = GESTURES[words.gesture]
	player.busy = true
	player.casting = true
	for name_of_it: String in ["ink", "glow", "element"]:
		_sheet_skin.set_shader_parameter(name_of_it, drawn.skin.get_shader_parameter(name_of_it))
	_sheet_skin.set_shader_parameter("burn", 0.0)
	_hold_sheet_in(model.right_hand)
	_sheet.transform = drawn.look.transform
	_sheet.visible = is_last
	if is_last:
		Inventory.current.lose(drawn)
	hud.say(words.name)
	_turn_to(target.at)
	model.haste = 16.0
	model.stance = "ready"
	await _wait(0.2)

	# The lines light up in the order they were drawn, and leave the paper.
	var seal := Seal.new(casting.ink, words)
	add_child(seal)
	seal.global_transform = paper.global_transform.orthonormalized().scaled_local(Vector3.ONE * SHEET.y)
	seal.wake(0.34)
	if is_last:
		create_tween().tween_method(_burn, 0.0, 1.0, 1.1)
	else:
		_undo_knot(drawn)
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
	await _send(seal, casting)
	casting.hand = paper.global_position
	if keeps:
		casting.sheet = _new_sheet(casting, paper.global_transform.orthonormalized())
		_sheet.visible = false
	SpellEffects.cast(casting)
	_let_seal_go(casting)
	if casting.spell == "wind" and not keeps and is_last:
		_tear_up(target.at)
	await _wait(0.4)
	if not keeps and is_last:
		_leave_behind(casting.spell)
	_sheet.visible = false
	model.haste = 9.0
	model.stance = ""
	player.casting = false
	player.busy = false


## The drawing glows, and one knot in the sheet's cord slips open.
func _undo_knot(drawn: Thing) -> void:
	drawn.facts.used += 1
	var glow := create_tween()
	glow.tween_method(func(burn: float) -> void: drawn.skin.set_shader_parameter("burn", burn), 0.0, 0.19, 0.3)
	glow.tween_interval(0.5)
	glow.tween_method(func(burn: float) -> void: drawn.skin.set_shader_parameter("burn", burn), 0.19, 0.0, 0.8)
	await _wait(0.45)
	for part in drawn.look.get_children():
		if part is WindKnots:
			part.undo()
	var left: int = drawn.facts.casts - drawn.facts.used
	drawn.picture = _picture((drawn.skin.get_shader_parameter("ink") as Texture2D).get_image(), drawn.skin.get_shader_parameter("glow"), left)
	Inventory.current.changed.emit()
	hud.say("A knot comes undone", "%s left. The next cast is stronger." % ("One is" if left == 1 else Manner.number(left).capitalize() + " are"))


# --- Parcels -------------------------------------------------------------------------

## Folds a sheet up round its own spell, and ties it.
func wrap_up(drawn: Thing) -> void:
	var model := player.model
	var words := SpellBook.words(drawn.facts.spell, drawn.facts.sign)
	player.busy = true
	model.haste = 14.0
	model.stance = "cup"
	await _wait(0.22)
	var hands := (model.right_hand.global_position + model.left_hand.global_position) / 2.0 + player.facing() * 0.1
	add_child(Shapes.gathering(hands, words.color, 20, 0.5, 0.5))
	var string := SpellEffects.ribbon(_wound_string(), words.color)
	add_child(string)
	string.global_position = hands
	var skin: ShaderMaterial = string.material_override
	var wind := create_tween().set_parallel()
	wind.tween_method(func(t: float) -> void: skin.set_shader_parameter("head", t), 0.0, 1.0, 0.5)
	wind.tween_property(string, "rotation:y", TAU * 1.5, 0.6)
	wind.tween_property(string, "scale", Vector3.ONE * 0.35, 0.3).set_delay(0.3).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	wind.tween_property(drawn.look, "scale", Vector3(0.5, 0.35, 0.5), 0.55).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_IN)
	await wind.finished
	string.queue_free()
	var inside := {}
	for fact: String in ["spell", "sign", "power", "lean"]:
		inside[fact] = drawn.facts[fact]
	inside.ink = drawn.skin.get_shader_parameter("ink")
	var rest: Array[Dictionary] = drawn.facts.modifiers.duplicate()
	rest.remove_at(rest.find_custom(func(symbol: Dictionary) -> bool: return symbol.id == "parcel"))
	inside.modifiers = rest
	var slot := Inventory.current.slots.find(drawn)
	var parcel := Parcel.of(inside, self)
	drawn.look.scale = Vector3.ONE
	Inventory.current.lose(drawn)
	market.add_child(parcel)
	parcel.home = player.global_position + Vector3.UP * 0.5
	Inventory.current.take(parcel)
	if Inventory.current.slots.find(parcel) != slot:
		Inventory.current.swap(Inventory.current.slots.find(parcel), slot)
	if slot < Inventory.HOTBAR:
		Inventory.current.select(slot)
	add_child(Shapes.sparks(hands, words.pale, 16, 1.6, 0.5, 0.024, 2.0))
	hud.say(parcel.facts.name, "Hold Throw to aim, and let go to throw it. It keeps for as long as you like.")
	model.haste = 9.0
	model.stance = ""
	player.busy = false


## String going round and round a small bundle.
static func _wound_string() -> Array[PackedVector3Array]:
	var lefts := PackedVector3Array()
	var rights := PackedVector3Array()
	for n in 49:
		var t := n / 48.0
		var turn := t * TAU * 3.0
		var out := Vector3(cos(turn), 0.55 * sin(turn * 2.0 + 0.4), sin(turn)) * lerpf(0.42, 0.24, t)
		lefts.append(out + Vector3.UP * 0.008)
		rights.append(out - Vector3.UP * 0.008)
	return [lefts, rights]


## Throws a parcel so that it lands where they aim.
func throw(parcel: Thing, target: Dictionary) -> void:
	var model := player.model
	player.busy = true
	player.casting = true
	_turn_to(target.at)
	model.haste = 16.0
	model.stance = "wound"
	await _wait(0.24)
	model.haste = 26.0
	model.stance = "thrust"
	await _wait(0.07)
	var from := model.right_hand.global_position
	Inventory.current.let_go(Inventory.current.slots.find(parcel))
	parcel.return_look()
	parcel.position = from
	market.add_child(parcel)
	parcel.reset_physics_interpolation()
	_life_of(parcel).throw_to(target.at)
	await _wait(0.35)
	model.haste = 9.0
	model.stance = ""
	player.casting = false
	player.busy = false


static func _life_of(parcel: Thing) -> Parcel:
	for part in parcel.look.get_children():
		if part is Parcel:
			return part
	return null


## The string snaps, and the spell goes off right here. `way` is where the parcel
## was going, and `struck` what stopped it.
func open_parcel(parcel: Thing, at: Vector3, normal: Vector3, way: Vector3, struck: Object = null) -> void:
	var inside: Dictionary = parcel.facts.inside
	var words := SpellBook.words(inside.spell, inside.sign)
	Matter.current.remove(parcel)
	add_child(Shapes.burst(at + normal * 0.12, ItemModels.WRAPPING, 12, 0.07, 2.0, 0.9, 1.3, 6.0))
	add_child(Shapes.sparks(at + normal * 0.1, words.color, 20, 3.0, 0.6, 0.03, 4.0))
	var flat := (way * Vector3(1, 0, 1)).normalized()
	if inside.modifiers.any(func(symbol: Dictionary) -> bool: return symbol.id == "parcel"):
		# There is another parcel in it, which hops on.
		inside.modifiers.remove_at(inside.modifiers.find_custom(func(symbol: Dictionary) -> bool: return symbol.id == "parcel"))
		var smaller := Parcel.of(inside, self)
		smaller.position = at + normal * 0.2
		smaller.home = at
		market.add_child(smaller)
		_life_of(smaller).throw_to(at + flat * 3.0)
		return
	set_off(inside, at, normal, flat, struck as Thing)


## A spell goes off by itself at a place, as if somebody stood a little way back
## along `way`. Without the thing it needs, it does what its element alone does.
func set_off(facts: Dictionary, at: Vector3, normal: Vector3, way: Vector3, thing: Thing = null) -> Casting:
	if thing == null:
		thing = _near(at, 0.75)
	var from := at - way * 2.0
	var under := Matter.current.ray(from + Vector3.UP * 0.6, from + Vector3.DOWN * 4.0, Matter.GROUND)
	if under:
		from = under.position
	var target := SpellBook.target(facts.spell, facts.sign, Aim.at(at, from, thing), market)
	if target.has("why") or facts.sign == "pull" and facts.spell == "barrier" and target.things.is_empty():
		facts = facts.duplicate()
		facts.sign = ""
		target = SpellBook.target(facts.spell, "", Aim.at(at, from, thing), market)
	target.from = from
	var casting := Casting.of(facts, target, self)
	casting.ink = facts.ink
	casting.hand = at + normal * 0.5
	if casting.words.get("keeps_paper", false) or casting.manner.is_kept():
		_sheet_skin.set_shader_parameter("ink", facts.ink)
		_sheet_skin.set_shader_parameter("glow", casting.words.color)
		_sheet_skin.set_shader_parameter("element", SpellBook.SPELLS.keys().find(facts.spell))
		casting.sheet = _new_sheet(casting, Transform3D(Basis(Vector3.UP, atan2(-way.x, -way.z)), casting.hand))
	if not casting.flies():
		lay_seal(casting)
	SpellEffects.cast(casting)
	_let_seal_go(casting)
	return casting


func _near(at: Vector3, reach: float) -> Thing:
	var best: Thing = null
	for thing in Matter.current.things:
		if thing.is_inside_tree() and not thing.id in SpellBook.TOO_SMALL and not thing.spell_on:
			var away := thing.middle().distance_to(at) - thing.half_size() * 0.5
			if away < reach:
				reach = away
				best = thing
	return best


func _on_burnt_up(thing: Thing) -> void:
	if thing.facts.has("inside"):
		open_parcel(thing, thing.look.global_position, Vector3.UP, player.facing())


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _turn_to(at: Vector3) -> void:
	var way := at - player.global_position
	if Vector2(way.x, way.z).length() > 0.3 and not player.seat:
		var turn := player.model.rotation.y
		create_tween().tween_property(player.model, "rotation:y", turn + angle_difference(turn, atan2(-way.x, -way.z)), 0.18)


## The seal goes to where the spell lands.
func _send(seal: Seal, casting: Casting) -> void:
	var target := casting.target
	var words := casting.words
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
			casting.seal = seal
		_:
			var lie := _lie_of(casting)
			var flat := Shapes.upright_on(lie.normal) * Basis(Vector3.RIGHT, -PI / 2.0)
			await seal.go(Transform3D(flat.scaled(Vector3.ONE * lie.reach * 2.0 * SpellPaper.EDGE), lie.at + lie.normal * 0.06), _flight(from, lie.at), Tween.EASE_IN, Tween.TRANS_QUAD, 0.5).finished
			_lay(seal, lie, casting)
			casting.seal = seal
			add_child(Shapes.sparks(lie.at + lie.normal * 0.08, words.pale, 14, 2.0 + lie.reach, 0.5, 0.03, 5.0))
			add_child(Shapes.flash(lie.at + lie.normal * 0.5, words.color, 1.8, 4.0, 0.4))


## Where the seal comes to lie: {at, normal, reach, past}. Under a thing, it lies
## on what the thing stands on.
func _lie_of(casting: Casting) -> Dictionary:
	var target := casting.target
	var lie := {at = target.at, normal = target.get("normal", Vector3.UP), reach = clampf(target.get("wide", 0.5), 0.45, 1.6), past = [] as Array[RID]}
	if target.has("door"):
		var out := -(target.door as Transform3D).basis.z
		if casting.manner.has("linger"):
			# As a fuse it lies on the ground, before the way in.
			lie.at += out * 1.1
			lie.reach = 0.7
		else:
			lie.normal = out
			lie.at += Vector3.UP * 1.2
			lie.reach = 0.9
	var thing: Thing = casting.thing if casting.things else (target.things[0] if target.things else null)
	if is_instance_valid(thing) and thing.is_inside_tree():
		lie.reach = clampf(thing.half_size() * 1.3, 0.35, 0.9)
		lie.past.append(thing.get_rid())
		var under := Matter.current.ray(thing.middle(), thing.middle() + Vector3.DOWN * 2.0, Matter.GROUND | Matter.BIG, lie.past)
		lie.at = under.position if under else thing.global_position
	return lie


func _lay(seal: Seal, lie: Dictionary, casting: Casting) -> void:
	seal.lie_down(lie.at, lie.normal, lie.reach, player.facing() if lie.normal.y > 0.5 else Vector3.UP, casting.target.has("open_water"), lie.past)


## Lays the drawing in light where a spell has landed that had no seal there yet.
func lay_seal(casting: Casting) -> void:
	var seal := Seal.new(casting.ink, casting.words)
	add_child(seal)
	_lay(seal, _lie_of(casting), casting)
	seal.wake(0.4)
	casting.seal = seal
	_let_seal_go(casting)


## The seal fades, unless its ring is the fuse of a spell that lingers.
func _let_seal_go(casting: Casting) -> void:
	if not is_instance_valid(casting.seal):
		return
	var clock := casting.clock()
	if clock and clock.lasts < INF and casting.manner.has("linger"):
		clock.fuse = casting.seal
	elif casting.target.has("door"):
		casting.seal.leave(0.8)
	else:
		casting.seal.leave(0.85, 1.0)


func _flight(from: Vector3, to: Vector3) -> float:
	return clampf(from.distance_to(to) / 24.0, 0.12, 0.34)


## The left hand holds it to be drawn on, the right hand to be cast.
func _hold_sheet_in(hand: Node3D) -> void:
	_sheet.reparent(hand, false)
	_sheet.reset_physics_interpolation()


func _burn(amount: float) -> void:
	_sheet_skin.set_shader_parameter("burn", amount)


## The sheet leaves the hand and stays in the world for as long as the spell.
func _new_sheet(casting: Casting, place: Transform3D) -> Thing:
	var words := casting.words
	var sheet := Items.make("spell_sheet")
	var skin: ShaderMaterial = _sheet_skin.duplicate()
	skin.set_shader_parameter("keeps", casting.manner.is_kept())
	sheet.mesh.mesh = _sheet.mesh
	sheet.mesh.material_override = skin
	sheet.skin = skin
	sheet.freeze = true
	sheet.spell_on = true
	sheet.facts.name = "%s paper" % words.name
	sheet.note = "Somebody cast %s with this. Its mark is burnt right through." % words.name
	sheet.transform = place
	sheet.home = player.global_position + Vector3.UP * 0.5
	market.add_child(sheet)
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


## The sheet as seen in a slot: the drawing on paper, edged in the spell's colour,
## and beside it a cord with the knots that are left.
func _picture(ink: Image, color: Color, knots := 0) -> Texture2D:
	var side := ink.get_width()
	var sheet := Image.create_empty(side, side, false, Image.FORMAT_RGBA8)
	for y in side:
		for x in range(6, side - 6):
			var edge := x < 9 or x > side - 10 or y < 3 or y > side - 4
			sheet.set_pixel(x, y, color if edge else (Hud.INK if ink.get_pixel(x, y).r > 0.5 else Color("e6dcc0")))
	if knots:
		sheet.fill_rect(Rect2i(1, 4, 2, 50), WindKnots.HEMP)
	for n in knots:
		sheet.fill_rect(Rect2i(0, 8 + n * 9, 6, 6), Hud.INK)
		sheet.fill_rect(Rect2i(0, 9 + n * 9, 5, 4), color)
	return ImageTexture.create_from_image(sheet)
