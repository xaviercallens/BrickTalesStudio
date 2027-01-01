extends Node3D

const BrickCharScript := preload("res://scripts/brick_character.gd")
const DuelArenaScript := preload("res://scripts/duel_arena.gd")
const ForceThrowableScript := preload("res://artifacts/props/force_throwable.gd")
const VoiceClientScript := preload("res://scripts/voice_client.gd")

@onready var arena: DuelArenaScript = $Arena
@onready var camera: Camera3D = $MainCamera
@onready var world_env: WorldEnvironment = $WorldEnvironment

var story_data: Dictionary = {}
var default_story_data: Dictionary = {}
var chars: Dictionary = {}
var shots: Array = []
var current_cache_subdir: String = "duel_3min"
var voice_client: VoiceClientScript

var current_shot_idx: int = 0
var shot_elapsed: float = 0.0
var total_elapsed: float = 0.0
var total_duration: float = 180.0
var anim_clock: float = 0.0

var is_playing: bool = true
var playable_mode: bool = false
var controlled_id: String = "leo"
var player_yaw: float = 0.0
var cam_orbit_yaw: float = 0.0
var player_attack_timer: float = 0.0
var player_flip_timer: float = 0.0
var player_force_throw_timer: float = 0.0
var partner_knockback_timer: float = 0.0
var jumps_remaining: int = 2
var jump_was_held: bool = false
var force_btn_was_held: bool = false
var player_held_object: ForceThrowableScript = null
var stud_score: int = 0

# Système de Points de Vie (100 PV chacun, -5 PV par coup d'épée laser !)
const MAX_HP: int = 100
const SABER_HIT_DAMAGE: int = 5
var char_hp: Dictionary = {"leo": MAX_HP, "zara": MAX_HP}
var char_hp_display: Dictionary = {"leo": float(MAX_HP), "zara": float(MAX_HP)}
var partner_ai_attack_cooldown: float = 2.8
var duel_winner_id: String = ""
var hit_banner_timer: float = 0.0

var cam_shake: float = 0.0
var continuous_spark_cooldown: float = 0.0
var shot_fx_fired: bool = false

# UI nodes
var title_label: Label
var act_label: Label
var timer_label: Label
var progress_bar: ProgressBar
var score_label: Label
var leo_hp_bar: ProgressBar
var leo_hp_label: Label
var zara_hp_bar: ProgressBar
var zara_hp_label: Label
var hit_banner_label: Label
var speaker_label: Label
var dialogue_label: Label
var mode_btn: Button
var play_btn: Button
var voice_btn: Button
var story_toggle_btn: Button
var story_row: HBoxContainer
var story_input: LineEdit
var story_send_btn: Button
var controls_hint: Label


func _ready() -> void:
	_setup_environment()
	arena.build_arena()
	arena.stud_collected.connect(_on_stud_collected)
	arena.force_object_impact.connect(_on_force_object_impact)

	voice_client = VoiceClientScript.new()
	voice_client.name = "VoiceClient"
	voice_client.server_status_changed.connect(_on_voice_server_status)
	voice_client.story_generated.connect(_on_ai_story_generated)
	add_child(voice_client)

	default_story_data = _load_duel_story()
	story_data = default_story_data
	shots = story_data.get("shots", [])
	_recompute_total_duration()
	_spawn_cast()
	_build_hud()
	_restart_demo()
	if "--snap-duel" in OS.get_cmdline_user_args():
		call_deferred("_capture_duel_ui_snap")


func _capture_duel_ui_snap() -> void:
	# Simule un échange en direct pour montrer les barres 100 PV -> 95/90 PV & le décor éclairci !
	current_shot_idx = 6
	shot_elapsed = 0.45
	shot_fx_fired = false
	_apply_damage("zara", SABER_HIT_DAMAGE, "Coup de sabre")
	for _i in range(18):
		await get_tree().process_frame
	var out_dir := ProjectSettings.globalize_path("res://").path_join("../renders/qa_catalog")
	DirAccess.make_dir_recursive_absolute(out_dir)
	var img := get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join("ui_duel_100pv.png"))
	print("[UI-QA] Saved Duel 100PV UI snapshot!")
	get_tree().quit(0)
	_maybe_run_qa_snap()


func _maybe_run_qa_snap() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--qa-snap="):
			var out_path := arg.substr(10)
			call_deferred("_do_qa_snap", out_path)
			return


func _do_qa_snap(out_path: String) -> void:
	# Avance directement au Plan 7 (Coup laser diagonal 120° dans le hangar éclairci, avec PV actifs !)
	if shots.size() >= 7:
		current_shot_idx = 6
		shot_elapsed = 0.35
		shot_fx_fired = false
		_apply_shot_ui(shots[6])
		_apply_damage("zara", SABER_HIT_DAMAGE, "Coup de sabre")
	for _i in range(22):
		await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	img.save_png(out_path)
	print("[QA-DUEL-SNAP] Saved: ", out_path)
	get_tree().quit()


func _recompute_total_duration() -> void:
	total_duration = 0.0
	for s in shots:
		total_duration += float(s.get("duration_sec", 5.0))
	if progress_bar:
		progress_bar.max_value = maxf(1.0, total_duration)


func _setup_environment() -> void:
	# Ambiance Hangar Spatial lumineuse et contrastée : fond bleu cosmique clair
	# pour bien voir les personnages, leurs visages et leurs mouvements tout en gardant l'éclat des sabres LED !
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#1E3256")
	sky_mat.sky_horizon_color = Color("#547AB2")
	sky_mat.ground_bottom_color = Color("#243652")
	sky_mat.ground_horizon_color = Color("#3F5A82")
	sky.sky_material = sky_mat

	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color("#A8C2E8")
	env.ambient_light_energy = 0.85
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.08
	env.ssao_enabled = true
	env.ssao_intensity = 1.15
	env.ssr_enabled = true
	env.ssr_max_steps = 40
	env.glow_enabled = true
	env.glow_hdr_threshold = 1.65
	env.glow_intensity = 0.62
	env.glow_bloom = 0.16
	world_env.environment = env


func _load_duel_story() -> Dictionary:
	var project_dir := ProjectSettings.globalize_path("res://")
	var candidate := project_dir.path_join("../story_engine/examples/duel_3min.json")
	if FileAccess.file_exists(candidate):
		var raw := FileAccess.get_file_as_string(candidate)
		var parsed: Variant = JSON.parse_string(raw)
		if typeof(parsed) == TYPE_DICTIONARY:
			return parsed
	return {
		"title": "Duel sur le Pont de Sable-Étoile (Secours)",
		"characters": [
			{"id": "leo", "name": "Léo le Chevalier", "archetype": "knight", "primary_color": "#1252C4", "accent_color": "#F5C724", "saber_color": "#1498FF"},
			{"id": "zara", "name": "Capitaine Zara", "archetype": "captain", "primary_color": "#D61E2A", "accent_color": "#171B24", "saber_color": "#FF1828"},
			{"id": "brik2", "name": "BRIK-2 le Droïde", "archetype": "droid", "primary_color": "#F4F6FA", "accent_color": "#1E56C5", "saber_color": "#000000"}
		],
		"shots": [
			{"id": 1, "act": 1, "act_title": "Acte I", "speaker": "leo", "dialogue": "En garde !", "duration_sec": 6.0, "camera": "wide_arena", "leo_pos": [-2.0, 0.25, 0.0], "leo_action": "guard", "leo_saber": true, "zara_pos": [2.0, 0.25, 0.0], "zara_action": "guard", "zara_saber": true, "brik2_action": "droid_spin", "fx": "saber_ignite"}
		]
	}


func _spawn_cast() -> void:
	for cdata in story_data.get("characters", []):
		var c: BrickCharScript = BrickCharScript.new()
		add_child(c)
		c.setup(cdata)
		var cid: String = str(cdata.get("id", "hero"))
		chars[cid] = c

	if chars.has("brik2"):
		chars["brik2"].look_at_from_position(Vector3(0.0, 0.70, -4.5), Vector3(0.0, 0.70, 2.0), Vector3.UP)


func _build_hud() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)

	var top_left := PanelContainer.new()
	top_left.position = Vector2(18, 14)
	canvas.add_child(top_left)

	var tl_margin := MarginContainer.new()
	tl_margin.add_theme_constant_override("margin_left", 14)
	tl_margin.add_theme_constant_override("margin_right", 14)
	tl_margin.add_theme_constant_override("margin_top", 8)
	tl_margin.add_theme_constant_override("margin_bottom", 8)
	top_left.add_child(tl_margin)

	var tl_box := VBoxContainer.new()
	tl_box.add_theme_constant_override("separation", 4)
	tl_margin.add_child(tl_box)

	title_label = Label.new()
	title_label.text = str(story_data.get("title", "BrickTales Studio"))
	title_label.add_theme_font_size_override("font_size", 20)
	tl_box.add_child(title_label)

	act_label = Label.new()
	act_label.modulate = Color("#4CC9FF")
	act_label.add_theme_font_size_override("font_size", 15)
	tl_box.add_child(act_label)

	var time_row := HBoxContainer.new()
	time_row.add_theme_constant_override("separation", 10)
	tl_box.add_child(time_row)

	timer_label = Label.new()
	timer_label.text = "00:00 / 03:00"
	timer_label.add_theme_font_size_override("font_size", 15)
	time_row.add_child(timer_label)

	progress_bar = ProgressBar.new()
	progress_bar.custom_minimum_size = Vector2(210, 16)
	progress_bar.max_value = maxf(1.0, total_duration)
	progress_bar.show_percentage = false
	time_row.add_child(progress_bar)

	score_label = Label.new()
	score_label.text = "Tenons : 0"
	score_label.modulate = Color("#FFD43B")
	score_label.add_theme_font_size_override("font_size", 15)
	time_row.add_child(score_label)

	# Bandeau Points de Vie (100 PV chacun, -5 PV par coup de sabre laser !)
	var hp_panel := PanelContainer.new()
	hp_panel.anchor_left = 0.22
	hp_panel.anchor_right = 0.78
	hp_panel.offset_top = 108
	hp_panel.offset_bottom = 168
	canvas.add_child(hp_panel)

	var hp_margin := MarginContainer.new()
	hp_margin.add_theme_constant_override("margin_left", 16)
	hp_margin.add_theme_constant_override("margin_right", 16)
	hp_margin.add_theme_constant_override("margin_top", 6)
	hp_margin.add_theme_constant_override("margin_bottom", 6)
	hp_panel.add_child(hp_margin)

	var hp_row := HBoxContainer.new()
	hp_row.add_theme_constant_override("separation", 16)
	hp_row.alignment = BoxContainer.ALIGNMENT_CENTER
	hp_margin.add_child(hp_row)

	var leo_box := VBoxContainer.new()
	leo_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	leo_box.add_theme_constant_override("separation", 3)
	hp_row.add_child(leo_box)

	leo_hp_label = Label.new()
	leo_hp_label.text = "Léo : 100 / 100 PV"
	leo_hp_label.modulate = Color("#4CC9FF")
	leo_hp_label.add_theme_font_size_override("font_size", 15)
	leo_box.add_child(leo_hp_label)

	leo_hp_bar = _make_hp_bar(Color("#1898FF"))
	leo_box.add_child(leo_hp_bar)

	var vs_box := VBoxContainer.new()
	vs_box.alignment = BoxContainer.ALIGNMENT_CENTER
	vs_box.custom_minimum_size = Vector2(128, 0)
	hp_row.add_child(vs_box)

	var vs_lbl := Label.new()
	vs_lbl.text = "DUEL (-5 PV/coup)"
	vs_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	vs_lbl.modulate = Color("#FFD43B")
	vs_lbl.add_theme_font_size_override("font_size", 12)
	vs_box.add_child(vs_lbl)

	hit_banner_label = Label.new()
	hit_banner_label.text = ""
	hit_banner_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hit_banner_label.modulate = Color("#FFDE59")
	hit_banner_label.add_theme_font_size_override("font_size", 15)
	vs_box.add_child(hit_banner_label)

	var zara_box := VBoxContainer.new()
	zara_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	zara_box.add_theme_constant_override("separation", 3)
	hp_row.add_child(zara_box)

	zara_hp_label = Label.new()
	zara_hp_label.text = "Capitaine Zara : 100 / 100 PV"
	zara_hp_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	zara_hp_label.modulate = Color("#FF6B7A")
	zara_hp_label.add_theme_font_size_override("font_size", 15)
	zara_box.add_child(zara_hp_label)

	zara_hp_bar = _make_hp_bar(Color("#E6283C"))
	zara_box.add_child(zara_hp_bar)

	var top_right := HBoxContainer.new()
	top_right.anchor_left = 1.0
	top_right.anchor_right = 1.0
	top_right.offset_left = -820
	top_right.offset_right = -14
	top_right.offset_top = 14
	top_right.offset_bottom = 52
	top_right.alignment = BoxContainer.ALIGNMENT_END
	top_right.add_theme_constant_override("separation", 6)
	canvas.add_child(top_right)

	var gallery_btn := Button.new()
	gallery_btn.text = "Galerie 100 (C)"
	gallery_btn.pressed.connect(_open_gallery_scene)
	top_right.add_child(gallery_btn)

	voice_btn = Button.new()
	voice_btn.text = "Voix ON (M)"
	voice_btn.pressed.connect(_toggle_voice_mute)
	top_right.add_child(voice_btn)

	story_toggle_btn = Button.new()
	story_toggle_btn.text = "Histoire IA (H)"
	story_toggle_btn.pressed.connect(_toggle_story_prompt_bar)
	top_right.add_child(story_toggle_btn)

	play_btn = Button.new()
	play_btn.text = "Pause"
	play_btn.pressed.connect(_toggle_pause)
	top_right.add_child(play_btn)

	var next_btn := Button.new()
	next_btn.text = "Acte+ (N)"
	next_btn.pressed.connect(_jump_next_act)
	top_right.add_child(next_btn)

	var replay_btn := Button.new()
	replay_btn.text = "Rejouer (R)"
	replay_btn.pressed.connect(_restart_default_duel)
	top_right.add_child(replay_btn)

	mode_btn = Button.new()
	mode_btn.text = "Jouer (G)"
	mode_btn.pressed.connect(_toggle_playable_mode)
	top_right.add_child(mode_btn)

	var bottom_panel := PanelContainer.new()
	bottom_panel.anchor_left = 0.05
	bottom_panel.anchor_right = 0.95
	bottom_panel.anchor_top = 0.74
	bottom_panel.anchor_bottom = 0.97
	canvas.add_child(bottom_panel)

	var bm := MarginContainer.new()
	bm.add_theme_constant_override("margin_left", 20)
	bm.add_theme_constant_override("margin_right", 20)
	bm.add_theme_constant_override("margin_top", 10)
	bm.add_theme_constant_override("margin_bottom", 10)
	bottom_panel.add_child(bm)

	var b_box := VBoxContainer.new()
	b_box.add_theme_constant_override("separation", 6)
	bm.add_child(b_box)

	speaker_label = Label.new()
	speaker_label.add_theme_font_size_override("font_size", 18)
	speaker_label.modulate = Color("#FFD166")
	b_box.add_child(speaker_label)

	dialogue_label = Label.new()
	dialogue_label.add_theme_font_size_override("font_size", 20)
	dialogue_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	b_box.add_child(dialogue_label)

	story_row = HBoxContainer.new()
	story_row.add_theme_constant_override("separation", 8)
	story_row.visible = false
	b_box.add_child(story_row)

	story_input = LineEdit.new()
	story_input.placeholder_text = "Demande une histoire aux héros (ex: Léo et BRIK-2 utilisent la Force pour construire un pont spatial !)"
	story_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	story_input.text_submitted.connect(_on_story_prompt_submitted)
	story_row.add_child(story_input)

	story_send_btn = Button.new()
	story_send_btn.text = "Créer l'histoire !"
	story_send_btn.pressed.connect(func() -> void: _on_story_prompt_submitted(story_input.text))
	story_row.add_child(story_send_btn)

	controls_hint = Label.new()
	controls_hint.add_theme_font_size_override("font_size", 13)
	controls_hint.modulate = Color("#B8C5D6")
	controls_hint.text = "Voix FR actives (M) | Appuie sur H pour inventer une histoire IA | Appuie sur G pour jouer (Sabre, Double-Saut & Force) !"
	b_box.add_child(controls_hint)


func _make_hp_bar(fill_color: Color) -> ProgressBar:
	var bar := ProgressBar.new()
	bar.min_value = 0.0
	bar.max_value = float(MAX_HP)
	bar.value = float(MAX_HP)
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(180, 18)

	var bg := StyleBoxFlat.new()
	bg.bg_color = Color("#161E2E")
	bg.corner_radius_top_left = 5
	bg.corner_radius_top_right = 5
	bg.corner_radius_bottom_left = 5
	bg.corner_radius_bottom_right = 5
	bar.add_theme_stylebox_override("background", bg)

	var fill := StyleBoxFlat.new()
	fill.bg_color = fill_color
	fill.corner_radius_top_left = 5
	fill.corner_radius_top_right = 5
	fill.corner_radius_bottom_left = 5
	fill.corner_radius_bottom_right = 5
	bar.add_theme_stylebox_override("fill", fill)
	return bar


func _reset_health() -> void:
	char_hp["leo"] = MAX_HP
	char_hp["zara"] = MAX_HP
	char_hp_display["leo"] = float(MAX_HP)
	char_hp_display["zara"] = float(MAX_HP)
	duel_winner_id = ""
	hit_banner_timer = 0.0
	if hit_banner_label:
		hit_banner_label.text = ""
	_refresh_hp_ui(1.0)


func _apply_damage(target_id: String, amount: int, reason: String = "Sabre") -> void:
	if not char_hp.has(target_id) or not duel_winner_id.is_empty():
		return
	var cur: int = int(char_hp[target_id])
	var next_hp: int = maxi(0, cur - amount)
	char_hp[target_id] = next_hp
	hit_banner_timer = 1.6
	if hit_banner_label:
		var short_name := "Léo" if target_id == "leo" else "Zara"
		hit_banner_label.text = "%s -%d PV !" % [short_name, amount]
		hit_banner_label.modulate = Color("#4CC9FF") if target_id == "zara" else Color("#FF6B7A")

	if next_hp <= 0 and playable_mode:
		duel_winner_id = "zara" if target_id == "leo" else "leo"
		speaker_label.text = "VICTOIRE DE %s !" % _char_display_name(duel_winner_id).to_upper()
		dialogue_label.text = "Bravo ! %s remporte le duel amical (%s) ! Appuie sur R pour une nouvelle manche à 100 PV !" % [_char_display_name(duel_winner_id), reason]
		if chars.has(duel_winner_id):
			chars[duel_winner_id].set_action("cheer", true)


func _refresh_hp_ui(delta: float) -> void:
	for cid in ["leo", "zara"]:
		var tgt: float = float(char_hp.get(cid, MAX_HP))
		char_hp_display[cid] = lerpf(float(char_hp_display.get(cid, tgt)), tgt, clampf(delta * 10.0, 0.0, 1.0))
	if leo_hp_bar:
		leo_hp_bar.value = float(char_hp_display["leo"])
	if leo_hp_label:
		leo_hp_label.text = "Léo : %d / %d PV" % [int(char_hp["leo"]), MAX_HP]
	if zara_hp_bar:
		zara_hp_bar.value = float(char_hp_display["zara"])
	if zara_hp_label:
		zara_hp_label.text = "Capitaine Zara : %d / %d PV" % [int(char_hp["zara"]), MAX_HP]
	if hit_banner_timer > 0.0:
		hit_banner_timer = maxf(0.0, hit_banner_timer - delta)
		if hit_banner_timer <= 0.0 and hit_banner_label:
			hit_banner_label.text = ""


func _restart_default_duel() -> void:
	story_data = default_story_data
	shots = story_data.get("shots", [])
	current_cache_subdir = "duel_3min"
	if title_label:
		title_label.text = str(story_data.get("title", "BrickTales Studio"))
	_recompute_total_duration()
	_restart_demo()


func _restart_demo() -> void:
	playable_mode = false
	is_playing = true
	current_shot_idx = 0
	shot_elapsed = 0.0
	total_elapsed = 0.0
	shot_fx_fired = false
	player_held_object = null
	if voice_client:
		voice_client.stop_voice()
	for cid in chars.keys():
		chars[cid].set_force_target(null)
	arena.reset_crates()
	_reset_health()
	play_btn.text = "Pause (Espace)"
	mode_btn.text = "Jouer (G)"
	controls_hint.text = "Voix FR actives (M) | Appuie sur H pour inventer une histoire IA | Appuie sur G pour jouer (Sabre, Double-Saut & Force) !"

	if not shots.is_empty():
		var s0: Dictionary = shots[0]
		if chars.has("leo"):
			chars["leo"].position = _vec3_from_arr(s0.get("leo_pos", [-4.2, 0.25, 0.0]))
		if chars.has("zara"):
			chars["zara"].position = _vec3_from_arr(s0.get("zara_pos", [4.2, 0.25, 0.0]))
		_apply_shot_ui(s0)


func _open_gallery_scene() -> void:
	if voice_client:
		voice_client.stop_voice()
	get_tree().change_scene_to_file("res://scenes/StudioGallery.tscn")


func _toggle_voice_mute() -> void:
	if not voice_client:
		return
	voice_client.set_enabled(not voice_client.enabled)
	voice_btn.text = "Voix FR : ON (M)" if voice_client.enabled else "Voix FR : OFF (M)"


func _toggle_story_prompt_bar() -> void:
	if not story_row:
		return
	story_row.visible = not story_row.visible
	if story_row.visible:
		is_playing = false
		play_btn.text = "Lecture (Espace)"
		if voice_client:
			voice_client.check_server_health()
		story_input.grab_focus()
		controls_hint.text = "Écris ton idée (ou Win+H pour dicter à la voix !) puis appuie sur Entrée — Échap pour fermer."
	else:
		story_input.release_focus()
		is_playing = true
		play_btn.text = "Pause (Espace)"


func _on_voice_server_status(online: bool, info: Dictionary) -> void:
	if not controls_hint or playable_mode:
		return
	if online:
		var engines: Dictionary = info.get("engines", {})
		var llm_name: String = str(engines.get("ollama_model", "IA"))
		controls_hint.text = "Serveur Vocal & Conteur IA connecté (%s) | H : Inventer une histoire | M : Voix | G : Jouer" % llm_name


func _on_story_prompt_submitted(prompt_text: String) -> void:
	var cleaned: String = prompt_text.strip_edges()
	if cleaned.is_empty():
		return
	story_input.release_focus()
	story_send_btn.disabled = true
	story_send_btn.text = "Création..."
	speaker_label.text = "Conteur IA BrickTales"
	dialogue_label.text = "Léo, Capitaine Zara et BRIK-2 préparent ton histoire : « %s »..." % cleaned
	if voice_client:
		voice_client.request_ai_story(cleaned)


func _on_ai_story_generated(ok: bool, payload: Dictionary) -> void:
	story_send_btn.disabled = false
	story_send_btn.text = "Créer l'histoire !"
	if not ok:
		var msg: String = str(payload.get("reply", payload.get("error", "Le serveur vocal local ne répond pas.")))
		speaker_label.text = "Conteur IA — Info"
		dialogue_label.text = msg
		return

	var generated: Dictionary = payload.get("story", {})
	var new_shots: Array = generated.get("shots", [])
	if new_shots.is_empty():
		return

	story_data = generated
	shots = new_shots
	current_cache_subdir = ""
	if title_label:
		title_label.text = str(story_data.get("title", "Histoire Inventée"))
	_recompute_total_duration()
	story_input.text = ""
	story_row.visible = false
	_restart_demo()
	var llm_used: String = str(payload.get("llm_engine", "IA"))
	controls_hint.text = "Histoire IA créée (%s) ! Appuie sur R pour revenir au Duel 3 min, ou H pour une autre histoire !" % llm_used


func _toggle_pause() -> void:
	if playable_mode:
		return
	is_playing = not is_playing
	if not is_playing and voice_client:
		voice_client.stop_voice()
	play_btn.text = "Pause (Espace)" if is_playing else "Lecture (Espace)"


func _jump_next_act() -> void:
	if shots.is_empty():
		return
	playable_mode = false
	mode_btn.text = "Prendre le contrôle (G)"
	for cid in chars.keys():
		chars[cid].set_force_target(null)
	var cur_act: int = int(shots[current_shot_idx].get("act", 1))
	var next_idx: int = 0
	var acc_time: float = 0.0
	for i in range(shots.size()):
		if int(shots[i].get("act", 1)) > cur_act:
			next_idx = i
			break
		acc_time += float(shots[i].get("duration_sec", 5.0))
	if next_idx == 0:
		_restart_demo()
		return
	current_shot_idx = next_idx
	shot_elapsed = 0.0
	total_elapsed = acc_time
	shot_fx_fired = false
	_apply_shot_ui(shots[current_shot_idx])


func _toggle_playable_mode() -> void:
	playable_mode = not playable_mode
	player_held_object = null
	partner_ai_attack_cooldown = 2.6
	_reset_health()
	for cid in chars.keys():
		chars[cid].set_force_target(null)
	if playable_mode:
		if voice_client:
			voice_client.stop_voice()
		if story_row:
			story_row.visible = false
		mode_btn.text = "Retour Film (G)"
		speaker_label.text = "MODE JEU — Contrôle de %s" % _char_display_name(controlled_id)
		dialogue_label.text = "ZQSD/Stick : Bouger | Espace/A (x2) : Grand Double-Saut | F/X : Coup Laser | E/LB/Clic Droit : FORCE (Saisir & Jeter!) | Tab/Y : Héros"
		controls_hint.text = "Pouvoir de la Force actif : appuie une 1ère fois sur E (ou LB manette) pour soulever une caisse, puis une 2e fois pour la jeter sur l'adversaire !"
		if chars.has("leo"):
			chars["leo"].set_saber_ignited(true)
		if chars.has("zara"):
			chars["zara"].set_saber_ignited(true)
	else:
		mode_btn.text = "Jouer (G)"
		controls_hint.text = "Retour à la démo chorégraphiée avec voix françaises."
		if not shots.is_empty():
			_apply_shot_ui(shots[current_shot_idx])


func _unhandled_input(event: InputEvent) -> void:
	if story_input and story_input.has_focus():
		if event is InputEventKey and event.pressed and event.keycode == KEY_ESCAPE:
			_toggle_story_prompt_bar()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_SPACE:
				if not playable_mode:
					_toggle_pause()
			KEY_C:
				_open_gallery_scene()
			KEY_M:
				_toggle_voice_mute()
			KEY_H:
				if not playable_mode:
					_toggle_story_prompt_bar()
			KEY_N:
				_jump_next_act()
			KEY_R:
				_restart_default_duel()
			KEY_G:
				_toggle_playable_mode()
			KEY_TAB:
				if playable_mode:
					_switch_controlled_hero()
	elif event is InputEventJoypadButton and event.pressed:
		if playable_mode and event.button_index == JOY_BUTTON_Y:
			_switch_controlled_hero()
		elif event.button_index == JOY_BUTTON_START:
			_toggle_playable_mode()
	elif event is InputEventMouseButton and event.pressed and playable_mode:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			_trigger_player_force_power()
		elif event.button_index == MOUSE_BUTTON_LEFT:
			_trigger_player_saber_attack()


func _switch_controlled_hero() -> void:
	if is_instance_valid(player_held_object):
		player_held_object.reset_now()
		player_held_object = null
	for cid in chars.keys():
		chars[cid].set_force_target(null)
	controlled_id = "zara" if controlled_id == "leo" else "leo"
	speaker_label.text = "MODE JEU — Contrôle de %s" % _char_display_name(controlled_id)


func _char_display_name(cid: String) -> String:
	for c in story_data.get("characters", []):
		if str(c.get("id", "")) == cid:
			return str(c.get("name", cid))
	return cid


func _vec3_from_arr(arr: Variant) -> Vector3:
	if typeof(arr) == TYPE_ARRAY and arr.size() >= 3:
		return Vector3(float(arr[0]), float(arr[1]), float(arr[2]))
	return Vector3(0.0, 0.25, 0.0)


func _format_mmss(sec: float) -> String:
	var s := maxi(0, int(sec))
	return "%02d:%02d" % [s / 60, s % 60]


func _apply_shot_ui(shot: Dictionary) -> void:
	act_label.text = str(shot.get("act_title", "Acte"))
	var spk := str(shot.get("speaker", "leo"))
	speaker_label.text = "%s  (Plan %d/%d)" % [_char_display_name(spk), current_shot_idx + 1, shots.size()]
	dialogue_label.text = "« %s »" % str(shot.get("dialogue", ""))
	if voice_client and not playable_mode:
		voice_client.play_shot_voice(shot, current_cache_subdir)


func _on_stud_collected(value: int) -> void:
	stud_score += value
	if score_label:
		score_label.text = "Tenons : %d" % stud_score


func _on_force_object_impact(_impact_pos: Vector3, hit_target: Node3D) -> void:
	cam_shake = 0.34
	if is_instance_valid(hit_target):
		if hit_target == chars.get("leo"):
			_apply_damage("leo", SABER_HIT_DAMAGE, "Pouvoir de la Force")
		elif hit_target == chars.get("zara"):
			_apply_damage("zara", SABER_HIT_DAMAGE, "Pouvoir de la Force")
	if is_instance_valid(hit_target) and playable_mode:
		partner_knockback_timer = 0.75
		stud_score += 250
		if score_label:
			score_label.text = "Tenons : %d" % stud_score


func _process(delta: float) -> void:
	anim_clock += delta
	arena.step_fx(delta)
	_refresh_hp_ui(delta)

	if cam_shake > 0.001:
		cam_shake = lerpf(cam_shake, 0.0, clampf(delta * 8.0, 0.0, 1.0))

	if not playable_mode:
		_process_cinematic_duel(delta)

	for cid in chars.keys():
		chars[cid].update_animation(delta)


func _physics_process(delta: float) -> void:
	if playable_mode:
		_process_playable_mode(delta)


func _process_cinematic_duel(delta: float) -> void:
	if shots.is_empty():
		return
	var shot: Dictionary = shots[current_shot_idx]

	if is_playing:
		shot_elapsed += delta
		total_elapsed = minf(total_duration, total_elapsed + delta)
		var dur := maxf(1.0, float(shot.get("duration_sec", 5.0)))
		if shot_elapsed >= dur:
			shot_elapsed = 0.0
			shot_fx_fired = false
			current_shot_idx += 1
			if current_shot_idx >= shots.size():
				_restart_demo()
				return
			shot = shots[current_shot_idx]
			_apply_shot_ui(shot)

	timer_label.text = "%s / %s" % [_format_mmss(total_elapsed), _format_mmss(total_duration)]
	progress_bar.value = total_elapsed

	var leo: BrickCharScript = chars.get("leo")
	var zara: BrickCharScript = chars.get("zara")
	var brik2: BrickCharScript = chars.get("brik2")

	if leo:
		var target_leo := _vec3_from_arr(shot.get("leo_pos", [-2.0, 0.25, 0.0]))
		leo.position = leo.position.lerp(target_leo, clampf(delta * 2.8, 0.0, 1.0))
		leo.set_saber_ignited(bool(shot.get("leo_saber", true)))
		leo.set_action(str(shot.get("leo_action", "guard")))
	if zara:
		var target_zara := _vec3_from_arr(shot.get("zara_pos", [2.0, 0.25, 0.0]))
		zara.position = zara.position.lerp(target_zara, clampf(delta * 2.8, 0.0, 1.0))
		zara.set_saber_ignited(bool(shot.get("zara_saber", true)))
		zara.set_action(str(shot.get("zara_action", "guard")))
	if leo and zara:
		var leo_look := Vector3(zara.position.x, leo.position.y, zara.position.z)
		var zara_look := Vector3(leo.position.x, zara.position.y, leo.position.z)
		if leo.position.distance_to(leo_look) > 0.15:
			leo.look_at(leo_look, Vector3.UP)
		if zara.position.distance_to(zara_look) > 0.15:
			zara.look_at(zara_look, Vector3.UP)
	if brik2:
		brik2.set_action(str(shot.get("brik2_action", "idle")))

	var fx := str(shot.get("fx", "none"))
	var clash_mid := Vector3(0.0, 1.35, 0.0)
	if leo and zara:
		clash_mid = (leo.get_blade_tip_global_position() + zara.get_blade_tip_global_position()) * 0.5

	if not shot_fx_fired and shot_elapsed > 0.40:
		shot_fx_fired = true
		var la_now := str(shot.get("leo_action", ""))
		var za_now := str(shot.get("zara_action", ""))
		var offensive := ["slash_diag_120", "slash_right", "slash_left", "overhead_strike", "spin_attack"]
		if la_now in offensive:
			_apply_damage("zara", SABER_HIT_DAMAGE, "Coup de sabre")
		if za_now in offensive:
			_apply_damage("leo", SABER_HIT_DAMAGE, "Coup de sabre")
		match fx:
			"clash_sparks", "saber_ignite", "hyper_flash":
				arena.spawn_clash_sparks(clash_mid, 20)
				arena.spawn_force_shockwave(clash_mid, Color("#28C8FF"))
				cam_shake = 0.22
			"crate_smash_0":
				arena.smash_crate(0); cam_shake = 0.28
			"crate_smash_1":
				arena.smash_crate(1); cam_shake = 0.28
			"crate_smash_2":
				arena.smash_crate(2); cam_shake = 0.30
			"force_grab_0_leo":
				var obj0 := arena.get_throwable(0)
				if obj0 and leo:
					obj0.reset_now()
					obj0.force_grab(leo, Color("#1498FF"))
					leo.set_force_target(obj0)
					arena.spawn_force_shockwave(obj0.global_position, Color("#1498FF"))
			"force_throw_0_at_zara":
				var obj0 := arena.get_throwable(0)
				if obj0 and leo and zara:
					leo.set_force_target(null)
					obj0.force_throw_at(zara.global_position + Vector3(0.0, 1.2, 0.0), zara, 16.0)
					arena.spawn_force_shockwave(leo.global_position + Vector3(0.8, 1.2, 0.0), Color("#1498FF"))
			"force_grab_1_zara":
				var obj1 := arena.get_throwable(1)
				if obj1 and zara:
					obj1.reset_now()
					obj1.force_grab(zara, Color("#FF2238"))
					zara.set_force_target(obj1)
					arena.spawn_force_shockwave(obj1.global_position, Color("#FF2238"))
			"force_throw_1_at_leo":
				var obj1 := arena.get_throwable(1)
				if obj1 and zara and leo:
					zara.set_force_target(null)
					obj1.force_throw_at(leo.global_position + Vector3(0.0, 1.2, 0.0), leo, 16.0)
					arena.spawn_force_shockwave(zara.global_position + Vector3(-0.8, 1.2, 0.0), Color("#FF2238"))

	if fx == "clash_continuous":
		continuous_spark_cooldown -= delta
		if continuous_spark_cooldown <= 0.0:
			continuous_spark_cooldown = 0.14
			arena.spawn_clash_sparks(clash_mid, 10)
			cam_shake = 0.15

	_update_cinematic_camera(shot, leo, zara, delta)


func _update_cinematic_camera(shot: Dictionary, leo: BrickCharScript, zara: BrickCharScript, delta: float) -> void:
	var cam_mode := str(shot.get("camera", "wide_arena"))
	var mid := Vector3(0.0, 1.2, 0.0)
	if leo and zara:
		mid = (leo.position + zara.position) * 0.5 + Vector3(0.0, 1.25, 0.0)

	var desired_pos := Vector3(0.0, 4.4, 9.6)
	var look_target := mid

	match cam_mode:
		"over_shoulder_leo":
			if leo and zara:
				desired_pos = leo.position + Vector3(-2.8, 2.2, 3.6)
				look_target = zara.position + Vector3(0.0, 1.2, 0.0)
		"over_shoulder_zara":
			if leo and zara:
				desired_pos = zara.position + Vector3(2.8, 2.2, 3.6)
				look_target = leo.position + Vector3(0.0, 1.2, 0.0)
		"clash_closeup":
			desired_pos = mid + Vector3(sin(anim_clock * 0.9) * 1.4, 0.85, 3.65)
			look_target = mid
		"hero_low_angle":
			desired_pos = mid + Vector3(-2.4, 0.95, 4.7)
			look_target = mid + Vector3(0.0, 0.35, 0.0)
		"bridge_tracking":
			desired_pos = mid + Vector3(0.0, 2.9, 6.6)
			look_target = mid
		"dramatic_orbit":
			var ang := anim_clock * 0.65
			desired_pos = mid + Vector3(sin(ang) * 7.0, 2.7, cos(ang) * 7.0)
			look_target = mid
		_:
			desired_pos = Vector3(sin(anim_clock * 0.25) * 1.2, 4.5, 9.8)
			look_target = Vector3(0.0, 1.3, -0.4)

	var shake_off := Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 0.0) * cam_shake
	camera.position = camera.position.lerp(desired_pos, clampf(delta * 3.4, 0.0, 1.0)) + shake_off
	camera.look_at(look_target, Vector3.UP)


func _trigger_player_saber_attack() -> void:
	if not duel_winner_id.is_empty():
		return
	var hero: BrickCharScript = chars.get(controlled_id)
	var partner_id: String = "zara" if controlled_id == "leo" else "leo"
	var partner: BrickCharScript = chars.get(partner_id)
	if not hero or player_attack_timer > 0.0:
		return
	player_attack_timer = 0.88
	hero.set_action("slash_diag_120", true)
	if arena.smash_nearest_crate(hero.global_position, 2.8):
		cam_shake = 0.25
	if partner and hero.position.distance_to(partner.position) < 2.9:
		var mid := (hero.get_blade_tip_global_position() + partner.get_blade_tip_global_position()) * 0.5
		arena.spawn_clash_sparks(mid, 22)
		arena.spawn_force_shockwave(mid, hero.saber_color)
		cam_shake = 0.26
		partner.set_action("knockback", true)
		partner_knockback_timer = 0.42
		_apply_damage(partner_id, SABER_HIT_DAMAGE, "Coup de sabre")


func _trigger_player_force_power() -> void:
	var hero: BrickCharScript = chars.get(controlled_id)
	var partner: BrickCharScript = chars.get("zara" if controlled_id == "leo" else "leo")
	if not hero:
		return

	# Si un objet est déjà en lévitation -> LANCER AVEC LA FORCE sur l'adversaire !
	if is_instance_valid(player_held_object) and player_held_object.state == ForceThrowableScript.State.HELD:
		var target_pos := hero.global_position + (-hero.global_transform.basis.z) * 10.0 + Vector3(0.0, 1.1, 0.0)
		var target_node: Node3D = null
		if partner and hero.global_position.distance_to(partner.global_position) < 14.0:
			target_pos = partner.global_position + Vector3(0.0, 1.1, 0.0)
			target_node = partner
		player_held_object.force_throw_at(target_pos, target_node, 18.0)
		arena.spawn_force_shockwave(hero.global_position + (-hero.global_transform.basis.z) * 1.1 + Vector3(0.0, 1.1, 0.0), hero.saber_color)
		hero.set_force_target(null)
		player_held_object = null
		player_force_throw_timer = 0.45
		cam_shake = 0.20
		return

	# Sinon -> SAISIR l'objet LEGO le plus proche avec la Force !
	var candidate := arena.find_nearest_grabbable(hero.global_position, 8.5)
	if candidate:
		candidate.force_grab(hero, hero.saber_color)
		player_held_object = candidate
		hero.set_force_target(candidate)
		arena.spawn_force_shockwave(candidate.global_position, hero.saber_color)


func _process_playable_mode(delta: float) -> void:
	var hero: BrickCharScript = chars.get(controlled_id)
	var partner: BrickCharScript = chars.get("zara" if controlled_id == "leo" else "leo")
	if not hero:
		return

	var move_x := Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
	var move_z := Input.get_joy_axis(0, JOY_AXIS_LEFT_Y)
	if absf(move_x) < 0.18:
		move_x = 0.0
	if absf(move_z) < 0.18:
		move_z = 0.0

	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_Q) or Input.is_key_pressed(KEY_LEFT):
		move_x -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT):
		move_x += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_Z) or Input.is_key_pressed(KEY_UP):
		move_z -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN):
		move_z += 1.0

	var look_x := Input.get_joy_axis(0, JOY_AXIS_RIGHT_X)
	if absf(look_x) > 0.2:
		cam_orbit_yaw -= look_x * delta * 2.2

	var move_dir := Vector3(move_x, 0.0, move_z).rotated(Vector3.UP, cam_orbit_yaw)
	if move_dir.length() > 1.0:
		move_dir = move_dir.normalized()

	# Déplacement physique CharacterBody3D + Grand Double-Saut Jedi !
	var speed := 6.6
	hero.floor_max_angle = deg_to_rad(52.0)
	hero.floor_snap_length = 0.25
	hero.velocity.x = lerpf(hero.velocity.x, move_dir.x * speed, clampf(delta * 14.0, 0.0, 1.0))
	hero.velocity.z = lerpf(hero.velocity.z, move_dir.z * speed, clampf(delta * 14.0, 0.0, 1.0))

	if hero.is_on_floor():
		jumps_remaining = 2

	var jump_now := Input.is_key_pressed(KEY_SPACE) or Input.is_joy_button_pressed(0, JOY_BUTTON_A)
	if jump_now and not jump_was_held and jumps_remaining > 0:
		if jumps_remaining == 2:
			hero.velocity.y = 10.6 # Premier grand saut Jedi !
		else:
			hero.velocity.y = 10.0 # Double-saut salto dans les airs !
			player_flip_timer = 0.55
		arena.spawn_force_shockwave(hero.global_position + Vector3(0.0, 0.15, 0.0), hero.saber_color)
		jumps_remaining -= 1
	jump_was_held = jump_now

	if not hero.is_on_floor():
		hero.velocity.y -= 21.0 * delta

	hero.move_and_slide()
	hero.position.x = clampf(hero.position.x, -10.5, 10.5)
	hero.position.z = clampf(hero.position.z, -6.2, 6.2)
	if hero.position.y < -1.0:
		hero.position = Vector3(0.0, 1.2, 0.0)
		hero.velocity = Vector3.ZERO

	if move_dir.length() > 0.12:
		player_yaw = atan2(-move_dir.x, -move_dir.z)
		hero.rotation.y = lerp_angle(hero.rotation.y, player_yaw, clampf(delta * 10.0, 0.0, 1.0))

	# Coup de sabre laser (F / Manette X ou RB)
	var attack_pressed := Input.is_key_pressed(KEY_F) or Input.is_joy_button_pressed(0, JOY_BUTTON_X) or Input.is_joy_button_pressed(0, JOY_BUTTON_RIGHT_SHOULDER)
	if attack_pressed:
		_trigger_player_saber_attack()

	# Pouvoir de la Force : saisir & jeter des objets (E / Manette LB)
	var force_now := Input.is_key_pressed(KEY_E) or Input.is_joy_button_pressed(0, JOY_BUTTON_LEFT_SHOULDER)
	if force_now and not force_btn_was_held:
		_trigger_player_force_power()
	force_btn_was_held = force_now

	var flip_pressed := Input.is_key_pressed(KEY_SHIFT) or Input.is_joy_button_pressed(0, JOY_BUTTON_B)
	if flip_pressed and player_flip_timer <= 0.0:
		player_flip_timer = 0.55

	player_attack_timer = maxf(0.0, player_attack_timer - delta)
	player_flip_timer = maxf(0.0, player_flip_timer - delta)
	player_force_throw_timer = maxf(0.0, player_force_throw_timer - delta)
	partner_knockback_timer = maxf(0.0, partner_knockback_timer - delta)

	if player_force_throw_timer > 0.0:
		hero.set_action("force_throw")
	elif is_instance_valid(player_held_object) and player_held_object.state == ForceThrowableScript.State.HELD:
		hero.set_action("force_lift")
	elif player_attack_timer > 0.0:
		hero.set_action("slash_diag_120")
	elif player_flip_timer > 0.0:
		hero.set_action("jump_flip")
	elif move_dir.length() > 0.15:
		hero.set_action("run")
	else:
		hero.set_action("guard")

	if partner:
		partner.look_at(Vector3(hero.position.x, partner.position.y, hero.position.z), Vector3.UP)
		if not duel_winner_id.is_empty():
			partner.set_action("cheer" if duel_winner_id != controlled_id else "bow")
		elif partner_knockback_timer > 0.0:
			partner.set_action("knockback")
		else:
			partner_ai_attack_cooldown = maxf(0.0, partner_ai_attack_cooldown - delta)
			if partner_ai_attack_cooldown <= 0.0 and hero.position.distance_to(partner.position) < 2.65 and player_attack_timer <= 0.0:
				partner_ai_attack_cooldown = 3.6
				partner.set_action("slash_diag_120", true)
				if hero.is_on_floor():
					var mid2 := (hero.get_blade_tip_global_position() + partner.get_blade_tip_global_position()) * 0.5
					arena.spawn_clash_sparks(mid2, 16)
					cam_shake = 0.20
					_apply_damage(controlled_id, SABER_HIT_DAMAGE, "Riposte sabre")
			elif player_attack_timer <= 0.0 and partner_ai_attack_cooldown < 2.7:
				partner.set_action("guard")

	var cam_offset := Vector3(0.0, 3.3, 6.6).rotated(Vector3.UP, cam_orbit_yaw)
	var desired_cam := hero.position + cam_offset
	var shake_off := Vector3(randf_range(-1.0, 1.0), randf_range(-1.0, 1.0), 0.0) * cam_shake
	camera.position = camera.position.lerp(desired_cam, clampf(delta * 6.0, 0.0, 1.0)) + shake_off
	camera.look_at(hero.position + Vector3(0.0, 1.3, 0.0), Vector3.UP)
