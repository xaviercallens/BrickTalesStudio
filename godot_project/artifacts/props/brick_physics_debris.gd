class_name BrickPhysicsDebris
extends RigidBody3D

## Artefact physique réutilisable : brique ou tenon RigidBody3D projeté
## lors de la destruction d'une caisse ou d'un choc dans l'arène.

var lifetime: float = 4.5
var _elapsed: float = 0.0


func setup_piece(mesh_node: MeshInstance3D, half_extents: Vector3, impulse: Vector3, torque: Vector3, ttl: float = 4.5) -> void:
	lifetime = ttl
	mass = 0.25
	var pmat := PhysicsMaterial.new()
	pmat.bounce = 0.45
	pmat.friction = 0.65
	physics_material_override = pmat

	var col := CollisionShape3D.new()
	var box := BoxShape3D.new()
	box.size = half_extents * 2.0
	col.shape = box
	add_child(col)
	add_child(mesh_node)

	# Collision uniquement avec l'environnement (layer 1), pas avec le personnage joueur
	collision_layer = 4
	collision_mask = 1

	linear_velocity = impulse
	angular_velocity = torque


func _physics_process(delta: float) -> void:
	_elapsed += delta
	if _elapsed >= lifetime:
		queue_free()
	elif _elapsed > lifetime - 0.6:
		var remain := clampf((lifetime - _elapsed) / 0.6, 0.05, 1.0)
		scale = Vector3.ONE * remain
