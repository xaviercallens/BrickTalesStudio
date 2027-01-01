extends Node3D

## Studio automatique de capture d'écran QA v2 (ambiance Light My Bricks sombre +
## sabres LED polycarbonate + traînées laser + pouvoir de la Force + grands sauts).

const BrickCharScript := preload("res://scripts/brick_character.gd")
const DuelArenaScript := preload("res://scripts/duel_arena.gd")
const BrickMat := preload("res://scripts/brick_materials.gd")

@onready var cam: Camera3D = $StudioCam
@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var key_light: DirectionalLight3D = $KeyLight
@onready var fill_light: DirectionalLight3D = $FillLight

var out_dir: String = ""
var stage_root: Node3D
var hud_label: Label


func _ready() -> void:
	var project_dir := ProjectSettings.globalize_path("res://")
	out_dir = project_dir.path_join("../renders/qa")
	DirAccess.make_dir_recursive_absolute(out_dir)

	_setup_dark_cinematic_env()
	_setup_hud()
	stage_root = Node3D.new()
	add_child(stage_root)

	call_deferred("_run_capture_sequence")


func _setup_dark_cinematic_env() -> void:
	key_light.light_color = Color("#DCE8FF")
	key_light.light_energy = 0.78
	fill_light.light_color = Color("#4B7BFF")
	fill_light.light_energy = 0.48

	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color("#040710")
	sm.sky_horizon_color = Color("#121A2E")
	sm.ground_bottom_color = Color("#05070E")
	sm.ground_horizon_color = Color("#0E1424")
	sky.sky_material = sm

	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#283552")
	env.ambient_light_energy = 0.52
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.ssao_enabled = true
	env.ssao_intensity = 1.65
	env.ssr_enabled = true
	env.glow_enabled = true
	env.glow_hdr_threshold = 1.15
	env.glow_intensity = 0.72
	env.glow_bloom = 0.22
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


func _add_obsidian_studio_floor() -> void:
	var floor_mesh := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(24.0, 0.2, 16.0)
	floor_mesh.mesh = box
	floor_mesh.material_override = BrickMat.abs_plastic(Color("#0D111A"), 0.28, 0.06, 0.0, 0.98)
	floor_mesh.position = Vector3(0.0, -0.1, 0.0)
	stage_root.add_child(floor_mesh)


func _wait_frames(n: int = 6) -> void:
	for _i in range(n):
		await get_tree().process_frame


func _snap(filename: String, title: String) -> void:
	hud_label.text = title
	await _wait_frames(7)
	var img := get_viewport().get_texture().get_image()
	var full := out_dir.path_join(filename)
	img.save_png(full)
	print("[QA-SNAP] Saved: ", full)


func _spawn_hero(cfg: Dictionary, pos: Vector3, yaw_deg: float, action: String, ignited: bool, anim_t: float = 0.25) -> BrickCharScript:
	var ch: BrickCharScript = BrickCharScript.new()
	stage_root.add_child(ch)
	ch.setup(cfg)
	ch.position = pos
	ch.rotation_degrees.y = yaw_deg
	ch.set_saber_ignited(ignited)
	ch.set_action(action)
	ch.anim_time = anim_t
	for _k in range(25):
		ch.update_animation(0.04)
	return ch


func _run_capture_sequence() -> void:
	var leo_cfg := {
		"id": "leo", "name": "Léo le Chevalier", "archetype": "knight",
		"primary_color": "#1252C4", "accent_color": "#F5C724", "saber_color": "#1498FF"
	}
	var leo_green := {
		"id": "leo_g", "name": "Maître Émeraude", "archetype": "knight",
		"primary_color": "#1C7A3C", "accent_color": "#E6B830", "saber_color": "#18F048"
	}
	var leo_purple := {
		"id": "leo_p", "name": "Gardien Violet", "archetype": "knight",
		"primary_color": "#4E2A8E", "accent_color": "#D4A034", "saber_color": "#C824FF"
	}
	var zara_cfg := {
		"id": "zara", "name": "Capitaine Zara", "archetype": "captain",
		"primary_color": "#D61E2A", "accent_color": "#171B24", "saber_color": "#FF1828"
	}
	var brik2_cfg := {
		"id": "brik2", "name": "BRIK-2 le Droïde", "archetype": "droid",
		"primary_color": "#F4F6FA", "accent_color": "#1252C4", "saber_color": "#000000"
	}

	# 1. Vitrine Sabres LED (inspirée Light My Bricks — 4 couleurs de sabres sur sol obsidienne)
	_clear_stage()
	_add_obsidian_studio_floor()
	_spawn_hero(leo_purple, Vector3(-2.7, 0.0, 0.0), 175.0, "guard", true, 0.2)
	_spawn_hero(leo_green,  Vector3(-0.9, 0.0, 0.0), 178.0, "guard", true, 0.2)
	_spawn_hero(zara_cfg,   Vector3(0.9, 0.0, 0.0),  182.0, "guard", true, 0.2)
	_spawn_hero(leo_cfg,    Vector3(2.7, 0.0, 0.0),  185.0, "guard", true, 0.2)
	cam.look_at_from_position(Vector3(0.0, 1.55, 5.2), Vector3(0.0, 0.95, 0.0), Vector3.UP)
	await _snap("01_saber_colors_showcase.png", "QA v2 01 — Couleurs & Sabres LED Polycarbonate (Violet | Vert | Rouge | Bleu)")

	# 2. Coup Laser avec traînée plasma en arc + étincelles !
	_clear_stage()
	var arena: DuelArenaScript = DuelArenaScript.new()
	stage_root.add_child(arena)
	arena.build_arena()
	var l2 := _spawn_hero(leo_cfg, Vector3(-1.1, 0.25, 0.0), -90.0, "slash_right", true, 0.14)
	var z2 := _spawn_hero(zara_cfg, Vector3(1.1, 0.25, 0.0), 90.0, "slash_left", true, 0.14)
	arena.spawn_clash_sparks((l2.get_blade_tip_global_position() + z2.get_blade_tip_global_position()) * 0.5, 26)
	arena.spawn_force_shockwave(Vector3(0.0, 1.25, 0.0), Color("#1498FF"))
	cam.look_at_from_position(Vector3(0.0, 2.05, 4.4), Vector3(0.0, 1.25, 0.0), Vector3.UP)
	await _snap("02_saber_slash_arc.png", "QA v2 02 — Coup Laser avec Traînée Plasma en Arc & Étincelles")

	# 3. Pouvoir de la Force : Léo soulève la caisse rouge avec rayon télékinétique + halo !
	_clear_stage()
	var arena3: DuelArenaScript = DuelArenaScript.new()
	stage_root.add_child(arena3)
	arena3.build_arena()
	var l3 := _spawn_hero(leo_cfg, Vector3(-2.4, 0.25, 0.2), -90.0, "force_lift", true, 0.2)
	_spawn_hero(zara_cfg, Vector3(2.4, 0.25, 0.2), 90.0, "guard", true, 0.2)
	var crate0 := arena3.get_throwable(0)
	crate0.force_grab(l3, Color("#1498FF"))
	l3.set_force_target(crate0)
	for _f in range(30):
		crate0._process(0.05)
		l3.update_animation(0.05)
	arena3.spawn_force_shockwave(crate0.global_position, Color("#1498FF"))
	cam.look_at_from_position(Vector3(0.0, 2.45, 5.8), Vector3(0.0, 1.55, 0.2), Vector3.UP)
	await _snap("03_force_telekinesis.png", "QA v2 03 — Pouvoir de la Force : Lévitation & Projection d'un Objet LEGO")

	# 4. Grand Saut Héroïque Jedi (2.85 m au-dessus du pont !)
	_clear_stage()
	var arena4: DuelArenaScript = DuelArenaScript.new()
	stage_root.add_child(arena4)
	arena4.build_arena()
	_spawn_hero(leo_cfg, Vector3(-1.4, 0.25, 0.0), -90.0, "jump_flip", true, 0.32)
	_spawn_hero(zara_cfg, Vector3(1.8, 0.25, 0.0), 90.0, "guard", true, 0.2)
	arena4.spawn_force_shockwave(Vector3(-1.4, 0.35, 0.0), Color("#1498FF"))
	cam.look_at_from_position(Vector3(0.2, 2.4, 6.4), Vector3(0.0, 1.75, 0.0), Vector3.UP)
	await _snap("04_high_force_jump.png", "QA v2 04 — Grand Saut Héroïque Jedi par-dessus le Pont")

	# 5. Duel Clash Lock dans le nouveau Hangar Sombre Lumineux !
	_clear_stage()
	var arena5: DuelArenaScript = DuelArenaScript.new()
	stage_root.add_child(arena5)
	arena5.build_arena()
	var l5 := _spawn_hero(leo_cfg, Vector3(-1.05, 0.25, 0.0), -90.0, "clash_lock", true, 0.25)
	var z5 := _spawn_hero(zara_cfg, Vector3(1.05, 0.25, 0.0), 90.0, "clash_lock", true, 0.25)
	_spawn_hero(brik2_cfg, Vector3(0.0, 0.70, -4.5), 180.0, "cheer", false, 0.25)
	arena5.spawn_clash_sparks((l5.get_blade_tip_global_position() + z5.get_blade_tip_global_position()) * 0.5, 24)
	cam.look_at_from_position(Vector3(0.0, 1.85, 4.15), Vector3(0.0, 1.25, 0.0), Vector3.UP)
	await _snap("05_arena_duel_clash_v2.png", "QA v2 05 — Duel Hangar Spatial (Portail Violet + Reflets Sabres)")

	# 6. Vue d'ensemble Hangar Spatial
	cam.look_at_from_position(Vector3(1.6, 4.8, 10.2), Vector3(0.0, 1.4, -0.8), Vector3.UP)
	await _snap("06_arena_overview_v2.png", "QA v2 06 — Vue d'ensemble Hangar Spatial & Objets de la Force")

	print("[QA-SNAP] All 6 QA v2 screenshots captured successfully.")
	get_tree().quit()
