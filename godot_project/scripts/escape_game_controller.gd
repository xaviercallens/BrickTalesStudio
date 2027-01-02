extends Node3D

## BrickTales Escape Game Coopératif (v2.0.0) — 11 Missions Thématiques !
## - Choisis ta mission Escape Game parmi les 11 thèmes (Agent Secret, Galaxie Prisonnier,
##   Pirates Coffre, Ingénieurs Fusée, Cubique, Super-Héros, Super Génial, Château, Jungle, Polaire, Turbo).
## - Choisis tes 2 personnages parmi les 100 héros LEGO !
## - Tu commandes le Héros actif pendant que ton Compagnon te suit automatiquement :
##     * Tab (ou Y manette)  : Changer instantanément de héros contrôlé (Héros 1 <-> Héros 2)
##     * C (ou B manette)    : Ordre Compagnon « SUIS-MOI » <-> « RESTE ICI ! » (pour les dalles coop !)
##     * E (ou LB manette)   : Interagir / Pouvoir de la Force
##     * I                   : Demander un indice vocal en français HD !
##     * 2e manette USB      : Co-op 2 joueurs instantané !

const BrickCharScript := preload("res://scripts/brick_character.gd")
const SceneBuilderScript := preload("res://scripts/scene_builder_10.gd")
const EscapeEngineScript := preload("res://scripts/escape_room_engine.gd")
const VoiceClientScript := preload("res://scripts/voice_client.gd")
const ForceThrowableScript := preload("res://artifacts/props/force_throwable.gd")
const JepaClientScript := preload("res://scripts/jepa_npc_client.gd")

@onready var camera: Camera3D = $MainCamera
@onready var world_env: WorldEnvironment = $WorldEnvironment

var scene_builder: SceneBuilderScript
var escape_engine: EscapeEngineScript
var voice_client: VoiceClientScript
var cosmos_client: JepaClientScript

var all_missions: Array = []
var all_characters: Array = []
var char_by_id: Dictionary = {}

var selected_mission_idx: int = 0
var hero1_idx: int = 0
var hero2_idx: int = 1

var hero1: BrickCharScript
var hero2: BrickCharScript
var active_slot: int = 1 # 1 = hero1 contrôlé, 2 = hero2 contrôlé
var companion_hold: bool = false # false = SUIT LE LEADER, true = RESTE SUR PLACE (dalle coop !)

var in_play_mode: bool = false
var jumps_left: int = 2
var jump_held: bool = false
var attack_timer: float = 0.0
var flip_timer: float = 0.0
var cam_yaw: float = 0.0
var held_object: ForceThrowableScript = null
var force_held: bool = false
var tab_joy_held: bool = false
var hold_joy_held: bool = false
var preview_angle: float = 0.0

# UI Lobby (sélection mission + 2 héros)
var lobby_root: Control
var lobby_title: Label
var lobby_brief: Label
var lobby_steps_lbl: Label
var lobby_h1_lbl: Label
var lobby_h2_lbl: Label

# UI Jeu Escape Game
var play_hud_root: Control
var hud_top_title: Label
var hud_timer_lbl: Label
var hud_steps_lbl: Label
var hud_companion_lbl: Label
var hud_hint_lbl: Label
var victory_panel: PanelContainer
var victory_lbl: Label


func _ready() -> void:
	_load_data()

	scene_builder = SceneBuilderScript.new()
	scene_builder.name = "SceneBuilder10"
	add_child(scene_builder)

	escape_engine = EscapeEngineScript.new()
	escape_engine.name = "EscapeRoomEngine"
	escape_engine.step_completed.connect(_on_step_completed)
	escape_engine.code_feedback.connect(_on_code_feedback)
	escape_engine.key_collected.connect(_on_key_collected)
	escape_engine.mission_won.connect(_on_mission_won)
	escape_engine.mission_failed.connect(_on_mission_failed)
	add_child(escape_engine)

	voice_client = VoiceClientScript.new()
	voice_client.name = "VoiceClient"
	add_child(voice_client)

	cosmos_client = JepaClientScript.new()
	cosmos_client.name = "CosmosEdgeClient"
	add_child(cosmos_client)

	_build_ui()
	_select_mission(0)

	for arg in OS.get_cmdline_user_args():
		if arg == "--snap-escape-agent":
			call_deferred("_capture_escape_qa_snap", 0, "escape_agent_secret_laser.jpg", false)
		elif arg == "--snap-escape-starwars":
			call_deferred("_capture_escape_qa_snap", 1, "escape_galaxie_prisonnier.jpg", true)
		elif arg == "--snap-escape-pirates":
			call_deferred("_capture_escape_qa_snap", 2, "escape_pirates_coffre.jpg", true)


func _load_data() -> void:
	var pdir := ProjectSettings.globalize_path("res://")
	var mp := pdir.path_join("../story_engine/catalog/escape_missions_11.json")
	var cp := pdir.path_join("../story_engine/catalog/characters_100.json")

	if FileAccess.file_exists(mp):
		var pm: Variant = JSON.parse_string(FileAccess.get_file_as_string(mp))
		if typeof(pm) == TYPE_DICTIONARY:
			all_missions = pm.get("missions", [])
	if FileAccess.file_exists(cp):
		var pc: Variant = JSON.parse_string(FileAccess.get_file_as_string(cp))
		if typeof(pc) == TYPE_DICTIONARY:
			all_characters = pc.get("characters", [])
			for i in range(all_characters.size()):
				var c: Dictionary = all_characters[i]
				char_by_id[str(c.get("id", ""))] = i


func _make_style(bg: Color, border: Color, bw: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = bw
	sb.border_width_right = bw
	sb.border_width_top = bw
	sb.border_width_bottom = bw
	sb.corner_radius_top_left = 10
	sb.corner_radius_top_right = 10
	sb.corner_radius_bottom_left = 10
	sb.corner_radius_bottom_right = 10
	sb.content_margin_left = 12
	sb.content_margin_right = 12
	sb.content_margin_top = 8
	sb.content_margin_bottom = 8
	return sb


func _build_ui() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)

	# ══ 1. LOBBY DE SÉLECTION (11 ESCAPE GAMES + 2 HÉROS AU CHOIX) ═══════════
	lobby_root = Control.new()
	lobby_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	canvas.add_child(lobby_root)

	var ltop := PanelContainer.new()
	ltop.anchor_left = 0.02
	ltop.anchor_right = 0.98
	ltop.offset_top = 10
	ltop.offset_bottom = 114
	ltop.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.09, 0.16, 0.92), Color("#FF3B5C"), 2))
	lobby_root.add_child(ltop)

	var ltv := VBoxContainer.new()
	ltv.add_theme_constant_override("separation", 6)
	ltop.add_child(ltv)

	var lrow1 := HBoxContainer.new()
	lrow1.add_theme_constant_override("separation", 10)
	ltv.add_child(lrow1)

	var prev_m := Button.new()
	prev_m.text = "◀ Mission"
	prev_m.pressed.connect(func() -> void: _select_mission(selected_mission_idx - 1))
	lrow1.add_child(prev_m)

	lobby_title = Label.new()
	lobby_title.text = "ESCAPE GAME 1/11"
	lobby_title.add_theme_font_size_override("font_size", 21)
	lobby_title.modulate = Color("#FDE047")
	lobby_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lobby_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lrow1.add_child(lobby_title)

	var next_m := Button.new()
	next_m.text = "Mission ▶"
	next_m.pressed.connect(func() -> void: _select_mission(selected_mission_idx + 1))
	lrow1.add_child(next_m)

	var gal_btn := Button.new()
	gal_btn.text = "Galerie"
	gal_btn.pressed.connect(func() -> void: get_tree().change_scene_to_file("res://scenes/StudioGallery.tscn"))
	lrow1.add_child(gal_btn)

	lobby_brief = Label.new()
	lobby_brief.add_theme_font_size_override("font_size", 15)
	lobby_brief.modulate = Color("#E2E8F0")
	lobby_brief.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lobby_brief.clip_text = true
	ltv.add_child(lobby_brief)

	# Bandeau bas du Lobby : choix des 2 personnages + Lancer Escape Game !
	var lbot := PanelContainer.new()
	lbot.anchor_left = 0.02
	lbot.anchor_right = 0.98
	lbot.anchor_top = 1.0
	lbot.anchor_bottom = 1.0
	lbot.offset_top = -158
	lbot.offset_bottom = -12
	lbot.add_theme_stylebox_override("panel", _make_style(Color(0.05, 0.08, 0.14, 0.93), Color("#38BDF8"), 2))
	lobby_root.add_child(lbot)

	var lbv := VBoxContainer.new()
	lbv.add_theme_constant_override("separation", 8)
	lbot.add_child(lbv)

	lobby_steps_lbl = Label.new()
	lobby_steps_lbl.add_theme_font_size_override("font_size", 14)
	lobby_steps_lbl.modulate = Color("#BAE6FD")
	lobby_steps_lbl.clip_text = true
	lbv.add_child(lobby_steps_lbl)

	var pick_row := HBoxContainer.new()
	pick_row.add_theme_constant_override("separation", 10)
	lbv.add_child(pick_row)

	# Sélecteur Héros 1 (Commandé)
	var h1_prev := Button.new()
	h1_prev.text = "◀"
	h1_prev.pressed.connect(func() -> void: _step_hero(1, -1))
	pick_row.add_child(h1_prev)

	lobby_h1_lbl = Label.new()
	lobby_h1_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lobby_h1_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lobby_h1_lbl.add_theme_font_size_override("font_size", 15)
	lobby_h1_lbl.modulate = Color("#60A5FA")
	pick_row.add_child(lobby_h1_lbl)

	var h1_next := Button.new()
	h1_next.text = "▶"
	h1_next.pressed.connect(func() -> void: _step_hero(1, 1))
	pick_row.add_child(h1_next)

	# Sélecteur Héros 2 (Compagnon qui suit)
	var h2_prev := Button.new()
	h2_prev.text = "◀"
	h2_prev.pressed.connect(func() -> void: _step_hero(2, -1))
	pick_row.add_child(h2_prev)

	lobby_h2_lbl = Label.new()
	lobby_h2_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lobby_h2_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	lobby_h2_lbl.add_theme_font_size_override("font_size", 15)
	lobby_h2_lbl.modulate = Color("#F472B6")
	pick_row.add_child(lobby_h2_lbl)

	var h2_next := Button.new()
	h2_next.text = "▶"
	h2_next.pressed.connect(func() -> void: _step_hero(2, 1))
	pick_row.add_child(h2_next)

	var start_btn := Button.new()
	start_btn.text = "LANCER L'ESCAPE GAME ! (Entrée)"
	start_btn.custom_minimum_size = Vector2(280, 46)
	start_btn.add_theme_font_size_override("font_size", 16)
	start_btn.add_theme_stylebox_override("normal", _make_style(Color("#15803D"), Color("#86EFAC"), 2))
	start_btn.pressed.connect(_start_escape_play)
	pick_row.add_child(start_btn)

	# ══ 2. HUD EN COURS D'ESCAPE GAME ════════════════════════════════════════
	play_hud_root = Control.new()
	play_hud_root.set_anchors_preset(Control.PRESET_FULL_RECT)
	play_hud_root.visible = false
	canvas.add_child(play_hud_root)

	var ptop := PanelContainer.new()
	ptop.anchor_left = 0.015
	ptop.anchor_right = 0.985
	ptop.offset_top = 10
	ptop.offset_bottom = 96
	ptop.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.09, 0.16, 0.90), Color("#4ADE80"), 2))
	play_hud_root.add_child(ptop)

	var pv := VBoxContainer.new()
	pv.add_theme_constant_override("separation", 4)
	ptop.add_child(pv)

	var prow1 := HBoxContainer.new()
	prow1.add_theme_constant_override("separation", 10)
	pv.add_child(prow1)

	hud_top_title = Label.new()
	hud_top_title.add_theme_font_size_override("font_size", 17)
	hud_top_title.modulate = Color("#FDE047")
	hud_top_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud_top_title.clip_text = true
	prow1.add_child(hud_top_title)

	hud_timer_lbl = Label.new()
	hud_timer_lbl.add_theme_font_size_override("font_size", 18)
	hud_timer_lbl.modulate = Color("#FCA5A5")
	prow1.add_child(hud_timer_lbl)

	hud_companion_lbl = Label.new()
	hud_companion_lbl.add_theme_font_size_override("font_size", 15)
	hud_companion_lbl.modulate = Color("#86EFAC")
	prow1.add_child(hud_companion_lbl)

	var hint_btn := Button.new()
	hint_btn.text = "Indice (I)"
	hint_btn.pressed.connect(_speak_hint)
	prow1.add_child(hint_btn)

	var back_btn := Button.new()
	back_btn.text = "Missions (Échap)"
	back_btn.pressed.connect(_exit_escape_play)
	prow1.add_child(back_btn)

	hud_steps_lbl = Label.new()
	hud_steps_lbl.add_theme_font_size_override("font_size", 14)
	hud_steps_lbl.modulate = Color("#E2E8F0")
	hud_steps_lbl.clip_text = true
	pv.add_child(hud_steps_lbl)

	# Bandeau bas : Indice actif + commandes coop
	var pbot := PanelContainer.new()
	pbot.anchor_left = 0.015
	pbot.anchor_right = 0.985
	pbot.anchor_top = 1.0
	pbot.anchor_bottom = 1.0
	pbot.offset_top = -62
	pbot.offset_bottom = -10
	pbot.add_theme_stylebox_override("panel", _make_style(Color(0.05, 0.08, 0.14, 0.88), Color("#38BDF8"), 2))
	play_hud_root.add_child(pbot)

	hud_hint_lbl = Label.new()
	hud_hint_lbl.add_theme_font_size_override("font_size", 15)
	hud_hint_lbl.modulate = Color("#BAE6FD")
	hud_hint_lbl.clip_text = true
	pbot.add_child(hud_hint_lbl)

	# Panneau Victoire / Fin
	victory_panel = PanelContainer.new()
	victory_panel.anchor_left = 0.18
	victory_panel.anchor_right = 0.82
	victory_panel.anchor_top = 0.32
	victory_panel.anchor_bottom = 0.68
	victory_panel.visible = false
	victory_panel.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.14, 0.10, 0.96), Color("#4ADE80"), 3))
	play_hud_root.add_child(victory_panel)

	var vv := VBoxContainer.new()
	vv.alignment = BoxContainer.ALIGNMENT_CENTER
	vv.add_theme_constant_override("separation", 14)
	victory_panel.add_child(vv)

	victory_lbl = Label.new()
	victory_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	victory_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	victory_lbl.add_theme_font_size_override("font_size", 24)
	victory_lbl.modulate = Color("#FDE047")
	vv.add_child(victory_lbl)

	var vrow := HBoxContainer.new()
	vrow.alignment = BoxContainer.ALIGNMENT_CENTER
	vrow.add_theme_constant_override("separation", 14)
	vv.add_child(vrow)

	var retry_b := Button.new()
	retry_b.text = "Rejouer (R)"
	retry_b.pressed.connect(func() -> void: _start_escape_play())
	vrow.add_child(retry_b)

	var next_b := Button.new()
	next_b.text = "Escape Game Suivant ▶"
	next_b.add_theme_stylebox_override("normal", _make_style(Color("#15803D"), Color("#86EFAC"), 2))
	next_b.pressed.connect(func() -> void:
		_select_mission(selected_mission_idx + 1)
		_start_escape_play()
	)
	vrow.add_child(next_b)


func _select_mission(idx: int) -> void:
	if all_missions.is_empty():
		return
	selected_mission_idx = posmod(idx, all_missions.size())
	var m: Dictionary = all_missions[selected_mission_idx]

	hero1_idx = int(char_by_id.get(str(m.get("default_hero1", "leo")), 0))
	hero2_idx = int(char_by_id.get(str(m.get("default_hero2", "zara")), 1))

	scene_builder.build_scene(str(m.get("scene_id", "qg_agent_secret")), world_env)
	escape_engine.build_mission(m)
	_spawn_duo()
	_refresh_lobby_labels()


func _step_hero(slot: int, delta_i: int) -> void:
	if all_characters.is_empty():
		return
	if slot == 1:
		hero1_idx = posmod(hero1_idx + delta_i, all_characters.size())
	else:
		hero2_idx = posmod(hero2_idx + delta_i, all_characters.size())
	_spawn_duo()
	_refresh_lobby_labels()


func _spawn_duo() -> void:
	if is_instance_valid(hero1): hero1.queue_free()
	if is_instance_valid(hero2): hero2.queue_free()
	if all_characters.is_empty():
		return

	var c1: Dictionary = all_characters[hero1_idx]
	var c2: Dictionary = all_characters[hero2_idx]

	hero1 = BrickCharScript.new()
	hero1.name = "EscapeHero1"
	hero1.setup(c1)
	hero1.set_saber_ignited(str(c1.get("weapon", "saber")) == "saber")
	hero1.position = Vector3(-2.1, 0.25, 4.2)
	hero1.rotation.y = 0.0
	add_child(hero1)

	hero2 = BrickCharScript.new()
	hero2.name = "EscapeHero2"
	hero2.setup(c2)
	hero2.set_saber_ignited(str(c2.get("weapon", "saber")) == "saber")
	hero2.position = Vector3(2.1, 0.25, 4.2)
	hero2.rotation.y = 0.0
	add_child(hero2)


func _refresh_lobby_labels() -> void:
	if all_missions.is_empty():
		return
	var m: Dictionary = all_missions[selected_mission_idx]
	var chrono_txt := (" | CHRONO %ds !" % int(m.get("time_limit_sec", 180))) if bool(m.get("has_countdown", false)) else ""
	lobby_title.text = "ESCAPE GAME %d/%d — [%s] %s%s" % [
		selected_mission_idx + 1, all_missions.size(),
		str(m.get("theme_label", "")), str(m.get("title", "")), chrono_txt
	]
	lobby_brief.text = str(m.get("briefing", ""))
	lobby_steps_lbl.text = "Énigmes :  1) %s   |   2) %s   |   3) %s" % [
		str(m.get("step1_label", "")), str(m.get("step2_label", "")), str(m.get("step3_label", ""))
	]
	var n1 := str(all_characters[hero1_idx].get("name", "Héros 1")) if all_characters.size() > 0 else "Héros 1"
	var n2 := str(all_characters[hero2_idx].get("name", "Héros 2")) if all_characters.size() > 0 else "Héros 2"
	lobby_h1_lbl.text = "Héros 1 (Commandé) : " + n1
	lobby_h2_lbl.text = "Héros 2 (Suit) : " + n2


func _start_escape_play() -> void:
	if all_missions.is_empty():
		return
	in_play_mode = true
	active_slot = 1
	companion_hold = false
	held_object = null
	cam_yaw = 0.0
	lobby_root.visible = false
	play_hud_root.visible = true
	victory_panel.visible = false

	var m: Dictionary = all_missions[selected_mission_idx]
	escape_engine.build_mission(m)
	_spawn_duo()
	_refresh_play_hud()
	hud_hint_lbl.text = "Tab: Changer Héros | C: Compagnon Suis/Reste | ZQSD/Stick: Bouger | E: Interagir/Force | I: Indice Vocal"
	if voice_client:
		voice_client.speak_live("leo", str(m.get("briefing", "")))


func _exit_escape_play() -> void:
	in_play_mode = false
	lobby_root.visible = true
	play_hud_root.visible = false
	victory_panel.visible = false
	_spawn_duo()


func _refresh_play_hud() -> void:
	if all_missions.is_empty():
		return
	var m: Dictionary = all_missions[selected_mission_idx]
	var active_name := str(all_characters[hero1_idx if active_slot == 1 else hero2_idx].get("name", "Héros")).get_slice(" ", 0)
	hud_top_title.text = "[%s] %s — Actif: %s" % [str(m.get("theme_label", "")), str(m.get("title", "")), active_name]

	if escape_engine.has_countdown:
		var secs := int(ceil(escape_engine.time_remaining))
		hud_timer_lbl.text = "⏱ %02d:%02d" % [secs / 60, secs % 60]
		hud_timer_lbl.modulate = Color("#FF3B5C") if secs < 40 else Color("#FDE047")
	else:
		hud_timer_lbl.text = "MODE LIBRE"
		hud_timer_lbl.modulate = Color("#86EFAC")

	hud_companion_lbl.text = "Compagnon: RESTE (C)" if companion_hold else "Compagnon: SUIT (C)"
	hud_companion_lbl.modulate = Color("#FDBA74") if companion_hold else Color("#86EFAC")

	var s1 := "[✓]" if escape_engine.step1_done else "[ ]"
	var s2 := "[✓]" if escape_engine.step2_done else "[ ]"
	var s3 := "[✓]" if escape_engine.mission_finished else ("[🔑]" if escape_engine.has_key else "[ ]")
	hud_steps_lbl.text = "%s %s   |   %s %s   |   %s %s" % [
		s1, str(m.get("step1_label", "")),
		s2, str(m.get("step2_label", "")),
		s3, str(m.get("step3_label", "")),
	]


func _speak_hint() -> void:
	if all_missions.is_empty():
		return
	var m: Dictionary = all_missions[selected_mission_idx]
	var txt := str(m.get("hint_voice", ""))
	hud_hint_lbl.text = "Indice : " + txt
	if voice_client:
		voice_client.speak_live("zara", txt)


func _on_step_completed(step_num: int, msg: String) -> void:
	hud_hint_lbl.text = "ÉTAPE %d RÉSOLUE ! %s" % [step_num, msg]
	_refresh_play_hud()
	if voice_client:
		voice_client.speak_live("leo", msg)


func _on_code_feedback(_ok: bool, msg: String) -> void:
	hud_hint_lbl.text = msg


func _on_key_collected(kname: String) -> void:
	hud_hint_lbl.text = "Tu as trouvé : %s ! Apporte-la à l'objectif final au fond de la salle !" % kname
	_refresh_play_hud()
	if voice_client:
		voice_client.speak_live("leo", "Super ! J'ai trouvé " + kname + " ! Direction l'objectif final !")


func _on_mission_won(msg: String) -> void:
	_refresh_play_hud()
	victory_panel.visible = true
	victory_lbl.text = "🎉 ESCAPE GAME RÉUSSI ! 🎉\n" + msg
	if is_instance_valid(hero1): hero1.set_action("super_genial_dance", true)
	if is_instance_valid(hero2): hero2.set_action("cheer", true)
	if voice_client:
		voice_client.speak_live("brik2", msg)


func _on_mission_failed(msg: String) -> void:
	_refresh_play_hud()
	victory_panel.visible = true
	victory_lbl.text = msg


func _capture_escape_qa_snap(mission_idx: int, out_filename: String, in_play: bool) -> void:
	_select_mission(mission_idx)
	if in_play:
		_start_escape_play()
		# Place le compagnon sur la dalle 1 (BLEU) et le héros actif sur la dalle 2 (OR) pour illustrer la coop !
		if is_instance_valid(hero2):
			hero2.position = escape_engine.plate_a_pos + Vector3(0.0, 0.1, 0.0)
			companion_hold = true
		if is_instance_valid(hero1):
			if mission_idx == 2:
				# Pirates : montre Step 1 résolu (lasers coupés + bornes BLEU/VERT/JAUNE actives) !
				hero1.position = escape_engine.plate_b_pos + Vector3(0.0, 0.1, 0.0)
			else:
				# Galaxie : montre Compagnon en attente sur Dalle 1 + Héros actif allant sur Dalle 2 devant les lasers rouges !
				hero1.position = Vector3(1.2, 0.25, 2.2)
			hero1.rotation.y = deg_to_rad(-12.0)
		_refresh_play_hud()
	for _i in range(22):
		await get_tree().physics_frame
	for _i in range(8):
		await get_tree().process_frame
	var out_dir := ProjectSettings.globalize_path("res://").path_join("../docs/images")
	DirAccess.make_dir_recursive_absolute(out_dir)
	var img := get_viewport().get_texture().get_image()
	img.save_jpg(out_dir.path_join(out_filename), 0.90)
	print("[ESCAPE-QA] Saved ", out_filename)
	get_tree().quit(0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if not in_play_mode:
			match event.keycode:
				KEY_LEFT: _select_mission(selected_mission_idx - 1)
				KEY_RIGHT: _select_mission(selected_mission_idx + 1)
				KEY_ENTER, KEY_KP_ENTER: _start_escape_play()
				KEY_ESCAPE: get_tree().change_scene_to_file("res://scenes/StudioGallery.tscn")
			return
		match event.keycode:
			KEY_ESCAPE:
				_exit_escape_play()
			KEY_TAB:
				active_slot = 2 if active_slot == 1 else 1
				_refresh_play_hud()
			KEY_C:
				companion_hold = not companion_hold
				hud_hint_lbl.text = "Compagnon : « Compris, je reste sur cette dalle ! »" if companion_hold else "Compagnon : « C'est parti, je te suis ! »"
				_refresh_play_hud()
			KEY_I:
				_speak_hint()
			KEY_R:
				_start_escape_play()


func _process(delta: float) -> void:
	scene_builder.step_animation(delta)
	if is_instance_valid(hero1): hero1.update_animation(delta)
	if is_instance_valid(hero2): hero2.update_animation(delta)

	if not in_play_mode:
		preview_angle += delta * 0.35
		escape_engine.step_escape(delta, null, null, false)
		var cam_p := Vector3(sin(preview_angle) * 4.5, 5.4, 11.4)
		camera.position = camera.position.lerp(cam_p, clampf(delta * 3.5, 0.0, 1.0))
		camera.look_at(Vector3(0.0, 1.6, -3.5), Vector3.UP)
	else:
		if escape_engine.has_countdown and not escape_engine.mission_finished:
			_refresh_play_hud()


func _physics_process(delta: float) -> void:
	if not in_play_mode or not is_instance_valid(hero1) or not is_instance_valid(hero2):
		return

	# Raccourcis Manette USB pour Switch Héros (Y) et Ordre Compagnon (B)
	var ty := Input.is_joy_button_pressed(0, JOY_BUTTON_Y)
	if ty and not tab_joy_held:
		active_slot = 2 if active_slot == 1 else 1
		_refresh_play_hud()
	tab_joy_held = ty

	var tb := Input.is_joy_button_pressed(0, JOY_BUTTON_B)
	if tb and not hold_joy_held:
		companion_hold = not companion_hold
		_refresh_play_hud()
	hold_joy_held = tb

	var leader: BrickCharScript = hero1 if active_slot == 1 else hero2
	var companion: BrickCharScript = hero2 if active_slot == 1 else hero1

	# 1. Contrôle du Héros actif (Clavier ou Manette 1)
	var mx := Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
	var mz := Input.get_joy_axis(0, JOY_AXIS_LEFT_Y)
	if absf(mx) < 0.18: mx = 0.0
	if absf(mz) < 0.18: mz = 0.0
	if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_Q) or Input.is_key_pressed(KEY_LEFT): mx -= 1.0
	if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): mx += 1.0
	if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_Z) or Input.is_key_pressed(KEY_UP): mz -= 1.0
	if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): mz += 1.0

	var look_x := Input.get_joy_axis(0, JOY_AXIS_RIGHT_X)
	if absf(look_x) > 0.2:
		cam_yaw -= look_x * delta * 2.2

	var mv := Vector3(mx, 0.0, mz).rotated(Vector3.UP, cam_yaw)
	if mv.length() > 1.0: mv = mv.normalized()

	leader.floor_max_angle = deg_to_rad(52.0)
	leader.velocity.x = lerpf(leader.velocity.x, mv.x * 8.2, clampf(delta * 14.0, 0.0, 1.0))
	leader.velocity.z = lerpf(leader.velocity.z, mv.z * 8.2, clampf(delta * 14.0, 0.0, 1.0))
	if leader.is_on_floor():
		jumps_left = 2
	var jnow := Input.is_key_pressed(KEY_SPACE) or Input.is_joy_button_pressed(0, JOY_BUTTON_A)
	if jnow and not jump_held and jumps_left > 0:
		leader.velocity.y = 11.0 if jumps_left == 2 else 10.2
		if jumps_left == 1: flip_timer = 0.52
		jumps_left -= 1
	jump_held = jnow
	if not leader.is_on_floor():
		leader.velocity.y -= 21.0 * delta
	leader.move_and_slide()
	leader.position.x = clampf(leader.position.x, -24.0, 24.0)
	leader.position.z = clampf(leader.position.z, -20.0, 20.0)
	if mv.length() > 0.12:
		leader.rotation.y = lerp_angle(leader.rotation.y, atan2(-mv.x, -mv.z), clampf(delta * 10.0, 0.0, 1.0))

	var interact_now := Input.is_key_pressed(KEY_E) or Input.is_joy_button_pressed(0, JOY_BUTTON_LEFT_SHOULDER)
	if (Input.is_key_pressed(KEY_F) or Input.is_joy_button_pressed(0, JOY_BUTTON_X)) and attack_timer <= 0.0:
		attack_timer = 0.72
		leader.set_action("slash_diag_120", true)
	if interact_now and not force_held:
		_trigger_leader_force(leader)
	force_held = interact_now

	attack_timer = maxf(0.0, attack_timer - delta)
	flip_timer = maxf(0.0, flip_timer - delta)
	if not escape_engine.mission_finished:
		if attack_timer <= 0.0:
			if flip_timer > 0.0: leader.set_action("jump_flip")
			elif mv.length() > 0.15: leader.set_action("run")
			else: leader.set_action("guard")

	# 2. Compagnon intelligent qui SUIT le leader (ou Co-op 2e manette USB, ou RESTE sur une dalle !)
	var p2_x := Input.get_joy_axis(1, JOY_AXIS_LEFT_X)
	var p2_z := Input.get_joy_axis(1, JOY_AXIS_LEFT_Y)
	companion.floor_max_angle = deg_to_rad(52.0)
	if absf(p2_x) > 0.22 or absf(p2_z) > 0.22:
		var p2_mv := Vector3(p2_x, 0.0, p2_z).normalized()
		companion.velocity.x = lerpf(companion.velocity.x, p2_mv.x * 8.0, clampf(delta * 12.0, 0.0, 1.0))
		companion.velocity.z = lerpf(companion.velocity.z, p2_mv.z * 8.0, clampf(delta * 12.0, 0.0, 1.0))
		companion.rotation.y = lerp_angle(companion.rotation.y, atan2(-p2_mv.x, -p2_mv.z), clampf(delta * 10.0, 0.0, 1.0))
		companion.set_action("run")
	elif not companion_hold:
		# Suit le leader via Cosmos 3 Edge (`escape_coop`) en évitant la barrière laser active !
		var to_leader := Vector3(leader.position.x - companion.position.x, 0.0, leader.position.z - companion.position.z)
		var dist := to_leader.length()
		if cosmos_client and cosmos_client.ws_connected and dist > 2.4:
			var lz := escape_engine.laser_z if not escape_engine.step1_done else 9999.0
			var ccmd := cosmos_client.step_agent(delta, companion, leader, leader.current_action, "escape_coop", [], [], lz)
			var cvx := float(ccmd.get("vx", 0.0))
			var cvz := float(ccmd.get("vz", 0.0))
			companion.velocity.x = lerpf(companion.velocity.x, cvx, clampf(delta * 10.0, 0.0, 1.0))
			companion.velocity.z = lerpf(companion.velocity.z, cvz, clampf(delta * 10.0, 0.0, 1.0))
			if bool(ccmd.get("jump", false)) and companion.is_on_floor():
				companion.velocity.y = 10.2
			if Vector2(cvx, cvz).length() > 0.35:
				companion.rotation.y = lerp_angle(companion.rotation.y, atan2(-cvx, -cvz), clampf(delta * 9.0, 0.0, 1.0))
			if not escape_engine.mission_finished:
				companion.set_action("run" if Vector2(cvx, cvz).length() > 0.9 else "idle")
		elif dist > 2.4:
			var dir := to_leader / dist
			var spd := clampf((dist - 1.8) * 3.8, 2.0, 7.6)
			companion.velocity.x = lerpf(companion.velocity.x, dir.x * spd, clampf(delta * 10.0, 0.0, 1.0))
			companion.velocity.z = lerpf(companion.velocity.z, dir.z * spd, clampf(delta * 10.0, 0.0, 1.0))
			companion.rotation.y = lerp_angle(companion.rotation.y, atan2(-dir.x, -dir.z), clampf(delta * 9.0, 0.0, 1.0))
			if not escape_engine.mission_finished:
				companion.set_action("run")
		else:
			companion.velocity.x = lerpf(companion.velocity.x, 0.0, clampf(delta * 10.0, 0.0, 1.0))
			companion.velocity.z = lerpf(companion.velocity.z, 0.0, clampf(delta * 10.0, 0.0, 1.0))
			if not escape_engine.mission_finished:
				companion.set_action("idle")
	else:
		companion.velocity.x = lerpf(companion.velocity.x, 0.0, clampf(delta * 12.0, 0.0, 1.0))
		companion.velocity.z = lerpf(companion.velocity.z, 0.0, clampf(delta * 12.0, 0.0, 1.0))
		if not escape_engine.mission_finished:
			companion.set_action("hero_super_pose")

	if not companion.is_on_floor():
		companion.velocity.y -= 21.0 * delta
	companion.move_and_slide()
	companion.position.x = clampf(companion.position.x, -24.0, 24.0)
	companion.position.z = clampf(companion.position.z, -20.0, 20.0)

	# 3. Mise à jour du moteur d'énigmes 3D
	escape_engine.step_escape(delta, hero1, hero2, interact_now, scene_builder.throwables)

	# 4. Caméra qui suit en douceur le héros actif + montre la salle Escape Game
	var desired := leader.position + Vector3(0.0, 4.8, 8.6).rotated(Vector3.UP, cam_yaw)
	camera.position = camera.position.lerp(desired, clampf(delta * 5.5, 0.0, 1.0))
	camera.look_at(leader.position + Vector3(0.0, 1.2, -1.6), Vector3.UP)


func _trigger_leader_force(leader: BrickCharScript) -> void:
	if is_instance_valid(held_object) and held_object.state == ForceThrowableScript.State.HELD:
		var tpos := leader.global_position + (-leader.global_transform.basis.z) * 6.0 + Vector3(0.0, 0.6, 0.0)
		held_object.force_throw_at(tpos, null, 11.0)
		leader.set_force_target(null)
		held_object = null
		return
	var cand := scene_builder.find_nearest_grabbable(leader.global_position, 9.0)
	if cand:
		cand.force_grab(leader, leader.saber_color)
		held_object = cand
		leader.set_force_target(cand)
