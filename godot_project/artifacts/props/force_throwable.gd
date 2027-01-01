class_name ForceThrowable
extends Node3D

## Artefact réutilisable d'objet LEGO manipulable par la Force (télékinésie) :
## - Peut être saisi à distance (aura lumineuse + lévitation + rotation)
## - Peut être projeté à grande vitesse sur un adversaire ou un obstacle
## - Éclate à l'impact en vraies briques LDraw RigidBody3D + onde de choc lumineuse
## - Se reconstruit automatiquement après un court délai pour jouer sans fin !

signal impacted(throwable: Node3D, impact_pos: Vector3, hit_target: Node3D)

const BrickMat := preload("res://scripts/brick_materials.gd")
const LDrawLoader := preload("res://artifacts/ldraw_mesh_loader.gd")

enum State { IDLE, HELD, THROWN, BROKEN }

var state: int = State.IDLE
var home_position: Vector3 = Vector3.ZERO
var prop_color: Color = Color("#D93829")
var prop_mesh_path: String = "res://artifacts/meshes/crate.obj"
var prop_scale: float = 0.88

var visual_root: Node3D
var mesh_node: MeshInstance3D
var force_aura_ring: MeshInstance3D
var force_aura_light: OmniLight3D

var holder: Node3D = null
var throw_target: Node3D = null
var throw_velocity: Vector3 = Vector3.ZERO
var respawn_timer: float = 0.0
var _t: float = 0.0


func setup(pos: Vector3, color: Color, mesh_path: String = "res://artifacts/meshes/crate.obj", scl: float = 0.88) -> void:
	home_position = pos
	position = pos
	prop_color = color
	prop_mesh_path = mesh_path
	prop_scale = scl
	_build()


func _build() -> void:
	for c in get_children():
		c.queue_free()

	visual_root = Node3D.new()
	add_child(visual_root)

	mesh_node = LDrawLoader.create_mesh_instance(prop_mesh_path, prop_color, 0.04, 0.12)
	mesh_node.scale = Vector3.ONE * prop_scale
	visual_root.add_child(mesh_node)

	# Anneau d'aura télékinétique de la Force (visible uniquement en lévitation / lancer)
	force_aura_ring = MeshInstance3D.new()
	var torus := TorusMesh.new()
	torus.inner_radius = 0.62
	torus.outer_radius = 0.72
	torus.rings = 24
	torus.ring_segments = 12
	force_aura_ring.mesh = torus
	force_aura_ring.material_override = BrickMat.plasma_glow(Color("#38D6FF"), 4.5)
	force_aura_ring.position = Vector3(0.0, 0.42, 0.0)
	force_aura_ring.visible = false
	add_child(force_aura_ring)

	force_aura_light = OmniLight3D.new()
	force_aura_light.light_color = Color("#38D6FF")
	force_aura_light.light_energy = 0.0
	force_aura_light.omni_range = 4.2
	force_aura_light.position = Vector3(0.0, 0.45, 0.0)
	add_child(force_aura_light)


func can_be_grabbed() -> bool:
	return state == State.IDLE


func reset_now() -> void:
	state = State.IDLE
	holder = null
	throw_target = null
	throw_velocity = Vector3.ZERO
	respawn_timer = 0.0
	position = home_position
	rotation = Vector3.ZERO
	visual_root.position = Vector3.ZERO
	visual_root.rotation = Vector3.ZERO
	visible = true
	if force_aura_ring:
		force_aura_ring.visible = false
	if force_aura_light:
		force_aura_light.light_energy = 0.0


func force_grab(by_character: Node3D, aura_color: Color) -> void:
	state = State.HELD
	holder = by_character
	throw_target = null
	visible = true
	if force_aura_ring:
		force_aura_ring.visible = true
		force_aura_ring.material_override = BrickMat.plasma_glow(aura_color, 5.2)
	if force_aura_light:
		force_aura_light.light_color = aura_color
		force_aura_light.light_energy = 2.6


func force_throw_at(target_pos: Vector3, target_node: Node3D = null, speed: float = 16.5) -> void:
	if state != State.HELD and state != State.IDLE:
		return
	state = State.THROWN
	holder = null
	throw_target = target_node
	var dir := (target_pos - global_position)
	if dir.length() < 0.1:
		dir = Vector3(0.0, 0.1, -1.0)
	throw_velocity = dir.normalized() * speed + Vector3(0.0, 1.8, 0.0)


func break_now(hit_target: Node3D = null) -> void:
	if state == State.BROKEN:
		return
	state = State.BROKEN
	holder = null
	throw_target = null
	visible = false
	respawn_timer = 7.5
	if force_aura_ring:
		force_aura_ring.visible = false
	if force_aura_light:
		force_aura_light.light_energy = 0.0
	impacted.emit(self, global_position + Vector3(0.0, 0.35, 0.0), hit_target)


func _process(delta: float) -> void:
	_t += delta

	if state == State.BROKEN:
		respawn_timer -= delta
		if respawn_timer <= 0.0:
			reset_now()
		return

	if state == State.HELD and is_instance_valid(holder):
		# Lévitation télékinétique devant et au-dessus du personnage qui utilise la Force
		var fwd := -holder.global_transform.basis.z
		var hover_pos := holder.global_position + fwd * 2.1 + Vector3(0.0, 2.05 + sin(_t * 4.5) * 0.16, 0.0)
		global_position = global_position.lerp(hover_pos, clampf(delta * 7.5, 0.0, 1.0))
		visual_root.rotation.y += delta * 2.4
		visual_root.rotation.x = sin(_t * 3.2) * 0.22
		if force_aura_ring:
			force_aura_ring.rotation.y -= delta * 3.8
			force_aura_ring.rotation.x = sin(_t * 2.8) * 0.35
	elif state == State.THROWN:
		throw_velocity.y -= 7.5 * delta
		global_position += throw_velocity * delta
		visual_root.rotation += Vector3(6.5, 9.0, 4.2) * delta
		if force_aura_ring:
			force_aura_ring.rotation.y += delta * 8.0

		# Détection d'impact sur la cible ou sur le sol / limites d'arène
		if is_instance_valid(throw_target):
			var target_center := throw_target.global_position + Vector3(0.0, 1.0, 0.0)
			if global_position.distance_to(target_center) < 1.25:
				break_now(throw_target)
				return
		if global_position.y <= 0.30 or absf(global_position.x) > 10.5 or absf(global_position.z) > 6.8:
			break_now(null)
