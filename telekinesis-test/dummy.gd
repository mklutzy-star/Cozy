extends StaticBody3D
## The target dummy: keeps shooting at the player, and rocks when an item hits it.

const SHOT := preload("res://shot.tscn")

@export var fire_every := 1.0 ## seconds between shots
@export var shot_speed := 18.0

var wait := 2.0
var lean := Vector3.ZERO # which way the top leans, and how far in radians
var lean_speed := Vector3.ZERO

@onready var player: Node3D = $"../Player"
@onready var top: Node3D = $Top
@onready var muzzle: Marker3D = $Top/Muzzle


func _ready() -> void:
	($Bump as Area3D).body_entered.connect(_bumped)


func _bumped(item: RigidBody3D) -> void:
	var speed := item.linear_velocity * Vector3(1, 0, 1)
	# The area is wider than the dummy, to catch fast items before they bounce off, so leave out the ones that miss.
	var miss := (global_position - item.global_position).cross(speed.normalized()).y
	if absf(miss) < 0.6:
		lean_speed += (speed * item.mass * 0.1).limit_length(5.0)


func _physics_process(delta: float) -> void:
	lean_speed += (-lean * 50.0 - lean_speed * 3.0) * delta
	lean += lean_speed * delta
	var to_player := player.global_position - global_position
	top.basis = Basis(Vector3.UP, atan2(-to_player.x, -to_player.z))
	if lean.length() > 0.001:
		top.basis = Basis(Vector3.UP.cross(lean).normalized(), lean.length()) * top.basis

	wait -= delta
	if wait < 0.0:
		wait = fire_every
		var shot := SHOT.instantiate()
		add_sibling(shot)
		var chest := player.global_position + Vector3.UP * 1.2
		shot.look_at_from_position(muzzle.global_position, chest)
		shot.velocity = muzzle.global_position.direction_to(chest) * shot_speed
