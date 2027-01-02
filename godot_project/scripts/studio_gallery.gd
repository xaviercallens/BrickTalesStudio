extends Node3D

## Arène & Galerie Interactive BrickTales Studio :
## - 100 personnages LEGO LDraw organisés en 6 catégories + Carrousel fluide
## - 10 scènes 3D thématiques chargées en temps réel derrière le personnage
## - Test des mouvements & voix françaises HD + Mode Arène Jouable instantané (100 PV, -5 PV/coup) !

const BrickCharScript := preload("res://scripts/brick_character.gd")
const SceneBuilderScript := preload("res://scripts/scene_builder_10.gd")
const VoiceClientScript := preload("res://scripts/voice_client.gd")
const ForceThrowableScript := preload("res://artifacts/props/force_throwable.gd")
const JepaClientScript := preload("res://scripts/jepa_npc_client.gd")
const MicCmdScript := preload("res://scripts/mic_command_controller.gd")

const DEMO_ACTIONS := [
	"hero_super_pose", "slash_diag_120", "pirate_flourish", "mine_swing",
	"engineer_build", "super_genial_dance", "jump_flip", "force_lift", "spin_attack", "cheer"
]

@onready var camera: Camera3D = $MainCamera
@onready var world_env: WorldEnvironment = $WorldEnvironment

var scene_builder: SceneBuilderScript
var voice_client: VoiceClientScript
var jepa_client: JepaClientScript
var mic_controller: MicCmdScript
var jepa_ai_enabled: bool = true
var jepa_viz_enabled: bool = false
var jepa_attack_cooldown: float = 0.0
var showcase_hero: BrickCharScript
var showcase_partner: BrickCharScript

var categories: Array = []
var all_characters: Array = []
var all_scenes: Array = []
var filtered_items: Array = []

var active_tab: String = "all" # "all" | category_id | "scenes"
var selected_idx: int = 0
var carousel_offset: int = 0
const VISIBLE_CARDS: int = 6

var selected_scene_id: String = "galaxie_hangar"
var hero1_cfg: Dictionary = {}
var hero2_cfg: Dictionary = {}
var action_cycle_idx: int = 0
var turntable_angle: float = 0.0
var arena_play_mode: bool = false
var panoramic_view: bool = false
var hero1_hp: int = 100
var hero2_hp: int = 100
var stud_score: int = 0
var attack_timer: float = 0.0
var flip_timer: float = 0.0
var force_throw_timer: float = 0.0
var force_held: bool = false
var held_object: ForceThrowableScript = null
var cam_yaw: float = 0.0
var jumps_left: int = 2
var jump_held: bool = false

# UI references
var tab_buttons: Dictionary = {}
var card_buttons: Array[Button] = []
var page_label: Label
var info_title: Label
var info_badge: Label
var info_power: Label
var info_quote: Label
var info_team: Label
var play_arena_btn: Button
var gallery_ui_root: Control
var arena_hud_root: Control
var arena_hp_label: Label
var voice_mic_btn: Button
var voice_cmd_input: LineEdit
var voice_live_status: Label
var voice_action_timer: float = 0.0
var voice_action_name: String = ""
var mic_btn_was_held: bool = false


func _ready() -> void:
	_load_catalogs()

	scene_builder = SceneBuilderScript.new()
	scene_builder.name = "SceneBuilder10"
	scene_builder.stud_collected.connect(_on_stud_collected)
	scene_builder.force_object_impact.connect(_on_force_impact)
	add_child(scene_builder)

	voice_client = VoiceClientScript.new()
	voice_client.name = "VoiceClient"
	add_child(voice_client)

	jepa_client = JepaClientScript.new()
	jepa_client.name = "JepaNpcClient"
	add_child(jepa_client)

	mic_controller = MicCmdScript.new()
	mic_controller.name = "MicCommandController"
	mic_controller.listening_changed.connect(_on_mic_listening_changed)
	mic_controller.command_received.connect(_on_live_voice_command)
	mic_controller.command_error.connect(_on_live_voice_error)
	add_child(mic_controller)

	if all_characters.size() >= 2:
		hero1_cfg = all_characters[0]
		hero2_cfg = all_characters[1]

	scene_builder.build_scene(selected_scene_id, world_env)
	_build_ui()
	_select_tab("all")
	if "--snap-gallery" in OS.get_cmdline_user_args():
		call_deferred("_capture_gallery_ui_snap")
	elif "--snap-jepa" in OS.get_cmdline_user_args():
		call_deferred("_capture_jepa_qa_snap")
	elif "--snap-cosmos-edge" in OS.get_cmdline_user_args():
		call_deferred("_capture_cosmos_edge_qa_snap")
	elif "--snap-voice-live" in OS.get_cmdline_user_args():
		call_deferred("_capture_voice_live_qa_snap")


func _capture_gallery_ui_snap() -> void:
	for _i in range(10):
		await get_tree().process_frame
	var out_dir := ProjectSettings.globalize_path("res://").path_join("../renders/qa_catalog")
	DirAccess.make_dir_recursive_absolute(out_dir)
	var img := get_viewport().get_texture().get_image()
	img.save_png(out_dir.path_join("ui_gallery_heroes.png"))
	_select_tab("scenes")
	_step_selection(2) # Baie des Corsaires
	for _i in range(10):
		await get_tree().process_frame
	var img2 := get_viewport().get_texture().get_image()
	img2.save_png(out_dir.path_join("ui_gallery_scenes.png"))
	print("[UI-QA] Saved Gallery UI snapshots!")
	get_tree().quit(0)


func _capture_jepa_qa_snap() -> void:
	# Active le mode Arène Jouable + Cerveau EB-JEPA + Trajectoires 3D + Cape SpringBone + Parade IK
	_toggle_arena_play_mode()
	jepa_ai_enabled = true
	jepa_viz_enabled = true
	if jepa_client:
		jepa_client.set_debug_trajectory_visible(true)
	if is_instance_valid(showcase_hero) and is_instance_valid(showcase_partner):
		showcase_hero.position = Vector3(-2.4, 0.0, 2.2)
		showcase_partner.position = Vector3(2.8, 0.0, -1.6)
		showcase_hero.set_action("slash_diag_120", true)
		showcase_partner.set_action("block", true)
		showcase_partner.set_ik_target(showcase_hero.get_blade_tip_global_position(), "parry")
		showcase_partner.apply_jolt_impulse(Vector3(0.45, 0.1, -0.35))
	_update_arena_hud()
	for _i in range(42):
		await get_tree().physics_frame
	_update_arena_hud()
	for _i in range(8):
		await get_tree().process_frame
	var out_dir := ProjectSettings.globalize_path("res://").path_join("../docs/images")
	DirAccess.make_dir_recursive_absolute(out_dir)
	var img := get_viewport().get_texture().get_image()
	img.save_jpg(out_dir.path_join("jepa_skeleton_ik_trajectories.jpg"), 0.90)
	print("[JEPA-QA] Saved jepa_skeleton_ik_trajectories.jpg!")
	get_tree().quit(0)


func _capture_cosmos_edge_qa_snap() -> void:
	# Active Cosmos 3 Edge + trajectoires 3D + lancer Force vers Zara pour déclencher l'esquive balistique !
	_toggle_arena_play_mode()
	jepa_ai_enabled = true
	jepa_viz_enabled = true
	if jepa_client:
		jepa_client.set_debug_trajectory_visible(true)
	if is_instance_valid(showcase_hero) and is_instance_valid(showcase_partner):
		showcase_hero.position = Vector3(-2.8, 0.0, 1.8)
		showcase_partner.position = Vector3(2.8, 0.0, -1.2)
		showcase_hero.set_action("force_throw", true)
		var cand := scene_builder.find_nearest_grabbable(showcase_hero.global_position, 14.0)
		if cand:
			cand.global_position = Vector3(-1.1, 1.45, 0.9)
			cand.force_throw_at(showcase_partner.global_position + Vector3(0.0, 1.0, 0.0), showcase_partner, 11.5)
	for _i in range(18):
		await get_tree().physics_frame
	_update_arena_hud()
	for _i in range(6):
		await get_tree().process_frame
	var out_dir := ProjectSettings.globalize_path("res://").path_join("../docs/images")
	DirAccess.make_dir_recursive_absolute(out_dir)
	var img := get_viewport().get_texture().get_image()
	img.save_jpg(out_dir.path_join("cosmos3_edge_physics_evasion.jpg"), 0.90)
	print("[COSMOS3-QA] Saved cosmos3_edge_physics_evasion.jpg | status=", jepa_client.get_status_text() if jepa_client else "none")
	get_tree().quit(0)


func _capture_voice_live_qa_snap() -> void:
	_toggle_arena_play_mode()
	jepa_ai_enabled = false
	if is_instance_valid(showcase_hero) and is_instance_valid(showcase_partner):
		showcase_hero.position = Vector3(-1.8, 0.0, 1.5)
		showcase_partner.position = Vector3(2.4, 0.0, -0.8)
	var cmd_txt := "Léo, saute sur le pont et utilise la Force !"
	if voice_cmd_input:
		voice_cmd_input.text = cmd_txt
	_on_live_voice_command({
		"ok": true,
		"transcript": cmd_txt,
		"target_actor": "hero1",
		"action": "force_lift",
		"move_vec": [0.0, -1.2],
		"speaker_role": "leo",
		"reply_text": "J'utilise la Force des briques ! Regarde ça !",
		"audio_path": "",
		"stt_engine": "faster-whisper",
	})
	for _i in range(20):
		await get_tree().physics_frame
	for _i in range(8):
		await get_tree().process_frame
	var out_dir := ProjectSettings.globalize_path("res://").path_join("../docs/images")
	DirAccess.make_dir_recursive_absolute(out_dir)
	var img := get_viewport().get_texture().get_image()
	img.save_jpg(out_dir.path_join("voice_live_commands_hud.jpg"), 0.90)
	print("[VOICE-LIVE-QA] Saved voice_live_commands_hud.jpg!")
	get_tree().quit(0)


func _load_catalogs() -> void:
	var project_dir := ProjectSettings.globalize_path("res://")
	var cp := project_dir.path_join("../story_engine/catalog/characters_100.json")
	var sp := project_dir.path_join("../story_engine/catalog/scenes_10.json")

	if FileAccess.file_exists(cp):
		var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(cp))
		if typeof(parsed) == TYPE_DICTIONARY:
			categories = parsed.get("categories", [])
			all_characters = parsed.get("characters", [])

	if FileAccess.file_exists(sp):
		var parsed_s: Variant = JSON.parse_string(FileAccess.get_file_as_string(sp))
		if typeof(parsed_s) == TYPE_DICTIONARY:
			all_scenes = parsed_s.get("scenes", [])


func _make_card_style(bg_col: Color, border_col: Color, border_w: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg_col
	sb.border_color = border_col
	sb.border_width_left = border_w
	sb.border_width_right = border_w
	sb.border_width_top = border_w
	sb.border_width_bottom = border_w
	sb.corner_radius_top_left = 10
	sb.corner_radius_top_right = 10
	sb.corner_radius_bottom_left = 10
	sb.corner_radius_bottom_right = 10
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


func _build_ui() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)

	gallery_ui_root = Control.new()
	gallery_ui_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	canvas.add_child(gallery_ui_root)

	# ── Bandeau Supérieur : Titre + Catégories ───────────────────────────────
	var top_bar := PanelContainer.new()
	top_bar.anchor_left = 0.015
	top_bar.anchor_right = 0.985
	top_bar.offset_top = 10
	top_bar.offset_bottom = 104
	top_bar.add_theme_stylebox_override("panel", _make_card_style(Color(0.08, 0.11, 0.18, 0.88), Color("#38BDF8"), 2))
	gallery_ui_root.add_child(top_bar)

	var top_v := VBoxContainer.new()
	top_v.add_theme_constant_override("separation", 6)
	top_bar.add_child(top_v)

	var title_row := HBoxContainer.new()
	title_row.add_theme_constant_override("separation", 12)
	top_v.add_child(title_row)

	var header_lbl := Label.new()
	header_lbl.text = "BRICKTALES STUDIO — Galerie des 100 Héros & 10 Scènes 3D"
	header_lbl.add_theme_font_size_override("font_size", 20)
	header_lbl.modulate = Color("#FFD43B")
	header_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_row.add_child(header_lbl)

	var genie_btn := Button.new()
	genie_btn.text = "Genie World v3 (W)"
	genie_btn.add_theme_stylebox_override("normal", _make_card_style(Color("#0E7490"), Color("#67E8F9"), 2))
	genie_btn.pressed.connect(_open_genie_scene)
	title_row.add_child(genie_btn)

	var esc_btn := Button.new()
	esc_btn.text = "Escape Games (E)"
	esc_btn.add_theme_stylebox_override("normal", _make_card_style(Color("#BE123C"), Color("#FDA4AF"), 2))
	esc_btn.pressed.connect(_open_escape_scene)
	title_row.add_child(esc_btn)

	var movie_btn := Button.new()
	movie_btn.text = "Film MP4 (C)"
	movie_btn.add_theme_stylebox_override("normal", _make_card_style(Color("#B45309"), Color("#FDE047"), 2))
	movie_btn.pressed.connect(_open_movie_scene)
	title_row.add_child(movie_btn)

	var xr_btn := Button.new()
	xr_btn.text = "VR Quest 3S (X)"
	xr_btn.add_theme_stylebox_override("normal", _make_card_style(Color("#5B21B6"), Color("#C084FC"), 2))
	xr_btn.pressed.connect(_open_xr_scene)
	title_row.add_child(xr_btn)

	var duel_btn := Button.new()
	duel_btn.text = "Film Duel 3 min (D)"
	duel_btn.pressed.connect(_open_duel_scene)
	title_row.add_child(duel_btn)

	var tabs_row := HBoxContainer.new()
	tabs_row.add_theme_constant_override("separation", 6)
	top_v.add_child(tabs_row)

	_add_tab_btn(tabs_row, "all", "Tous (%d)" % all_characters.size(), Color("#38BDF8"))
	for cat in categories:
		var cid: String = str(cat.get("id", ""))
		var lbl: String = str(cat.get("label", cid))
		var col := Color(str(cat.get("color", "#38BDF8")))
		_add_tab_btn(tabs_row, cid, lbl, col)
	_add_tab_btn(tabs_row, "scenes", "10 Scènes 3D", Color("#F5C724"))

	# ── Fiche Détaillée à Droite ─────────────────────────────────────────────
	var info_panel := PanelContainer.new()
	info_panel.anchor_left = 0.67
	info_panel.anchor_right = 0.985
	info_panel.anchor_top = 0.165
	info_panel.anchor_bottom = 0.69
	info_panel.add_theme_stylebox_override("panel", _make_card_style(Color(0.08, 0.11, 0.18, 0.88), Color("#F5C724"), 2))
	gallery_ui_root.add_child(info_panel)

	var info_v := VBoxContainer.new()
	info_v.add_theme_constant_override("separation", 8)
	info_panel.add_child(info_v)

	info_badge = Label.new()
	info_badge.add_theme_font_size_override("font_size", 14)
	info_badge.modulate = Color("#38BDF8")
	info_v.add_child(info_badge)

	info_title = Label.new()
	info_title.add_theme_font_size_override("font_size", 22)
	info_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_v.add_child(info_title)

	info_power = Label.new()
	info_power.add_theme_font_size_override("font_size", 15)
	info_power.modulate = Color("#FFD43B")
	info_power.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_v.add_child(info_power)

	info_quote = Label.new()
	info_quote.add_theme_font_size_override("font_size", 15)
	info_quote.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_v.add_child(info_quote)

	var act_row1 := HBoxContainer.new()
	act_row1.add_theme_constant_override("separation", 8)
	info_v.add_child(act_row1)

	var voice_btn := Button.new()
	voice_btn.text = "Écouter Voix FR (V)"
	voice_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	voice_btn.pressed.connect(_play_selected_voice)
	act_row1.add_child(voice_btn)

	var move_btn := Button.new()
	move_btn.text = "Mouvement (M)"
	move_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	move_btn.pressed.connect(_cycle_hero_action)
	act_row1.add_child(move_btn)

	var act_row2 := HBoxContainer.new()
	act_row2.add_theme_constant_override("separation", 8)
	info_v.add_child(act_row2)

	var h1_btn := Button.new()
	h1_btn.text = "Mettre en Héros 1"
	h1_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h1_btn.pressed.connect(func() -> void: _assign_selected_hero(1))
	act_row2.add_child(h1_btn)

	var h2_btn := Button.new()
	h2_btn.text = "Mettre en Héros 2"
	h2_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h2_btn.pressed.connect(func() -> void: _assign_selected_hero(2))
	act_row2.add_child(h2_btn)

	info_team = Label.new()
	info_team.add_theme_font_size_override("font_size", 13)
	info_team.modulate = Color("#B8D0EC")
	info_team.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_v.add_child(info_team)

	play_arena_btn = Button.new()
	play_arena_btn.text = "JOUER DANS CETTE ARÈNE ! (Entrée)"
	play_arena_btn.add_theme_font_size_override("font_size", 16)
	play_arena_btn.add_theme_stylebox_override("normal", _make_card_style(Color("#15803D"), Color("#4ADE80"), 2))
	play_arena_btn.pressed.connect(_toggle_arena_play_mode)
	info_v.add_child(play_arena_btn)

	# ── Carrousel Horizontal en Bas ──────────────────────────────────────────
	var car_panel := PanelContainer.new()
	car_panel.anchor_left = 0.015
	car_panel.anchor_right = 0.985
	car_panel.anchor_top = 0.72
	car_panel.anchor_bottom = 0.98
	car_panel.add_theme_stylebox_override("panel", _make_card_style(Color(0.06, 0.09, 0.15, 0.92), Color("#475876"), 2))
	gallery_ui_root.add_child(car_panel)

	var car_v := VBoxContainer.new()
	car_v.add_theme_constant_override("separation", 6)
	car_panel.add_child(car_v)

	var nav_head := HBoxContainer.new()
	car_v.add_child(nav_head)

	page_label = Label.new()
	page_label.add_theme_font_size_override("font_size", 14)
	page_label.modulate = Color("#FFD43B")
	page_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	nav_head.add_child(page_label)

	var hint_lbl := Label.new()
	hint_lbl.text = "Flèches ← / → : Carrousel | Clic carte : Aperçu 3D | Entrée : Jouer dans l'Arène !"
	hint_lbl.add_theme_font_size_override("font_size", 13)
	hint_lbl.modulate = Color("#B8C5D6")
	nav_head.add_child(hint_lbl)

	var car_row := HBoxContainer.new()
	car_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	car_row.add_theme_constant_override("separation", 8)
	car_v.add_child(car_row)

	var prev_btn := Button.new()
	prev_btn.text = "◀"
	prev_btn.custom_minimum_size = Vector2(46, 0)
	prev_btn.add_theme_font_size_override("font_size", 22)
	prev_btn.pressed.connect(func() -> void: _step_selection(-1))
	car_row.add_child(prev_btn)

	for i in range(VISIBLE_CARDS):
		var cbtn := Button.new()
		cbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cbtn.size_flags_vertical = Control.SIZE_EXPAND_FILL
		cbtn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cbtn.add_theme_font_size_override("font_size", 14)
		var slot := i
		cbtn.pressed.connect(func() -> void: _on_card_clicked(slot))
		car_row.add_child(cbtn)
		card_buttons.append(cbtn)

	var next_btn := Button.new()
	next_btn.text = "▶"
	next_btn.custom_minimum_size = Vector2(46, 0)
	next_btn.add_theme_font_size_override("font_size", 22)
	next_btn.pressed.connect(func() -> void: _step_selection(1))
	car_row.add_child(next_btn)

	# ── HUD Mode Arène Jouable (quand on lance l'arène depuis la Galerie) ───
	arena_hud_root = Control.new()
	arena_hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	arena_hud_root.visible = false
	canvas.add_child(arena_hud_root)

	var ah_panel := PanelContainer.new()
	ah_panel.anchor_left = 0.02
	ah_panel.anchor_right = 0.98
	ah_panel.offset_top = 12
	ah_panel.offset_bottom = 72
	ah_panel.add_theme_stylebox_override("panel", _make_card_style(Color(0.08, 0.11, 0.18, 0.88), Color("#4ADE80"), 2))
	arena_hud_root.add_child(ah_panel)

	var ah_row := HBoxContainer.new()
	ah_row.add_theme_constant_override("separation", 14)
	ah_panel.add_child(ah_row)

	arena_hp_label = Label.new()
	arena_hp_label.add_theme_font_size_override("font_size", 18)
	arena_hp_label.modulate = Color("#FFD43B")
	arena_hp_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	ah_row.add_child(arena_hp_label)

	var back_btn := Button.new()
	back_btn.text = "Retour Galerie Carrousel (Échap)"
	back_btn.pressed.connect(_toggle_arena_play_mode)
	ah_row.add_child(back_btn)

	# ── Barre de Consignes Vocales Live au Micro (Étape 4) ───────────────────
	var voice_panel := PanelContainer.new()
	voice_panel.anchor_left = 0.02
	voice_panel.anchor_right = 0.98
	voice_panel.anchor_top = 1.0
	voice_panel.anchor_bottom = 1.0
	voice_panel.offset_top = -104
	voice_panel.offset_bottom = -12
	voice_panel.add_theme_stylebox_override("panel", _make_card_style(Color(0.06, 0.09, 0.16, 0.90), Color("#38BDF8"), 2))
	arena_hud_root.add_child(voice_panel)

	var vp_v := VBoxContainer.new()
	vp_v.add_theme_constant_override("separation", 6)
	voice_panel.add_child(vp_v)

	voice_live_status = Label.new()
	voice_live_status.text = "Micro Live prêt : appuie sur V (ou Micro) et parle ! Ex: « Léo, saute ! » · « Zara, utilise la Force ! » · « Tous ensemble, on danse ! »"
	voice_live_status.add_theme_font_size_override("font_size", 15)
	voice_live_status.modulate = Color("#BAE6FD")
	voice_live_status.clip_text = true
	vp_v.add_child(voice_live_status)

	var vp_row := HBoxContainer.new()
	vp_row.add_theme_constant_override("separation", 10)
	vp_v.add_child(vp_row)

	voice_mic_btn = Button.new()
	voice_mic_btn.text = "Micro Live (V)"
	voice_mic_btn.custom_minimum_size = Vector2(150, 36)
	voice_mic_btn.add_theme_stylebox_override("normal", _make_card_style(Color("#0284C7"), Color("#7DD3FC"), 2))
	voice_mic_btn.pressed.connect(func() -> void:
		if mic_controller:
			mic_controller.toggle_listening()
	)
	vp_row.add_child(voice_mic_btn)

	voice_cmd_input = LineEdit.new()
	voice_cmd_input.placeholder_text = "Ou écris / dicte (Win+H) une consigne vocale en direct..."
	voice_cmd_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	voice_cmd_input.text_submitted.connect(_on_voice_text_submitted)
	vp_row.add_child(voice_cmd_input)

	var send_cmd_btn := Button.new()
	send_cmd_btn.text = "Exécuter en 3D"
	send_cmd_btn.custom_minimum_size = Vector2(140, 36)
	send_cmd_btn.add_theme_stylebox_override("normal", _make_card_style(Color("#15803D"), Color("#86EFAC"), 2))
	send_cmd_btn.pressed.connect(func() -> void:
		if voice_cmd_input:
			_on_voice_text_submitted(voice_cmd_input.text)
	)
	vp_row.add_child(send_cmd_btn)


func _add_tab_btn(parent: Node, tab_id: String, label_txt: String, col: Color) -> void:
	var btn := Button.new()
	btn.text = label_txt
	btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	btn.add_theme_stylebox_override("normal", _make_card_style(col.darkened(0.65), col, 2))
	btn.pressed.connect(func() -> void: _select_tab(tab_id))
	parent.add_child(btn)
	tab_buttons[tab_id] = btn


func _select_tab(tab_id: String) -> void:
	active_tab = tab_id
	selected_idx = 0
	carousel_offset = 0
	filtered_items.clear()

	if tab_id == "scenes":
		filtered_items = all_scenes.duplicate()
	elif tab_id == "all":
		filtered_items = all_characters.duplicate()
	else:
		for c in all_characters:
			if str(c.get("category", "")) == tab_id:
				filtered_items.append(c)

	for tid in tab_buttons.keys():
		var b: Button = tab_buttons[tid]
		b.modulate = Color(1.2, 1.2, 1.2, 1.0) if tid == tab_id else Color(0.78, 0.82, 0.90, 1.0)

	_refresh_selection()


func _step_selection(delta_idx: int) -> void:
	if filtered_items.is_empty():
		return
	selected_idx = posmod(selected_idx + delta_idx, filtered_items.size())
	if selected_idx < carousel_offset:
		carousel_offset = selected_idx
	elif selected_idx >= carousel_offset + VISIBLE_CARDS:
		carousel_offset = selected_idx - VISIBLE_CARDS + 1
	carousel_offset = clampi(carousel_offset, 0, maxi(0, filtered_items.size() - VISIBLE_CARDS))
	_refresh_selection()


func _on_card_clicked(slot: int) -> void:
	var idx := carousel_offset + slot
	if idx >= 0 and idx < filtered_items.size():
		selected_idx = idx
		_refresh_selection()


func _refresh_selection() -> void:
	if filtered_items.is_empty():
		return
	var item: Dictionary = filtered_items[selected_idx]

	if active_tab == "scenes":
		selected_scene_id = str(item.get("id", "galaxie_hangar"))
		scene_builder.build_scene(selected_scene_id, world_env)
		info_badge.text = "SCÈNE 3D (%d / %d)" % [selected_idx + 1, filtered_items.size()]
		info_title.text = str(item.get("name", "Scène"))
		info_power.text = "Thème : " + str(item.get("category", "")).capitalize()
		info_quote.text = str(item.get("tagline", ""))
		_spawn_showcase_pair(hero1_cfg, hero2_cfg)
	else:
		var cat_id := str(item.get("category", "galaxie"))
		info_badge.text = "HÉROS #%d / %d  •  %s" % [selected_idx + 1, filtered_items.size(), cat_id.to_upper()]
		info_title.text = str(item.get("name", "Héros"))
		info_power.text = "Pouvoir : %s  |  Arme : %s" % [str(item.get("power", "")), str(item.get("weapon", "aucune"))]
		info_quote.text = "« %s »" % str(item.get("catchphrase", ""))
		_spawn_showcase_single(item)

	info_team.text = "Équipe Arène : %s  VS  %s\nScène active : %s" % [
		str(hero1_cfg.get("name", "Léo")),
		str(hero2_cfg.get("name", "Zara")),
		_scene_name(selected_scene_id)
	]

	_refresh_carousel_cards()


func _scene_name(sid: String) -> String:
	for s in all_scenes:
		if str(s.get("id", "")) == sid:
			return str(s.get("name", sid))
	return sid


func _refresh_carousel_cards() -> void:
	page_label.text = "Sélection : %d / %d" % [selected_idx + 1, filtered_items.size()]
	for i in range(VISIBLE_CARDS):
		var btn: Button = card_buttons[i]
		var idx := carousel_offset + i
		if idx < filtered_items.size():
			btn.visible = true
			var it: Dictionary = filtered_items[idx]
			var is_sel := (idx == selected_idx)
			var col_hex := str(it.get("primary_color", it.get("accent_color", "#38BDF8")))
			var accent_col := Color(col_hex)
			var bg := accent_col.darkened(0.55) if is_sel else Color(0.11, 0.15, 0.24, 0.92)
			var border := Color("#FFD43B") if is_sel else accent_col.lightened(0.15)
			btn.add_theme_stylebox_override("normal", _make_card_style(bg, border, 3 if is_sel else 1))
			if active_tab == "scenes":
				btn.text = "%d. %s\n[%s]" % [idx + 1, str(it.get("name", "")), str(it.get("category", ""))]
			else:
				btn.text = "%s\n(%s)" % [str(it.get("name", "")), str(it.get("power", ""))]
		else:
			btn.visible = false


func _clear_showcase_chars() -> void:
	if is_instance_valid(showcase_hero):
		showcase_hero.queue_free()
		showcase_hero = null
	if is_instance_valid(showcase_partner):
		showcase_partner.queue_free()
		showcase_partner = null


func _spawn_showcase_single(cfg: Dictionary) -> void:
	_clear_showcase_chars()
	showcase_hero = BrickCharScript.new()
	add_child(showcase_hero)
	showcase_hero.setup(cfg)
	showcase_hero.position = Vector3(-1.1, 0.25, 0.4)
	showcase_hero.rotation.y = PI
	showcase_hero.set_saber_ignited(true)
	showcase_hero.set_action(str(cfg.get("signature_action", "hero_super_pose")), true)


func _spawn_showcase_pair(cfg1: Dictionary, cfg2: Dictionary) -> void:
	_clear_showcase_chars()
	if not cfg1.is_empty():
		showcase_hero = BrickCharScript.new()
		add_child(showcase_hero)
		showcase_hero.setup(cfg1)
		showcase_hero.position = Vector3(-2.1, 0.25, 0.2)
		showcase_hero.rotation_degrees.y = -90.0
		showcase_hero.set_saber_ignited(true)
		showcase_hero.set_action(str(cfg1.get("signature_action", "guard")), true)
	if not cfg2.is_empty():
		showcase_partner = BrickCharScript.new()
		add_child(showcase_partner)
		showcase_partner.setup(cfg2)
		showcase_partner.position = Vector3(2.1, 0.25, 0.2)
		showcase_partner.rotation_degrees.y = 90.0
		showcase_partner.set_saber_ignited(true)
		showcase_partner.set_action(str(cfg2.get("signature_action", "guard")), true)


func _assign_selected_hero(slot: int) -> void:
	if active_tab == "scenes" or filtered_items.is_empty():
		return
	var item: Dictionary = filtered_items[selected_idx]
	if slot == 1:
		hero1_cfg = item
	else:
		hero2_cfg = item
	_refresh_selection()


func _cycle_hero_action() -> void:
	if not is_instance_valid(showcase_hero):
		return
	action_cycle_idx = (action_cycle_idx + 1) % DEMO_ACTIONS.size()
	var act: String = DEMO_ACTIONS[action_cycle_idx]
	showcase_hero.set_action(act, true)
	info_power.text = "Mouvement testé : " + act


func _play_selected_voice() -> void:
	if filtered_items.is_empty() or not voice_client:
		return
	var item: Dictionary = filtered_items[selected_idx]
	var cid: String = str(item.get("id", "leo"))
	var project_dir := ProjectSettings.globalize_path("res://")
	var pre_mp3 := project_dir.path_join("../renders/voices/gallery/%s.mp3" % cid)
	var pre_wav := project_dir.path_join("../renders/voices/gallery/%s.wav" % cid)
	var role := str(item.get("voice_role", "leo"))
	if voice_client.play_audio_file(pre_mp3, role):
		return
	if voice_client.play_audio_file(pre_wav, role):
		return
	var txt := str(item.get("catchphrase", item.get("tagline", "")))
	voice_client.speak_live(role, txt)


func _toggle_arena_play_mode() -> void:
	arena_play_mode = not arena_play_mode
	gallery_ui_root.visible = not arena_play_mode
	arena_hud_root.visible = arena_play_mode
	held_object = null
	if arena_play_mode:
		hero1_hp = 100
		hero2_hp = 100
		cam_yaw = 0.0
		_spawn_showcase_pair(hero1_cfg, hero2_cfg)
		_update_arena_hud()
	else:
		_refresh_selection()


func _on_stud_collected(val: int) -> void:
	stud_score += val
	if arena_play_mode:
		_update_arena_hud()


func _on_force_impact(_pos: Vector3, hit_target: Node3D) -> void:
	if arena_play_mode and is_instance_valid(hit_target) and hit_target == showcase_partner:
		hero2_hp = maxi(0, hero2_hp - 5)
		stud_score += 250
		showcase_partner.set_action("knockback", true)
		var push_dir := (showcase_partner.global_position - showcase_hero.global_position).normalized()
		showcase_partner.apply_jolt_impulse(push_dir * 2.4 + Vector3(0.0, 0.8, 0.0))
		_update_arena_hud()


func _trigger_arena_force() -> void:
	if not is_instance_valid(showcase_hero):
		return
	if is_instance_valid(held_object) and held_object.state == ForceThrowableScript.State.HELD:
		var tpos := showcase_hero.global_position + (-showcase_hero.global_transform.basis.z) * 14.0 + Vector3(0.0, 1.1, 0.0)
		var tnode: Node3D = null
		if is_instance_valid(showcase_partner) and showcase_hero.global_position.distance_to(showcase_partner.global_position) < 18.0:
			tpos = showcase_partner.global_position + Vector3(0.0, 1.1, 0.0)
			tnode = showcase_partner
		held_object.force_throw_at(tpos, tnode, 19.0)
		showcase_hero.set_force_target(null)
		held_object = null
		force_throw_timer = 0.45
		return
	var cand := scene_builder.find_nearest_grabbable(showcase_hero.global_position, 11.0)
	if cand:
		cand.force_grab(showcase_hero, showcase_hero.saber_color)
		held_object = cand
		showcase_hero.set_force_target(cand)


func _update_arena_hud() -> void:
	var jepa_tag := "OFF"
	if jepa_ai_enabled and jepa_client:
		jepa_tag = jepa_client.get_hud_badge(jepa_viz_enabled)
	arena_hp_label.text = "%s %d PV vs %s %d PV | %d★ | %s | F:Sabre E:Force J:JEPA K:Cosmos" % [
		str(hero1_cfg.get("name", "H1")).get_slice(" ", 0), hero1_hp,
		str(hero2_cfg.get("name", "H2")).get_slice(" ", 0), hero2_hp,
		stud_score, jepa_tag,
	]


func _open_duel_scene() -> void:
	get_tree().change_scene_to_file("res://scenes/DuelDemo.tscn")


func _open_xr_scene() -> void:
	get_tree().change_scene_to_file("res://scenes/BrickTalesXR.tscn")


func _open_movie_scene() -> void:
	get_tree().change_scene_to_file("res://scenes/MovieMaker.tscn")


func _open_escape_scene() -> void:
	get_tree().change_scene_to_file("res://scenes/EscapeGame.tscn")


func _open_genie_scene() -> void:
	get_tree().change_scene_to_file("res://scenes/GenieWorld.tscn")


func _on_voice_text_submitted(txt: String) -> void:
	var cleaned := txt.strip_edges()
	if cleaned.is_empty():
		return
	if voice_cmd_input:
		voice_cmd_input.release_focus()
	if voice_live_status:
		voice_live_status.text = "Consigne envoyée : « %s »..." % cleaned
	if mic_controller:
		mic_controller.send_text_command(cleaned)


func _on_mic_listening_changed(listening: bool) -> void:
	if not voice_mic_btn or not voice_live_status:
		return
	if listening:
		voice_mic_btn.text = "STOP & ENVOYER (V)"
		voice_mic_btn.add_theme_stylebox_override("normal", _make_card_style(Color("#DC2626"), Color("#FCA5A5"), 2))
		voice_live_status.text = "ÉCOUTE MICRO EN COURS... Parle clairement en français puis rappuie sur V !"
		voice_live_status.modulate = Color("#FCA5A5")
	else:
		voice_mic_btn.text = "Micro Live (V)"
		voice_mic_btn.add_theme_stylebox_override("normal", _make_card_style(Color("#0284C7"), Color("#7DD3FC"), 2))
		voice_live_status.text = "Transcription vocale en cours (faster-whisper FR)..."
		voice_live_status.modulate = Color("#FDE047")


func _on_live_voice_error(msg: String) -> void:
	if voice_live_status:
		voice_live_status.text = "Micro : " + msg
		voice_live_status.modulate = Color("#FDBA74")


func _on_live_voice_command(d: Dictionary) -> void:
	var transcript := str(d.get("transcript", ""))
	var target_actor := str(d.get("target_actor", "hero1"))
	var action := str(d.get("action", "cheer"))
	var reply := str(d.get("reply_text", "C'est parti !"))
	var audio_path := str(d.get("audio_path", ""))
	var role := str(d.get("speaker_role", "leo"))
	var switch_sc: Variant = d.get("switch_scene_id", null)

	if switch_sc != null and not str(switch_sc).is_empty() and str(switch_sc) != selected_scene_id:
		selected_scene_id = str(switch_sc)
		scene_builder.build_scene(selected_scene_id, world_env)

	var mv: Array = d.get("move_vec", [0.0, 0.0])
	var impulse := Vector3(float(mv[0]), 0.0, float(mv[1])) if mv.size() >= 2 else Vector3.ZERO

	var targets: Array[BrickCharScript] = []
	if target_actor == "both":
		if is_instance_valid(showcase_hero): targets.append(showcase_hero)
		if is_instance_valid(showcase_partner): targets.append(showcase_partner)
	elif target_actor == "hero2":
		if is_instance_valid(showcase_partner): targets.append(showcase_partner)
	else:
		if is_instance_valid(showcase_hero): targets.append(showcase_hero)

	for ch in targets:
		if action == "jump_flip":
			ch.velocity.y = 11.4
			ch.velocity.x += impulse.x * 1.4
			ch.velocity.z += impulse.z * 1.4
			ch.set_action("jump_flip", true)
			if ch == showcase_hero:
				flip_timer = 0.75
		elif action == "force_throw" or action == "force_lift":
			if ch == showcase_hero:
				_trigger_arena_force()
			ch.set_action(action, true)
			voice_action_name = action
			voice_action_timer = 1.6
		elif action == "slash_diag_120":
			ch.set_action("slash_diag_120", true)
			if ch == showcase_hero:
				attack_timer = 0.85
		else:
			ch.velocity.x += impulse.x * 1.2
			ch.velocity.z += impulse.z * 1.2
			ch.set_action(action, true)
			if ch == showcase_hero:
				voice_action_name = action
				voice_action_timer = 1.8

	if voice_live_status:
		voice_live_status.text = "Tu as dit : « %s »  ->  [%s] : « %s »" % [transcript, action, reply]
		voice_live_status.modulate = Color("#86EFAC")

	if voice_client:
		if not audio_path.is_empty():
			voice_client.play_audio_file(audio_path, role)
		else:
			voice_client.speak_live(role, reply)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.pressed and arena_play_mode:
		if event.button_index == MOUSE_BUTTON_RIGHT:
			_trigger_arena_force()
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if arena_play_mode:
			if voice_cmd_input and voice_cmd_input.has_focus():
				if event.keycode == KEY_ESCAPE:
					voice_cmd_input.release_focus()
				return
			if event.keycode == KEY_ESCAPE:
				_toggle_arena_play_mode()
			elif event.keycode == KEY_V:
				if mic_controller:
					mic_controller.toggle_listening()
			elif event.keycode == KEY_T:
				if voice_cmd_input:
					voice_cmd_input.grab_focus()
			elif event.keycode == KEY_R:
				hero1_hp = 100
				hero2_hp = 100
				_update_arena_hud()
			elif event.keycode == KEY_J:
				if not jepa_ai_enabled:
					jepa_ai_enabled = true
					jepa_viz_enabled = true
				elif not jepa_viz_enabled:
					jepa_viz_enabled = true
				else:
					jepa_viz_enabled = false
					jepa_ai_enabled = false
				if jepa_client:
					jepa_client.set_debug_trajectory_visible(jepa_viz_enabled)
				_update_arena_hud()
			elif event.keycode == KEY_K:
				if jepa_client:
					var next_b := jepa_client.cycle_backend()
					if voice_live_status:
						voice_live_status.text = "Voie C — Backend physique basculé : %s (%s)" % [next_b, jepa_client.get_status_text()]
						voice_live_status.modulate = Color("#A5F3FC")
				_update_arena_hud()
			return
		match event.keycode:
			KEY_LEFT:
				_step_selection(-1)
			KEY_RIGHT:
				_step_selection(1)
			KEY_V:
				_play_selected_voice()
			KEY_M:
				_cycle_hero_action()
			KEY_P:
				panoramic_view = not panoramic_view
			KEY_ENTER, KEY_KP_ENTER:
				_toggle_arena_play_mode()
			KEY_D:
				_open_duel_scene()
			KEY_X:
				_open_xr_scene()
			KEY_C:
				_open_movie_scene()
			KEY_E:
				_open_escape_scene()
			KEY_W:
				_open_genie_scene()


func _process(delta: float) -> void:
	scene_builder.step_animation(delta)
	if is_instance_valid(showcase_hero):
		showcase_hero.update_animation(delta)
		if not arena_play_mode and active_tab != "scenes":
			turntable_angle += delta * 0.55
			showcase_hero.rotation.y = PI + sin(turntable_angle) * 0.65
	if is_instance_valid(showcase_partner):
		showcase_partner.update_animation(delta)

	if not arena_play_mode:
		var is_wide := (active_tab == "scenes" or panoramic_view)
		var cam_t := Vector3(0.0, 2.5, -5.5) if is_wide else Vector3(-0.35, 1.35, 0.2)
		var cam_p := Vector3(sin(turntable_angle * 0.30) * 3.8, 9.0, 19.5) if is_wide else Vector3(0.45, 2.25, 4.9)
		camera.position = camera.position.lerp(cam_p, clampf(delta * 4.0, 0.0, 1.0))
		camera.look_at(cam_t, Vector3.UP)


func _physics_process(delta: float) -> void:
	if not arena_play_mode or not is_instance_valid(showcase_hero):
		return
	var typing_cmd := (voice_cmd_input != null and voice_cmd_input.has_focus())
	var mic_joy_now := Input.is_joy_button_pressed(0, JOY_BUTTON_BACK)
	if mic_joy_now and not mic_btn_was_held and mic_controller:
		mic_controller.toggle_listening()
	mic_btn_was_held = mic_joy_now

	var mx := 0.0 if typing_cmd else Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
	var mz := 0.0 if typing_cmd else Input.get_joy_axis(0, JOY_AXIS_LEFT_Y)
	if absf(mx) < 0.18: mx = 0.0
	if absf(mz) < 0.18: mz = 0.0
	if not typing_cmd:
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_Q) or Input.is_key_pressed(KEY_LEFT): mx -= 1.0
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): mx += 1.0
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_Z) or Input.is_key_pressed(KEY_UP): mz -= 1.0
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): mz += 1.0

	var look_x := Input.get_joy_axis(0, JOY_AXIS_RIGHT_X)
	if absf(look_x) > 0.2:
		cam_yaw -= look_x * delta * 2.2

	var mv := Vector3(mx, 0.0, mz).rotated(Vector3.UP, cam_yaw)
	if mv.length() > 1.0:
		mv = mv.normalized()

	showcase_hero.floor_max_angle = deg_to_rad(52.0)
	showcase_hero.floor_snap_length = 0.25
	showcase_hero.velocity.x = lerpf(showcase_hero.velocity.x, mv.x * 8.2, clampf(delta * 14.0, 0.0, 1.0))
	showcase_hero.velocity.z = lerpf(showcase_hero.velocity.z, mv.z * 8.2, clampf(delta * 14.0, 0.0, 1.0))
	if showcase_hero.is_on_floor():
		jumps_left = 2
	var jnow := (not typing_cmd) and (Input.is_key_pressed(KEY_SPACE) or Input.is_joy_button_pressed(0, JOY_BUTTON_A))
	if jnow and not jump_held and jumps_left > 0:
		showcase_hero.velocity.y = 11.2 if jumps_left == 2 else 10.4
		if jumps_left == 1:
			flip_timer = 0.55
		jumps_left -= 1
	jump_held = jnow
	if not showcase_hero.is_on_floor():
		showcase_hero.velocity.y -= 21.0 * delta
	showcase_hero.move_and_slide()
	showcase_hero.position.x = clampf(showcase_hero.position.x, -28.0, 28.0)
	showcase_hero.position.z = clampf(showcase_hero.position.z, -22.0, 22.0)
	if showcase_hero.position.y < -1.5:
		showcase_hero.position = Vector3(0.0, 1.5, 0.0)
		showcase_hero.velocity = Vector3.ZERO

	if mv.length() > 0.12:
		showcase_hero.rotation.y = lerp_angle(showcase_hero.rotation.y, atan2(-mv.x, -mv.z), clampf(delta * 10.0, 0.0, 1.0))

	if (not typing_cmd) and (Input.is_key_pressed(KEY_F) or Input.is_joy_button_pressed(0, JOY_BUTTON_X)) and attack_timer <= 0.0:
		attack_timer = 0.80
		showcase_hero.set_action("slash_diag_120", true)
		if is_instance_valid(showcase_partner) and showcase_hero.position.distance_to(showcase_partner.position) < 2.9:
			hero2_hp = maxi(0, hero2_hp - 5)
			showcase_partner.set_action("knockback", true)
			_update_arena_hud()

	var fnow := (not typing_cmd) and (Input.is_key_pressed(KEY_E) or Input.is_joy_button_pressed(0, JOY_BUTTON_LEFT_SHOULDER))
	if fnow and not force_held:
		_trigger_arena_force()
	force_held = fnow

	attack_timer = maxf(0.0, attack_timer - delta)
	flip_timer = maxf(0.0, flip_timer - delta)
	force_throw_timer = maxf(0.0, force_throw_timer - delta)
	voice_action_timer = maxf(0.0, voice_action_timer - delta)
	if force_throw_timer > 0.0:
		showcase_hero.set_action("force_throw")
	elif is_instance_valid(held_object) and held_object.state == ForceThrowableScript.State.HELD:
		showcase_hero.set_action("force_lift")
	elif voice_action_timer > 0.0 and not voice_action_name.is_empty():
		showcase_hero.set_action(voice_action_name)
	elif attack_timer <= 0.0:
		if flip_timer > 0.0:
			showcase_hero.set_action("jump_flip")
		elif mv.length() > 0.15:
			showcase_hero.set_action("run")
		else:
			showcase_hero.set_action("guard")

	if is_instance_valid(showcase_partner):
		# Mode Co-op 2 Joueurs automatique : si une 2e manette USB (Joypad 1) est branchée, Joueur 2 contrôle Héros 2 !
		var p2_x := Input.get_joy_axis(1, JOY_AXIS_LEFT_X)
		var p2_z := Input.get_joy_axis(1, JOY_AXIS_LEFT_Y)
		if absf(p2_x) > 0.22 or absf(p2_z) > 0.22 or Input.is_joy_button_pressed(1, JOY_BUTTON_A) or Input.is_joy_button_pressed(1, JOY_BUTTON_X):
			var p2_mv := Vector3(p2_x if absf(p2_x) > 0.2 else 0.0, 0.0, p2_z if absf(p2_z) > 0.2 else 0.0)
			if p2_mv.length() > 1.0:
				p2_mv = p2_mv.normalized()
			showcase_partner.velocity.x = lerpf(showcase_partner.velocity.x, p2_mv.x * 8.0, clampf(delta * 14.0, 0.0, 1.0))
			showcase_partner.velocity.z = lerpf(showcase_partner.velocity.z, p2_mv.z * 8.0, clampf(delta * 14.0, 0.0, 1.0))
			if showcase_partner.is_on_floor() and Input.is_joy_button_pressed(1, JOY_BUTTON_A):
				showcase_partner.velocity.y = 10.8
			if not showcase_partner.is_on_floor():
				showcase_partner.velocity.y -= 21.0 * delta
			showcase_partner.move_and_slide()
			showcase_partner.position.x = clampf(showcase_partner.position.x, -28.0, 28.0)
			showcase_partner.position.z = clampf(showcase_partner.position.z, -22.0, 22.0)
			if p2_mv.length() > 0.15:
				showcase_partner.rotation.y = lerp_angle(showcase_partner.rotation.y, atan2(-p2_mv.x, -p2_mv.z), clampf(delta * 10.0, 0.0, 1.0))
				showcase_partner.set_action("run")
			if Input.is_joy_button_pressed(1, JOY_BUTTON_X):
				showcase_partner.set_action("slash_diag_120", true)
				if showcase_partner.position.distance_to(showcase_hero.position) < 2.9:
					hero1_hp = maxi(0, hero1_hp - 5)
					_update_arena_hud()
		else:
			if jepa_ai_enabled and jepa_client:
				jepa_attack_cooldown = maxf(0.0, jepa_attack_cooldown - delta)
				var hazards: Array = []
				for ft in scene_builder.throwables:
					if is_instance_valid(ft) and ft.visible and (ft.state == ForceThrowableScript.State.THROWN or ft.state == ForceThrowableScript.State.HELD):
						var hv: Vector3 = ft.throw_velocity if ft.state == ForceThrowableScript.State.THROWN else Vector3.ZERO
						hazards.append([ft.global_position.x, ft.global_position.y, ft.global_position.z, hv.x, hv.y, hv.z, 0.85])
				var jcmd := jepa_client.step_agent(
					delta, showcase_partner, showcase_hero, showcase_hero.current_action,
					"duel", [], hazards
				)
				var jvx := float(jcmd.get("vx", 0.0))
				var jvz := float(jcmd.get("vz", 0.0))
				showcase_partner.floor_max_angle = deg_to_rad(52.0)
				showcase_partner.velocity.x = lerpf(showcase_partner.velocity.x, jvx, clampf(delta * 8.0, 0.0, 1.0))
				showcase_partner.velocity.z = lerpf(showcase_partner.velocity.z, jvz, clampf(delta * 8.0, 0.0, 1.0))
				if bool(jcmd.get("jump", false)) and showcase_partner.is_on_floor():
					showcase_partner.velocity.y = 10.6
				if not showcase_partner.is_on_floor():
					showcase_partner.velocity.y -= 21.0 * delta
				showcase_partner.move_and_slide()
				showcase_partner.position.x = clampf(showcase_partner.position.x, -26.0, 26.0)
				showcase_partner.position.z = clampf(showcase_partner.position.z, -20.0, 20.0)
				showcase_partner.look_at(Vector3(showcase_hero.position.x, showcase_partner.position.y, showcase_hero.position.z), Vector3.UP)

				var jact := str(jcmd.get("action", "guard"))
				var jik := str(jcmd.get("ik_mode", "none"))
				if jik == "parry":
					var ik_arr: Variant = jcmd.get("ik_target", [])
					var ik_pt: Vector3 = showcase_hero.get_blade_tip_global_position()
					if typeof(ik_arr) == TYPE_ARRAY and ik_arr.size() >= 3:
						ik_pt = Vector3(float(ik_arr[0]), float(ik_arr[1]), float(ik_arr[2]))
					showcase_partner.set_ik_target(ik_pt, "parry")
				elif jik == "force":
					var ik_arr2: Variant = jcmd.get("ik_target", [])
					if typeof(ik_arr2) == TYPE_ARRAY and ik_arr2.size() >= 3:
						showcase_partner.set_ik_target(Vector3(float(ik_arr2[0]), float(ik_arr2[1]), float(ik_arr2[2])), "force")
				else:
					showcase_partner.clear_ik_target()
				if jact == "slash_diag_120" and jepa_attack_cooldown <= 0.0:
					jepa_attack_cooldown = 2.4
					showcase_partner.set_action("slash_diag_120", true)
					if showcase_partner.position.distance_to(showcase_hero.position) < 2.75:
						hero1_hp = maxi(0, hero1_hp - 5)
						showcase_hero.apply_jolt_impulse((showcase_hero.position - showcase_partner.position).normalized() * 1.4)
						_update_arena_hud()
				elif jact != "slash_diag_120":
					showcase_partner.set_action(jact)
			else:
				showcase_partner.clear_ik_target()
				showcase_partner.look_at(Vector3(showcase_hero.position.x, showcase_partner.position.y, showcase_hero.position.z), Vector3.UP)

	var desired := showcase_hero.position + Vector3(0.0, 3.8, 7.6).rotated(Vector3.UP, cam_yaw)
	camera.position = camera.position.lerp(desired, clampf(delta * 6.0, 0.0, 1.0))
	camera.look_at(showcase_hero.position + Vector3(0.0, 1.4, 0.0), Vector3.UP)
