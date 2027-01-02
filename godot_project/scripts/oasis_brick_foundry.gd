class_name OasisBrickFoundry
extends Node3D

## Fonderie d'importation runtime .GLB / .GLTF adaptée de `xaviercallens/ReadyPlayerTogether`
## (`Oasis/scripts/tools/oasis_asset_manager.gd` & `Oasis/scripts/ai/runtime_asset_loader.gd`).
##
## Permet de charger en direct (sans bloquer la boucle 60/90 FPS VR) tout modèle 3D .glb/.gltf
## déposé dans `assets/custom_glb/` ou `assets/private_family/` (ignoré par Git), avec :
## - Auto-scaling sémantique (minifig, véhicule, décor, titan)
## - Option matériau plastique ABS LEGO verni (`BrickMaterials.abs_plastic`)
## - Génération automatique de collisions Jolt Physics (`create_trimesh_collision`)

signal asset_loaded(asset_name: String, node: Node3D)
signal asset_failed(asset_name: String, reason: String)

const BrickMat := preload("res://scripts/brick_materials.gd")

var loaded_nodes: Dictionary = {}


func list_available_glbs() -> Array[String]:
	var found: Array[String] = []
	var project_dir := ProjectSettings.globalize_path("res://")
	for rel in ["../assets/custom_glb", "../assets/private_family"]:
		var folder := project_dir.path_join(rel)
		if DirAccess.dir_exists_absolute(folder):
			var d := DirAccess.open(folder)
			if d:
				d.list_dir_begin()
				var fn := d.get_next()
				while not fn.is_empty():
					if not d.current_is_dir():
						var ext := fn.get_extension().to_lower()
						if ext == "glb" or ext == "gltf":
							found.append(folder.path_join(fn))
					fn = d.get_next()
	return found


func load_glb_threaded(abs_path: String, apply_lego_abs: bool = false, with_collision: bool = true) -> void:
	var aname := abs_path.get_file().get_basename()
	if not FileAccess.file_exists(abs_path):
		asset_failed.emit(aname, "Fichier introuvable : " + abs_path)
		return
	var thread := Thread.new()
	thread.start(_worker_import.bind(abs_path, aname, apply_lego_abs, with_collision, thread))


func load_glb_sync(abs_path: String, target_height_m: float = 2.0, apply_lego_abs: bool = false, with_collision: bool = false) -> Node3D:
	if not FileAccess.file_exists(abs_path):
		return null
	var gltf := GLTFDocument.new()
	var state := GLTFState.new()
	if gltf.append_from_file(abs_path, state) != OK:
		return null
	var generated := gltf.generate_scene(state)
	if generated == null:
		return null
	return _finalize_node(generated, abs_path.get_file().get_basename(), target_height_m, apply_lego_abs, with_collision)


func _worker_import(abs_path: String, aname: String, apply_lego_abs: bool, with_collision: bool, thread: Thread) -> void:
	var gltf := GLTFDocument.new()
	var state := GLTFState.new()
	var err := gltf.append_from_file(abs_path, state)
	if err != OK:
		call_deferred("_finish_thread_err", thread, aname, "Erreur GLTFDocument code %d" % err)
		return
	var generated := gltf.generate_scene(state)
	if generated == null:
		call_deferred("_finish_thread_err", thread, aname, "Scène GLB vide")
		return
	var target_h := _semantic_target_height(aname)
	var wrapped := _finalize_node(generated, aname, target_h, apply_lego_abs, with_collision)
	call_deferred("_finish_thread_ok", thread, aname, wrapped)


func _semantic_target_height(aname: String) -> float:
	var low := aname.to_lower()
	if "titan" in low or "giant" in low or "castle" in low or "ship" in low or "rocket" in low:
		return 8.0
	if "car" in low or "vehicle" in low or "shuttle" in low or "speeder" in low:
		return 2.6
	if "minifig" in low or "hero" in low or "char" in low or "robot" in low:
		return 1.95
	return 1.8


func _finalize_node(raw_node: Node3D, aname: String, target_h: float, apply_lego_abs: bool, with_collision: bool) -> Node3D:
	var wrap := Node3D.new()
	wrap.name = "Foundry_" + aname.validate_node_name()
	var bounds := _compute_aabb(raw_node)
	var h := maxf(bounds.size.y, 0.01)
	var sc := target_h / h
	raw_node.scale = Vector3.ONE * sc
	raw_node.position = Vector3(-bounds.get_center().x * sc, -bounds.position.y * sc, -bounds.get_center().z * sc)
	_process_meshes(raw_node, apply_lego_abs, with_collision)
	wrap.add_child(raw_node)
	return wrap


func _compute_aabb(root: Node) -> AABB:
	var has_box := false
	var total := AABB()
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is MeshInstance3D:
			var mi := cur as MeshInstance3D
			if mi.mesh != null:
				var b: AABB = mi.mesh.get_aabb()
				total = b if not has_box else total.merge(b)
				has_box = true
		for c in cur.get_children():
			stack.append(c)
	return total if has_box else AABB(Vector3(-0.5, 0.0, -0.5), Vector3(1.0, 1.0, 1.0))


func _process_meshes(node: Node, apply_lego_abs: bool, with_collision: bool) -> void:
	if node is MeshInstance3D:
		var mi := node as MeshInstance3D
		if with_collision and mi.mesh != null:
			mi.create_trimesh_collision()
		if apply_lego_abs and mi.mesh != null:
			for i in range(mi.mesh.get_surface_count()):
				var old_mat := mi.mesh.surface_get_material(i)
				var col := Color("#D8E0EA")
				if old_mat is StandardMaterial3D:
					col = (old_mat as StandardMaterial3D).albedo_color
				mi.set_surface_override_material(i, BrickMat.abs_plastic(col, 0.05, 0.14))
	for c in node.get_children():
		_process_meshes(c, apply_lego_abs, with_collision)


func _finish_thread_ok(thread: Thread, aname: String, node: Node3D) -> void:
	thread.wait_to_finish()
	add_child(node)
	loaded_nodes[aname] = node
	asset_loaded.emit(aname, node)


func _finish_thread_err(thread: Thread, aname: String, reason: String) -> void:
	thread.wait_to_finish()
	asset_failed.emit(aname, reason)
