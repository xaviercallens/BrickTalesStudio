extends Node3D

## Studio automatique de capture d'écran QA pour vérifier visuellement
## chaque artefact LEGO (personnages, poses, briques, objets, arène et duel).

const BrickCharScript := preload("res://scripts/brick_character.gd")
const DuelArenaScript := preload("res://scripts/duel_arena.gd")
const LDrawLoader := preload("res://artifacts/ldraw_mesh_loader.gd")
const BrickMat := preload("res://scripts/brick_materials.gd")

@onready var cam: Camera3D = $StudioCam
@onready var world_env: WorldEnvironment = $WorldEnvironment

var out_dir: String = ""
var stage_root: Node3D
var hud_label: Label


func _ready() -> void:
	var project_dir := ProjectSettings.globalize_path("res://")
	out_dir = project_dir.path_join("../renders/qa")
	DirAccess.make_dir_recursive_absolute(out_dir)

	_setup_studio_env()
	_setup_hud()
	stage_root = Node3D.new()
	add_child(stage_root)

	call_deferred("_run_capture_sequence")


func _setup_studio_env() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color("#1A2B4C")
	sm.sky_horizon_color = Color("#E8A472")
	sm.ground_bottom_color = Color("#2C2420")
	sm.ground_horizon_color = Color("#A87E5B")
	sky.sky_material = sm

	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.65
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.0
	env.ssao_enabled = true
	env.ssao_intensity = 1.45
	env.glow_enabled = true
	env.glow_hdr_threshold = 1.45
	env.glow_intensity = 0.55
	env.glow_bloom = 0.12
	world_env.environment = env


func _setup_hud() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)
	var panel := PanelContainer.new()
	panel.position = Vector2(18, 16)
	canvas.add_child(panel)
	hud_label = Label.new()
	hud_label.add_theme_font_size_override("font_size", 20)
	panel.add_child(hud_label)


func _clear_stage() -> void:
	for c in stage_root.get_children():
		c.queue_free()


func _add_studio_floor() -> void:
	var floor_mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(24.0, 0.2, 16.0)
	floor_mesh.mesh = box
	floor_mesh.material_override = BrickMat.abs_plastic(Color("#475161"), 0.02, 0.28, 0.0, 0.45)
	floor_mesh.position = Vector3(0.0, -0.1, 0.0)
	stage_root.add_child(floor_mesh)


func _wait_frames(n: int = 5) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _snap(filename: String, title: String) -> void:
	hud_label.text = title
	await _wait_frames(6)
	var img := get_viewport().get_texture().get_image()
	var full := out_dir.path_join(filename)
	img.save_png(full)
	print("[QA-SNAP] Saved: ", full)


func _spawn_hero(cfg: Dictionary, pos: Vector3, yaw_deg: float, action: String, ignited: bool, anim_t: float = 0.4) -> BrickCharScript:
	var ch: BrickCharScript = BrickCharScript.new()
	stage_root.add_child(ch)
	ch.setup(cfg)
	ch.position = pos
	ch.rotation_degrees.y = yaw_deg
	ch.set_saber_ignited(ignited)
	ch.set_action(action)
	# Avancer l'animation instantanément jusqu'à la pose voulue
	ch.anim_time = anim_t
	for _k in range(25):
		ch.update_animation(0.05)
	return ch


func _run_capture_sequence() -> void:
	var leo_cfg := {
		"id": "leo", "name": "Léo le Chevalier", "archetype": "knight",
		"primary_color": "#1E62C8", "accent_color": "#F2C94C", "saber_color": "#33E6FF"
	}
	var zara_cfg := {
		"id": "zara", "name": "Capitaine Zara", "archetype": "captain",
		"primary_color": "#C92A2A", "accent_color": "#232730", "saber_color": "#FF3B5C"
	}
	var brik2_cfg := {
		"id": "brik2", "name": "BRIK-2 le Droïde", "archetype": "droid",
		"primary_color": "#F4F6FA", "accent_color": "#1B52B8", "saber_color": "#000000"
	}

	# 1. Turntable Léo (Face, 3/4, Profil, Dos) — vérification orientation & bras !
	_clear_stage()
	_add_studio_floor()
	_spawn_hero(leo_cfg, Vector3(-2.7, 0.0, 0.0), 180.0, "idle", true, 0.1)   # Face caméra (+Z)
	_spawn_hero(leo_cfg, Vector3(-0.9, 0.0, 0.0), 140.0, "guard", true, 0.2)  # 3/4 face en garde
	_spawn_hero(leo_cfg, Vector3(0.9, 0.0, 0.0), 90.0, "guard", true, 0.2)    # Profil droit en garde
	_spawn_hero(leo_cfg, Vector3(2.7, 0.0, 0.0), 0.0, "idle", true, 0.1)      # Dos
	cam.look_at_from_position(Vector3(0.0, 1.55, 5.4), Vector3(0.0, 0.95, 0.0), Vector3.UP)
	await _snap("01_turntable_leo.png", "QA 01 — Léo Turntable : Face | 3/4 Garde | Profil Garde | Dos")

	# 2. Zara & BRIK-2 (Face, 3/4, Dos cape)
	_clear_stage()
	_add_studio_floor()
	_spawn_hero(zara_cfg, Vector3(-2.4, 0.0, 0.0), 180.0, "guard", true, 0.2)
	_spawn_hero(zara_cfg, Vector3(-0.6, 0.0, 0.0), 125.0, "slash_right", true, 0.15)
	_spawn_hero(zara_cfg, Vector3(1.1, 0.0, 0.0), 15.0, "idle", false, 0.2)   # Dos avec cape
	_spawn_hero(brik2_cfg, Vector3(2.6, 0.0, 0.0), 160.0, "droid_spin", false, 0.2)
	cam.look_at_from_position(Vector3(0.0, 1.55, 5.4), Vector3(0.1, 0.95, 0.0), Vector3.UP)
	await _snap("02_turntable_zara_brik2.png", "QA 02 — Zara (Face Garde | Slash | Dos Cape) & BRIK-2")

	# 3. Bibliothèque d'Actions Clés (5 poses côte à côte en 3/4 profil)
	_clear_stage()
	_add_studio_floor()
	var poses := ["guard", "walk", "slash_right", "block", "cheer"]
	for i in range(poses.size()):
		var x := -3.6 + i * 1.8
		_spawn_hero(leo_cfg, Vector3(x, 0.0, 0.0), 130.0, poses[i], poses[i] != "cheer", 0.18)
	cam.look_at_from_position(Vector3(0.0, 1.8, 6.6), Vector3(0.0, 1.0, 0.0), Vector3.UP)
	await _snap("03_key_actions_sheet.png", "QA 03 — Actions Clés : Guard | Walk | Slash | Block | Cheer")

	# 4. Artefacts Briques & Objets LDraw en gros plan
	_clear_stage()
	_add_studio_floor()
	var brick_specs := [
		["res://artifacts/meshes/brick_2x4.obj", Color("#D92B2B"), Vector3(-2.4, 0.0, 0.0)],
		["res://artifacts/meshes/brick_2x2.obj", Color("#1E62C8"), Vector3(-1.0, 0.0, 0.0)],
		["res://artifacts/meshes/slope_2x2.obj", Color("#F2C94C"), Vector3(0.3, 0.0, 0.0)],
		["res://artifacts/meshes/crate.obj", Color("#2FA866"), Vector3(1.7, 0.0, 0.0)],
		["res://artifacts/meshes/crystal.obj", Color("#33E6FF"), Vector3(3.0, 0.0, 0.0)],
	]
	for sp in brick_specs:
		var p: String = sp[0]
		if FileAccess.file_exists(ProjectSettings.globalize_path(p)):
			var is_crys := p.ends_with("crystal.obj")
			var mi := LDrawLoader.create_mesh_instance(p, sp[1], 0.03, 0.12, 3.2 if is_crys else 0.0)
			mi.position = sp[2]
			if p.ends_with("slope_2x2.obj"):
				mi.rotation_degrees.y = 145.0
			else:
				mi.rotation_degrees.y = 22.0
			stage_root.add_child(mi)
	cam.look_at_from_position(Vector3(0.3, 1.7, 4.2), Vector3(0.3, 0.45, 0.0), Vector3.UP)
	await _snap("04_ldraw_bricks_props.png", "QA 04 — Artefacts Briques LDraw : 2x4 | 2x2 | Pente | Caisse | Cristal")

	# 5. Scène complète Arène + Duel Clash Lock en gros plan !
	_clear_stage()
	var arena: DuelArenaScript = DuelArenaScript.new()
	stage_root.add_child(arena)
	arena.build_arena()
	var leo := _spawn_hero(leo_cfg, Vector3(-1.05, 0.25, 0.0), -90.0, "clash_lock", true, 0.3)
	var zara := _spawn_hero(zara_cfg, Vector3(1.05, 0.25, 0.0), 90.0, "clash_lock", true, 0.3)
	_spawn_hero(brik2_cfg, Vector3(0.0, 0.70, -4.5), 180.0, "cheer", false, 0.3)
	arena.spawn_clash_sparks((leo.get_blade_tip_global_position() + zara.get_blade_tip_global_position()) * 0.5, 22)
	cam.look_at_from_position(Vector3(0.0, 1.95, 4.1), Vector3(0.0, 1.25, 0.0), Vector3.UP)
	await _snap("05_arena_duel_clash.png", "QA 05 — Duel Clash Lock dans l'Arène Briques")

	# 6. Vue d'ensemble Arène + Vaisseau + Pont + Plateformes
	cam.look_at_from_position(Vector3(1.5, 4.8, 10.2), Vector3(0.0, 1.2, -0.8), Vector3.UP)
	await _snap("06_arena_overview.png", "QA 06 — Vue d'ensemble de la Scène Arène Briques")

	print("[QA-SNAP] All 6 QA screenshots captured successfully.")
	get_tree().quit()
