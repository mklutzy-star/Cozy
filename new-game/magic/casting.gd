class_name Casting
extends RefCounted
## One casting of a spell: what was drawn, what it was aimed at, and the manner it
## is cast in. Some modifiers cast it again on something else. Those castings share
## the clock of the first, so that they all end together.

## The most pieces that one casting can bring into the world.
const MOST := 12

var spell := ""
var sign_name := ""
## How many of its sign were drawn.
var power := 0
var manner := Manner.new()
## What it was aimed at, from SpellBook.target.
var target := {}
var things: Array[Thing] = []
var thing: Thing:
	get: return things[0] if things else null
var at: Vector3:
	get: return target.at
var words: Dictionary:
	get: return SpellBook.words(spell, sign_name)
var strength: float:
	get: return manner.strength
var caster: SpellCaster
## Its paper, if that stays in the world while the spell goes on.
var sheet: Thing
var is_pinned := false
## Where it left the detective's hand.
var hand := Vector3.ZERO
## The drawing, as its shader reads it.
var ink: Texture2D
## The drawing in light, where it has come to lie.
var seal: Seal
## What it brought into the world, if it is one thing that others need to know.
var piece: Node3D
## The casting that this one came out of, if it isn't the first.
var first: Casting

var _clock: LastingSpell


static func of(facts: Dictionary, its_target: Dictionary, its_caster: SpellCaster) -> Casting:
	var casting := Casting.new()
	casting.spell = facts.spell
	casting.sign_name = facts.sign
	casting.power = facts.power
	casting.manner = Manner.of(facts)
	var uses := casting.manner.uses
	casting.manner.strength *= uses[mini(facts.get("used", 0), uses.size() - 1)]
	casting.target = its_target
	casting.caster = its_caster
	return casting


## The same again on something else. `other_sign` can make it a plainer spell.
func again(there: Dictionary, other_sign := sign_name) -> Casting:
	var next := Casting.new()
	next.spell = spell
	next.sign_name = other_sign
	next.power = power if other_sign == sign_name else 0
	next.manner = manner
	next.target = there
	next.caster = caster
	next.hand = hand
	next.ink = ink
	next.first = first if first else self
	return next


## Whether it has brought as much into the world as it may.
func is_full() -> bool:
	return clock() != null and clock().count_pieces() >= MOST


## Whether it flies off by itself, and only lands later.
func flies() -> bool:
	return sign_name == "push" and spell in ["fire", "water"]


## Tells the player about it, unless it is only going on to something else.
func say(title: String, words_too := "") -> void:
	if first == null:
		caster.hud.say(title, words_too)


## Its paper hangs here, turned to the detective.
func hang(there: Vector3) -> void:
	var away := (there - caster.player.global_position) * Vector3(1, 0, 1)
	if away.length() < 0.1:
		away = caster.player.facing()
	pin(Transform3D(Basis.looking_at(away), there))


## Its paper floats to this place and stays there. What it goes on to has no
## paper of its own.
func pin(place: Transform3D) -> void:
	if sheet == null:
		return
	is_pinned = true
	SpellEffects.float_to(sheet, place, caster)


## The clock that is going, or null.
func clock() -> LastingSpell:
	var from := first if first else self
	return from._clock if is_instance_valid(from._clock) else null


## Starts the clock, for a spell that usually lasts this long. With a sheet, it
## goes on for as long as its paper does.
func last(seconds: float, fades_over := 3.0) -> LastingSpell:
	var from := first if first else self
	if clock() == null:
		var going := LastingSpell.new()
		going.spell = spell
		going.sign_name = sign_name
		going.manner = manner
		going.lasts = manner.lasts(seconds)
		if going.lasts < INF:
			going.fades_over = fades_over * minf(going.lasts / seconds, 1.0) if fades_over < seconds else going.lasts
		if from.sheet:
			going.sheet = from.sheet
			going.skin = from.sheet.skin
		caster.add_child(going)
		from._clock = going
	return from._clock
