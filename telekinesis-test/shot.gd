extends Node3D
## One shot: flies straight until it hits something.

@export var punch := 4.0 ## how hard it knocks an item

var velocity := Vector3.ZERO


func _physics_process(delta: float) -> void:
	var to := global_position + velocity * delta
	# Stopped by the room, items, the player and barriers.
	var hit := get_world_3d().direct_space_state.intersect_ray(PhysicsRayQueryParameters3D.create(global_position, to, 1 | 2 | 4 | 8))
	global_position = to
	if not hit:
		return
	if hit.collider.has_method("shot_hit"):
		hit.collider.shot_hit(hit.position)
	elif hit.collider is RigidBody3D:
		hit.collider.apply_impulse(velocity.normalized() * punch, hit.position - hit.collider.global_position)
	queue_free()
