extends Node3D

## Studio QA Vidéo & Mouvements Clés (30 FPS natifs -> analyse 10 FPS)
## Enregistre 4 séquences vidéo déterministes (pas fixe dt = 1/30 s) des mouvements clés
## et de leurs transitions physiques (Jolt Physics + Ressorts 2e ordre).

const BrickCharScript := preload("res://scripts/brick_character.gd")
const DuelArenaScript := preload("res://scripts/duel_arena.gd")

@onready var cam: Camera3D = $StudioCam
@onready var world_env: WorldEnvironment = $WorldEnvironment

const CAPTURE_FPS := 30
const DT := 1.0 / 30.0

var base_out_dir: String = ""
var stage_root: Node3D
var hud_label: Label


func _ready() -> void:
	var project_dir := ProjectSettings.globalize_path("res://")
	base_out_dir = project_dir.path_join("../renders/qa_videos/frames")
	DirAccess.make_dir_recursive_absolute(base_out_dir)

	_setup_env()
	_setup_hud()
	stage_root = Node3D.new()
	add_child(stage_root)

	call_deferred("_record_all_clips")


func _setup_env() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color("#050812")
	sm.sky_horizon_color = Color("#141C32")
	sm.ground_bottom_color = Color("#060810")
	sm.ground_horizon_color = Color("#101626")
	sky.sky_material = sm

	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#2C3856")
	env.ambient_light_energy = 0.56
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.06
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
	panel.position = Vector2(16, 14)
	canvas.add_child(panel)
	hud_label = Label.new()
	hud_label.add_theme_font_size_override("font_size", 18)
	panel.add_child(hud_label)


func _clear_stage() -> void:
	for c in stage_root.get_children():
		c.queue_free()


func _spawn_cast(arena: DuelArenaScript) -> Dictionary:
	var leo_cfg := {
		"id": "leo", "name": "Léo le Chevalier", "archetype": "knight",
		"primary_color": "#1252C4", "accent_color": "#F5C724", "saber_color": "#1498FF"
	}
	var zara_cfg := {
		"id": "zara", "name": "Capitaine Zara", "archetype": "captain",
		"primary_color": "#D61E2A", "accent_color": "#171B24", "saber_color": "#FF1828"
	}
	var brik2_cfg := {
		"id": "brik2", "name": "BRIK-2", "archetype": "droid",
		"primary_color": "#F4F6FA", "accent_color": "#1252C4", "saber_color": "#000000"
	}

	var leo: BrickCharScript = BrickCharScript.new()
	stage_root.add_child(leo)
	leo.setup(leo_cfg)
	leo.set_saber_ignited(true)

	var zara: BrickCharScript = BrickCharScript.new()
	stage_root.add_child(zara)
	zara.setup(zara_cfg)
	zara.set_saber_ignited(true)

	var brik2: BrickCharScript = BrickCharScript.new()
	stage_root.add_child(brik2)
	brik2.setup(brik2_cfg)
	brik2.look_at_from_position(Vector3(0.0, 0.70, -4.5), Vector3(0.0, 0.70, 2.0), Vector3.UP)

	# Warmup lame allumée
	for _i in range(20):
		leo.update_animation(0.05)
		zara.update_animation(0.05)

	return {"leo": leo, "zara": zara, "brik2": brik2, "arena": arena}


func _save_frame(clip_dir: String, frame_idx: int) -> void:
	await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	# Redimensionner proprement à 640x360 pour encodage rapide & planches 10 FPS ultra nettes
	img.resize(640, 360, Image.INTERPOLATE_BILINEAR)
	img.save_png(clip_dir.path_join("f_%04d.png" % frame_idx))


func _record_clip_1_slash_120() -> void:
	var clip_dir := base_out_dir.path_join("01_slash_diag_120")
	DirAccess.make_dir_recursive_absolute(clip_dir)
	_clear_stage()

	var arena: DuelArenaScript = DuelArenaScript.new()
	stage_root.add_child(arena)
	arena.build_arena()
	var cast := _spawn_cast(arena)
	var leo: BrickCharScript = cast["leo"]
	var zara: BrickCharScript = cast["zara"]
	zara.visible = false

	# Léo face caméra 3/4 pour bien voir le coup Haut-Droite -> Bas-Gauche rentrant de 120° !
	leo.position = Vector3(0.0, 0.25, 0.2)
	leo.rotation_degrees.y = 162.0
	leo.set_action("guard")
	cam.look_at_from_position(Vector3(0.35, 1.85, 4.15), Vector3(0.0, 1.15, 0.0), Vector3.UP)
	await get_tree().process_frame

	var total_frames := CAPTURE_FPS * 3 # 3.0 s (90 images)
	for f in range(total_frames):
		var t := float(f) * DT
		if f == 15: # 0.5 s : démarrage du coup laser diagonal 120°
			leo.set_action("slash_diag_120", true)
		elif f == 45: # 1.5 s : retour fluide en garde
			leo.set_action("guard")
		elif f == 63: # 2.1 s : transition fluide vers parade diagonale
			leo.set_action("block")

		if f == 27: # milieu de frappe : étincelles d'énergie
			arena.spawn_clash_sparks(leo.get_blade_tip_global_position(), 14)

		leo.update_animation(DT)
		arena.step_fx(DT)
		hud_label.text = "Clip 01 — Coup Laser 120° (Haut-Droite -> Bas-Gauche) | t=%.2fs | %s" % [t, leo.current_action]
		await _save_frame(clip_dir, f)

	print("[QA-VID] Clip 01 recorded (90 frames @ 30fps).")


func _record_clip_2_force_throw() -> void:
	var clip_dir := base_out_dir.path_join("02_force_lift_throw")
	DirAccess.make_dir_recursive_absolute(clip_dir)
	_clear_stage()

	var arena: DuelArenaScript = DuelArenaScript.new()
	stage_root.add_child(arena)
	arena.build_arena()
	var cast := _spawn_cast(arena)
	var leo: BrickCharScript = cast["leo"]
	var zara: BrickCharScript = cast["zara"]

	leo.position = Vector3(-2.6, 0.25, 0.2)
	zara.position = Vector3(2.6, 0.25, 0.2)
	leo.look_at(Vector3(zara.position.x, leo.position.y, zara.position.z), Vector3.UP)
	zara.look_at(Vector3(leo.position.x, zara.position.y, leo.position.z), Vector3.UP)
	leo.set_action("guard")
	zara.set_action("guard")
	cam.look_at_from_position(Vector3(0.0, 2.55, 6.4), Vector3(0.0, 1.45, 0.2), Vector3.UP)
	await get_tree().process_frame

	var crate0 := arena.get_throwable(0)
	var total_frames := CAPTURE_FPS * 3 # 3.0 s
	for f in range(total_frames):
		var t := float(f) * DT
		if f == 12: # 0.4 s : Lévitation de la Force !
			leo.set_action("force_lift")
			crate0.force_grab(leo, Color("#1498FF"))
			leo.set_force_target(crate0)
			arena.spawn_force_shockwave(crate0.global_position, Color("#1498FF"))
		elif f == 45: # 1.5 s : Projection sur Zara !
			leo.set_action("force_throw", true)
			leo.set_force_target(null)
			crate0.force_throw_at(zara.global_position + Vector3(0.0, 1.1, 0.0), zara, 16.5)
			arena.spawn_force_shockwave(leo.global_position + Vector3(0.9, 1.2, 0.0), Color("#1498FF"))
		elif f == 54: # Impact / esquive Zara
			zara.set_action("knockback")
		elif f == 72: # Retour fluide en garde
			leo.set_action("guard")
			zara.set_action("guard")

		leo.update_animation(DT)
		zara.update_animation(DT)
		crate0._process(DT)
		arena.step_fx(DT)
		hud_label.text = "Clip 02 — Pouvoir de la Force (Saisir & Jeter) | t=%.2fs | Léo:%s" % [t, leo.current_action]
		await _save_frame(clip_dir, f)

	print("[QA-VID] Clip 02 recorded (90 frames @ 30fps).")


func _record_clip_3_jump_to_slash() -> void:
	var clip_dir := base_out_dir.path_join("03_jump_to_slash")
	DirAccess.make_dir_recursive_absolute(clip_dir)
	_clear_stage()

	var arena: DuelArenaScript = DuelArenaScript.new()
	stage_root.add_child(arena)
	arena.build_arena()
	var cast := _spawn_cast(arena)
	var leo: BrickCharScript = cast["leo"]
	var zara: BrickCharScript = cast["zara"]

	leo.position = Vector3(-3.4, 0.25, 0.0)
	zara.position = Vector3(2.2, 0.25, 0.0)
	leo.look_at(Vector3(zara.position.x, leo.position.y, zara.position.z), Vector3.UP)
	zara.look_at(Vector3(leo.position.x, zara.position.y, leo.position.z), Vector3.UP)
	leo.set_action("run")
	zara.set_action("guard")
	cam.look_at_from_position(Vector3(-0.2, 2.75, 7.6), Vector3(0.0, 1.95, 0.0), Vector3.UP)
	await get_tree().process_frame

	var total_frames := CAPTURE_FPS * 3 # 3.0 s
	for f in range(total_frames):
		var t := float(f) * DT
		if f < 15:
			leo.position.x = lerpf(-3.4, -2.0, float(f) / 15.0)
		elif f == 15: # 0.5 s : Grand Saut Jedi 2.85 m !
			leo.set_action("jump_flip", true)
			arena.spawn_force_shockwave(leo.global_position + Vector3(0.0, 0.15, 0.0), Color("#1498FF"))
		elif f > 15 and f < 45:
			leo.position.x = lerpf(-2.0, 0.7, float(f - 15) / 30.0)
		elif f == 45: # 1.5 s : Réception directement enchaînée en Coup Laser 120° !
			leo.set_action("slash_diag_120", true)
			zara.set_action("block")
		elif f == 56:
			arena.spawn_clash_sparks((leo.get_blade_tip_global_position() + zara.get_blade_tip_global_position()) * 0.5, 22)
		elif f == 74:
			leo.set_action("guard")
			zara.set_action("guard")

		leo.update_animation(DT)
		zara.update_animation(DT)
		arena.step_fx(DT)
		hud_label.text = "Clip 03 — Transition Course -> Grand Saut -> Coup 120° | t=%.2fs | %s" % [t, leo.current_action]
		await _save_frame(clip_dir, f)

	print("[QA-VID] Clip 03 recorded (90 frames @ 30fps).")


func _record_clip_4_duel_transitions() -> void:
	var clip_dir := base_out_dir.path_join("04_duel_transitions")
	DirAccess.make_dir_recursive_absolute(clip_dir)
	_clear_stage()

	var arena: DuelArenaScript = DuelArenaScript.new()
	stage_root.add_child(arena)
	arena.build_arena()
	var cast := _spawn_cast(arena)
	var leo: BrickCharScript = cast["leo"]
	var zara: BrickCharScript = cast["zara"]

	leo.position = Vector3(-1.25, 0.25, 0.0)
	zara.position = Vector3(1.25, 0.25, 0.0)
	leo.look_at(Vector3(zara.position.x, leo.position.y, zara.position.z), Vector3.UP)
	zara.look_at(Vector3(leo.position.x, zara.position.y, leo.position.z), Vector3.UP)
	leo.set_action("guard")
	zara.set_action("guard")
	cam.look_at_from_position(Vector3(0.0, 2.05, 4.75), Vector3(0.0, 1.25, 0.0), Vector3.UP)
	await get_tree().process_frame

	var total_frames := CAPTURE_FPS * 3 # 3.0 s
	for f in range(total_frames):
		var t := float(f) * DT
		if f == 10:
			leo.set_action("slash_diag_120", true)
			zara.set_action("block")
		elif f == 22:
			arena.spawn_clash_sparks((leo.get_blade_tip_global_position() + zara.get_blade_tip_global_position()) * 0.5, 24)
		elif f == 36:
			leo.set_action("clash_lock")
			zara.set_action("clash_lock")
		elif f == 44 or f == 52:
			arena.spawn_clash_sparks((leo.get_blade_tip_global_position() + zara.get_blade_tip_global_position()) * 0.5, 14)
		elif f == 60:
			zara.set_action("slash_diag_120", true)
			leo.set_action("dodge_back")
		elif f == 78:
			leo.set_action("guard")
			zara.set_action("guard")

		leo.update_animation(DT)
		zara.update_animation(DT)
		arena.step_fx(DT)
		hud_label.text = "Clip 04 — Transitions Duel Live (120° -> Clash -> Riposte) | t=%.2fs" % t
		await _save_frame(clip_dir, f)

	print("[QA-VID] Clip 04 recorded (90 frames @ 30fps).")


func _record_all_clips() -> void:
	await _record_clip_1_slash_120()
	await _record_clip_2_force_throw()
	await _record_clip_3_jump_to_slash()
	await _record_clip_4_duel_transitions()
	print("[QA-VID] All 4 motion QA clips recorded successfully.")
	get_tree().quit()
