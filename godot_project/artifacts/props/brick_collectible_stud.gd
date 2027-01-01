class_name BrickCollectibleStud
extends Area3D

## Artefact réutilisable : Tenon LEGO lumineux à collecter (Or / Bleu / Violet)
## avec rotation, flottement sinusoïdal et détection de ramassage.

signal collected(value: int)

const LDrawLoader := preload("res://artifacts/ldraw_mesh_loader.gd")
const BrickMat := preload("res://scripts/brick_materials.gd")

@export var stud_value: int = 100
@export var stud_color: Color = Color("#F6C927")

var _mesh_node: Node3D
var _base_y: float = 0.0
var _t: float = 0.0


func setup(pos: Vector3, value: int = 100, color: Color = Color("#F6C927")) -> void:
	position = pos
	_base_y = pos.y
	stud_value = value
	stud_color = color
	_build()


func _build() -> void:
	for c in get_children():
		c.queue_free()

	var col := CollisionShape3D.new()
	var sph := SphereShape3D.new()
	sph.radius = 0.45
	col.shape = sph
	add_child(col)

	var stud_obj := "res://artifacts/meshes/plate_1x1_round.obj"
	if FileAccess.file_exists(ProjectSettings.globalize_path(stud_obj)):
		_mesh_node = LDrawLoader.create_mesh_instance(stud_obj, stud_color, 0.72, 0.14, 0.65)
		_mesh_node.scale = Vector3.ONE * 1.35
	else:
		var mi := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.18
		cyl.bottom_radius = 0.18
		cyl.height = 0.14
		mi.mesh = cyl
		mi.material_override = BrickMat.abs_plastic(stud_color, 0.75, 0.14, 0.65)
		_mesh_node = mi

	add_child(_mesh_node)
	body_entered.connect(_on_body_entered)


func _process(delta: float) -> void:
	_t += delta
	if _mesh_node:
		_mesh_node.rotation.y += delta * 2.6
		_mesh_node.position.y = sin(_t * 4.2) * 0.10


func _on_body_entered(body: Node3D) -> void:
	if body is CharacterBody3D:
		collected.emit(stud_value)
		queue_free()
