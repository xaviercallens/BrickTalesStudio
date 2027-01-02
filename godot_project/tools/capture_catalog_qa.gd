extends Node3D

## Studio QA Automatique Catalogue :
## 1. Capture les 10 Scènes 3D LEGO (avec leurs 3 héros emblématiques en action)
## 2. Capture les 100 Personnages répartis en 6 planches de groupe par catégorie
## 3. Enregistre les séquences vidéo 30 FPS (60 frames = 2.0 s chacune) pour 4 mouvements thématiques !

const BrickCharScript := preload("res://scripts/brick_character.gd")
const SceneBuilderScript := preload("res://scripts/scene_builder_10.gd")
const BrickMat := preload("res://scripts/brick_materials.gd")

@onready var cam: Camera3D = $StudioCam
@onready var world_env: WorldEnvironment = $WorldEnvironment

var scene_builder: SceneBuilderScript
var actor_root: Node3D
var hud_label: Label
var out_root: String = ""

var all_chars: Array = []
var char_by_id: Dictionary = {}
var all_scenes: Array = []
var categories: Array = []


func _ready() -> void:
	var project_dir := ProjectSettings.globalize_path("res://")
	out_root = project_dir.path_join("../renders/qa_catalog")
	DirAccess.make_dir_recursive_absolute(out_root.path_join("scenes"))
	DirAccess.make_dir_recursive_absolute(out_root.path_join("categories"))
	DirAccess.make_dir_recursive_absolute(out_root.path_join("frames"))

	_load_catalogs(project_dir)

	scene_builder = SceneBuilderScript.new()
	add_child(scene_builder)

	actor_root = Node3D.new()
	add_child(actor_root)

	_build_hud()
	call_deferred("_run_all_qa")


func _load_catalogs(project_dir: String) -> void:
	var cp := project_dir.path_join("../story_engine/catalog/characters_100.json")
	var sp := project_dir.path_join("../story_engine/catalog/scenes_10.json")
	if FileAccess.file_exists(cp):
		var d: Variant = JSON.parse_string(FileAccess.get_file_as_string(cp))
		if typeof(d) == TYPE_DICTIONARY:
			categories = d.get("categories", [])
			all_chars = d.get("characters", [])
			for c in all_chars:
				char_by_id[str(c.get("id", ""))] = c
	if FileAccess.file_exists(sp):
		var ds: Variant = JSON.parse_string(FileAccess.get_file_as_string(sp))
		if typeof(ds) == TYPE_DICTIONARY:
			all_scenes = ds.get("scenes", [])


func _build_hud() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)
	var p := PanelContainer.new()
	p.position = Vector2(18, 14)
	canvas.add_child(p)
	hud_label = Label.new()
	hud_label.add_theme_font_size_override("font_size", 20)
	p.add_child(hud_label)


func _clear_actors() -> void:
	for c in actor_root.get_children():
		c.queue_free()


func _wait_frames(n: int = 4) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _snap(rel_path: String, title: String) -> void:
	hud_label.text = title
	await _wait_frames(5)
	var img := get_viewport().get_texture().get_image()
	var full := out_root.path_join(rel_path)
	img.save_png(full)
	print("[CAT-QA] Saved: ", rel_path)


func _spawn(cfg: Dictionary, pos: Vector3, yaw_deg: float, action: String, anim_t: float = 0.35) -> BrickCharScript:
	var ch: BrickCharScript = BrickCharScript.new()
	actor_root.add_child(ch)
	ch.setup(cfg)
	ch.position = pos
	ch.rotation_degrees.y = yaw_deg
	ch.set_saber_ignited(true)
	ch.set_action(action, true)
	ch.anim_time = anim_t
	for _k in range(18):
		ch.update_animation(0.03)
	return ch


func _run_all_qa() -> void:
	# 1. CAPTURE DES 10 SCÈNES 3D AVEC LEURS HÉROS EMBLÉMATIQUES
	for i in range(all_scenes.size()):
		var sc: Dictionary = all_scenes[i]
		var sid: String = str(sc.get("id", "galaxie_hangar"))
		_clear_actors()
		scene_builder.build_scene(sid, world_env)
		await _wait_frames(3)
		var defs: Array = sc.get("default_heroes", ["leo", "zara", "brik2"])
		var xs := [-2.6, 0.0, 2.6]
		var yaws := [158.0, 180.0, 202.0]
		for k in range(mini(3, defs.size())):
			var cid: String = str(defs[k])
			if char_by_id.has(cid):
				var cfg: Dictionary = char_by_id[cid]
				_spawn(cfg, Vector3(xs[k], 0.25, 1.4), yaws[k], str(cfg.get("signature_action", "hero_super_pose")))
		cam.look_at_from_position(Vector3(0.0, 9.2, 20.5), Vector3(0.0, 2.6, -5.5), Vector3.UP)
		await _snap("scenes/scene_%02d_%s.png" % [i + 1, sid], "Grande Scène %02d/10 : %s (72x64 m)" % [i + 1, str(sc.get("name", sid))])

	if "--scenes-only" in OS.get_cmdline_user_args():
		print("[CAT-QA] SCENES-ONLY DONE!")
		get_tree().quit(0)
		return

	# 2. CAPTURE DES 100 PERSONNAGES (6 PLANCHES PAR CATÉGORIE — TOUS LES 100 VISIBLES !)
	scene_builder.build_scene("cite_super_genial", world_env)
	await _wait_frames(2)
	for ci in range(categories.size()):
		var cat: Dictionary = categories[ci]
		var cat_id: String = str(cat.get("id", ""))
		var cat_lbl: String = str(cat.get("label", cat_id))
		var members: Array = []
		for c in all_chars:
			if str(c.get("category", "")) == cat_id:
				members.append(c)

		_clear_actors()
		# 2 rangées propres (rangée avant + rangée arrière surélevée) pour voir tous les 16-18 personnages !
		var per_row := int(ceil(float(members.size()) / 2.0))
		for idx in range(members.size()):
			var row := idx / per_row
			var col := idx % per_row
			var row_cnt := per_row if row == 0 else (members.size() - per_row)
			var x := (float(col) - float(row_cnt - 1) * 0.5) * 1.42
			var z := 1.45 if row == 0 else -0.65
			var y := 0.25 if row == 0 else 0.95
			var cfg: Dictionary = members[idx]
			var pose_act := str(cfg.get("signature_action", "guard"))
			if pose_act == "jump_flip" or pose_act == "spin_attack":
				pose_act = "hero_super_pose"
			_spawn(cfg, Vector3(x, y, z), 180.0, pose_act, 0.2 + idx * 0.08)
		# Gradin arrière discret pour la 2e rangée
		var riser := MeshInstance3D.new()
		var rbox := BoxMesh.new()
		rbox.size = Vector3(14.5, 0.70, 1.5)
		riser.mesh = rbox
		riser.material_override = BrickMat.abs_plastic(Color(str(cat.get("color", "#38BDF8"))).darkened(0.45), 0.08, 0.14)
		riser.position = Vector3(0.0, 0.60, -0.65)
		actor_root.add_child(riser)

		cam.look_at_from_position(Vector3(0.0, 3.0, 9.6), Vector3(0.0, 1.45, 0.2), Vector3.UP)
		await _snap("categories/cat_%02d_%s.png" % [ci + 1, cat_id], "Catégorie %d/6 : %s (%d héros)" % [ci + 1, cat_lbl, members.size()])

	# 3. CAPTURE VIDÉO 30 FPS (60 FRAMES = 2.0 s) DE 4 MOUVEMENTS THÉMATIQUES CLÉS !
	var motion_clips := [
		{"name": "01_pirate_flourish", "scene": "baie_corsaires", "heroes": ["pir_barbe", "pir_elena"], "action": "pirate_flourish", "title": "Mouvement Corsaires : Moulinet de Sabre"},
		{"name": "02_cubic_mine_swing", "scene": "monde_cubique", "heroes": ["cube_alex", "cube_clara"], "action": "mine_swing", "title": "Mouvement Cubique : Coup de Pioche Diamant"},
		{"name": "03_super_hero_jump", "scene": "metropole_heros", "heroes": ["sup_solaire", "sup_bouclier"], "action": "jump_flip", "title": "Mouvement Super-Héros : Salto & Pose Puissance"},
		{"name": "04_super_genial_dance", "scene": "cite_super_genial", "heroes": ["rig_emile", "rig_chat", "rig_dj"], "action": "super_genial_dance", "title": "Mouvement Rigolo : Danse « Tout est Super Génial ! »"},
	]
	for clip in motion_clips:
		var cname: String = str(clip["name"])
		var fdir := out_root.path_join("frames").path_join(cname)
		DirAccess.make_dir_recursive_absolute(fdir)
		_clear_actors()
		scene_builder.build_scene(str(clip["scene"]), world_env)
		await _wait_frames(3)
		var spawned: Array[BrickCharScript] = []
		var hlist: Array = clip["heroes"]
		for k in range(hlist.size()):
			var cid: String = str(hlist[k])
			if char_by_id.has(cid):
				var x := (float(k) - float(hlist.size() - 1) * 0.5) * 2.1
				var ch := _spawn(char_by_id[cid], Vector3(x, 0.25, 0.6), 180.0, str(clip["action"]), 0.0)
				spawned.append(ch)
		cam.look_at_from_position(Vector3(0.0, 2.5, 6.4), Vector3(0.0, 1.3, 0.2), Vector3.UP)
		hud_label.text = str(clip["title"])
		await _wait_frames(2)
		for f in range(60):
			for ch in spawned:
				ch.update_animation(1.0 / 30.0)
			scene_builder.step_animation(1.0 / 30.0)
			await get_tree().process_frame
			var img := get_viewport().get_texture().get_image()
			img.save_png(fdir.path_join("frame_%03d.png" % f))
		print("[CAT-QA-VID] Recorded 60 frames (2.0s @ 30 FPS): ", cname)

	print("[CAT-QA] ALL DONE!")
	get_tree().quit(0)
