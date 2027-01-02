extends Node3D

## BrickTales Movie Maker — Studio de Court-Métrage Vocal & Export MP4 (Étape 6).
## Permet à un enfant de :
## 1) Dicter son histoire au micro (V) ou l'écrire -> génération automatique d'un storyboard
##    multi-plans utilisant les 100 personnages et 10 grandes scènes 3D LEGO.
## 2) Réorganiser les plans (◀ / ▶), changer de scène ou d'action, ajouter/supprimer un plan.
## 3) Prévisualiser le film en temps réel avec voix françaises HD et caméras cinéma.
## 4) Exporter directement un vrai fichier `.mp4` (H.264 + voix FR HD + musique douce) !

const BrickCharScript := preload("res://scripts/brick_character.gd")
const SceneBuilderScript := preload("res://scripts/scene_builder_10.gd")
const VoiceClientScript := preload("res://scripts/voice_client.gd")
const MicCmdScript := preload("res://scripts/mic_command_controller.gd")

const SERVER_BASE := "http://127.0.0.1:8745"
const CAMERA_PRESETS := ["wide_establishing", "action_orbit", "hero_closeup", "panoramic_finale"]
const ACTION_PRESETS := ["hero_super_pose", "slash_diag_120", "force_lift", "jump_flip", "super_genial_dance", "pirate_flourish", "engineer_build", "cheer"]

@onready var camera: Camera3D = $MainCamera
@onready var world_env: WorldEnvironment = $WorldEnvironment

var scene_builder: SceneBuilderScript
var voice_client: VoiceClientScript
var mic_controller: MicCmdScript
var movie_http: HTTPRequest
var export_http: HTTPRequest

var all_characters: Array = []
var char_by_id: Dictionary = {}
var all_scenes: Array = []
var scene_ids: Array[String] = []

var storyboard: Dictionary = {}
var shots: Array = []
var current_shot_idx: int = 0
var loaded_scene_id: String = ""

var actor1: BrickCharScript
var actor2: BrickCharScript

var is_playing: bool = false
var is_exporting: bool = false
var shot_elapsed: float = 0.0
var export_frame_idx: int = 0
var export_fps: int = 18
var export_frames_dir: String = ""

# UI Nodes
var prompt_input: LineEdit
var mic_btn: Button
var play_btn: Button
var export_btn: Button
var status_label: Label
var subtitle_speaker: Label
var subtitle_text: Label
var timeline_row: HBoxContainer
var timeline_buttons: Array[Button] = []


func _ready() -> void:
	_load_catalogs()

	scene_builder = SceneBuilderScript.new()
	scene_builder.name = "SceneBuilder10"
	add_child(scene_builder)

	voice_client = VoiceClientScript.new()
	voice_client.name = "VoiceClient"
	add_child(voice_client)

	mic_controller = MicCmdScript.new()
	mic_controller.name = "MicCommandController"
	mic_controller.listening_changed.connect(_on_mic_state)
	mic_controller.command_received.connect(_on_mic_dictated)
	mic_controller.command_error.connect(func(m: String) -> void: _set_status("Micro : " + m, Color("#FDBA74")))
	add_child(mic_controller)

	movie_http = HTTPRequest.new()
	movie_http.timeout = 45.0
	movie_http.request_completed.connect(_on_movie_created)
	add_child(movie_http)

	export_http = HTTPRequest.new()
	export_http.timeout = 90.0
	export_http.request_completed.connect(_on_mp4_exported)
	add_child(export_http)

	_build_ui()
	_load_default_storyboard()

	for arg in OS.get_cmdline_user_args():
		if arg == "--snap-moviemaker":
			call_deferred("_capture_moviemaker_qa_snap")
		elif arg.begins_with("--render-movie="):
			var json_p := arg.substr(15)
			call_deferred("_render_cli_movie", json_p)


func _load_catalogs() -> void:
	var pdir := ProjectSettings.globalize_path("res://")
	var cp := pdir.path_join("../story_engine/catalog/characters_100.json")
	var sp := pdir.path_join("../story_engine/catalog/scenes_10.json")
	if FileAccess.file_exists(cp):
		var pc: Variant = JSON.parse_string(FileAccess.get_file_as_string(cp))
		if typeof(pc) == TYPE_DICTIONARY:
			all_characters = pc.get("characters", [])
			for c in all_characters:
				char_by_id[str(c.get("id", ""))] = c
	if FileAccess.file_exists(sp):
		var ps: Variant = JSON.parse_string(FileAccess.get_file_as_string(sp))
		if typeof(ps) == TYPE_DICTIONARY:
			all_scenes = ps.get("scenes", [])
			for s in all_scenes:
				scene_ids.append(str(s.get("id", "galaxie_hangar")))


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
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb


func _build_ui() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)

	# ── Bandeau Supérieur : Dictée du film + Actions Studio ──────────────────
	var top := PanelContainer.new()
	top.anchor_left = 0.015
	top.anchor_right = 0.985
	top.offset_top = 10
	top.offset_bottom = 98
	top.add_theme_stylebox_override("panel", _make_style(Color(0.06, 0.09, 0.16, 0.92), Color("#F59E0B"), 2))
	canvas.add_child(top)

	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 6)
	top.add_child(tv)

	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 8)
	tv.add_child(row1)

	var title_lbl := Label.new()
	title_lbl.text = "BRICKTALES MOVIE MAKER"
	title_lbl.add_theme_font_size_override("font_size", 18)
	title_lbl.modulate = Color("#FBBF24")
	row1.add_child(title_lbl)

	mic_btn = Button.new()
	mic_btn.text = "Dicter (V)"
	mic_btn.add_theme_stylebox_override("normal", _make_style(Color("#0284C7"), Color("#7DD3FC"), 2))
	mic_btn.pressed.connect(func() -> void:
		if mic_controller:
			mic_controller.toggle_listening()
	)
	row1.add_child(mic_btn)

	prompt_input = LineEdit.new()
	prompt_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prompt_input.placeholder_text = "Décris ton court-métrage LEGO (ex: Un pirate et Léo trouvent un trésor puis dansent !)"
	prompt_input.text_submitted.connect(func(t: String) -> void: _request_ai_movie(t))
	row1.add_child(prompt_input)

	var gen_btn := Button.new()
	gen_btn.text = "Créer Film IA"
	gen_btn.add_theme_stylebox_override("normal", _make_style(Color("#7C3AED"), Color("#C4B5FD"), 2))
	gen_btn.pressed.connect(func() -> void: _request_ai_movie(prompt_input.text))
	row1.add_child(gen_btn)

	play_btn = Button.new()
	play_btn.text = "▶ Lire Film"
	play_btn.add_theme_stylebox_override("normal", _make_style(Color("#15803D"), Color("#86EFAC"), 2))
	play_btn.pressed.connect(_toggle_play_movie)
	row1.add_child(play_btn)

	export_btn = Button.new()
	export_btn.text = "Exporter MP4"
	export_btn.add_theme_stylebox_override("normal", _make_style(Color("#B91C1C"), Color("#FCA5A5"), 2))
	export_btn.pressed.connect(_start_mp4_export)
	row1.add_child(export_btn)

	var gal_btn := Button.new()
	gal_btn.text = "Galerie"
	gal_btn.pressed.connect(func() -> void: get_tree().change_scene_to_file("res://scenes/StudioGallery.tscn"))
	row1.add_child(gal_btn)

	status_label = Label.new()
	status_label.text = "Dicte ton histoire au micro (V) ou modifie les plans ci-dessous, puis clique sur Exporter MP4 !"
	status_label.add_theme_font_size_override("font_size", 14)
	status_label.modulate = Color("#BAE6FD")
	status_label.clip_text = true
	tv.add_child(status_label)

	# ── Bandeau Cinéma Sous-Titres + Timeline Storyboard en bas ──────────────
	var bottom := PanelContainer.new()
	bottom.anchor_left = 0.015
	bottom.anchor_right = 0.985
	bottom.anchor_top = 1.0
	bottom.anchor_bottom = 1.0
	bottom.offset_top = -188
	bottom.offset_bottom = -10
	bottom.add_theme_stylebox_override("panel", _make_style(Color(0.05, 0.08, 0.14, 0.92), Color("#38BDF8"), 2))
	canvas.add_child(bottom)

	var bv := VBoxContainer.new()
	bv.add_theme_constant_override("separation", 6)
	bottom.add_child(bv)

	var sub_row := HBoxContainer.new()
	sub_row.add_theme_constant_override("separation", 10)
	bv.add_child(sub_row)

	subtitle_speaker = Label.new()
	subtitle_speaker.text = "Léo :"
	subtitle_speaker.add_theme_font_size_override("font_size", 16)
	subtitle_speaker.modulate = Color("#FDE047")
	sub_row.add_child(subtitle_speaker)

	subtitle_text = Label.new()
	subtitle_text.text = "Prêt pour le tournage !"
	subtitle_text.add_theme_font_size_override("font_size", 16)
	subtitle_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	subtitle_text.clip_text = true
	sub_row.add_child(subtitle_text)

	# Outils de montage enfant : réorganiser / scène / action / ajouter / supprimer
	var edit_row := HBoxContainer.new()
	edit_row.add_theme_constant_override("separation", 8)
	bv.add_child(edit_row)

	_add_tool_btn(edit_row, "◀ Déplacer", func() -> void: _move_current_shot(-1))
	_add_tool_btn(edit_row, "Déplacer ▶", func() -> void: _move_current_shot(1))
	_add_tool_btn(edit_row, "Changer Scène", _cycle_shot_scene)
	_add_tool_btn(edit_row, "Changer Action", _cycle_shot_action)
	_add_tool_btn(edit_row, "Changer Caméra", _cycle_shot_camera)
	_add_tool_btn(edit_row, "+ Plan", _add_shot)
	_add_tool_btn(edit_row, "✕ Supprimer", _delete_current_shot)

	timeline_row = HBoxContainer.new()
	timeline_row.add_theme_constant_override("separation", 8)
	timeline_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bv.add_child(timeline_row)


func _add_tool_btn(parent: Node, txt: String, cb: Callable) -> void:
	var b := Button.new()
	b.text = txt
	b.add_theme_font_size_override("font_size", 13)
	b.pressed.connect(cb)
	parent.add_child(b)


func _set_status(txt: String, col: Color = Color("#BAE6FD")) -> void:
	if status_label:
		status_label.text = txt
		status_label.modulate = col


func _find_first_id_in_cat(cat_id: String, fallback_id: String) -> String:
	for c in all_characters:
		if str(c.get("category", "")) == cat_id:
			return str(c.get("id", fallback_id))
	return fallback_id


func _load_default_storyboard() -> void:
	var pirate_id := _find_first_id_in_cat("corsaires", "leo")
	var rigolo_id := _find_first_id_in_cat("rigolos", "zara")
	storyboard = {
		"slug": "aventure_galaxie_briques",
		"title": "L'Aventure de la Galaxie des Briques",
		"shots": [
			{
				"id": 1, "scene_id": "baie_corsaires", "scene_name": "Baie des Corsaires",
				"hero1_id": pirate_id, "hero2_id": "leo",
				"speaker_slot": "hero1", "speaker_name": "Capitaine Corsaire", "voice_role": "leo",
				"action_hero1": "pirate_flourish", "action_hero2": "hero_super_pose",
				"camera": "wide_establishing", "duration_sec": 3.2,
				"dialogue": "Ohé les amis ! Le grand coffre en briques d'or est caché sur cette île !", "audio_path": "",
			},
			{
				"id": 2, "scene_id": "galaxie_hangar", "scene_name": "Hangar Spatial",
				"hero1_id": "leo", "hero2_id": "zara",
				"speaker_slot": "hero2", "speaker_name": "Capitaine Zara", "voice_role": "zara",
				"action_hero1": "slash_diag_120", "action_hero2": "block",
				"camera": "action_orbit", "duration_sec": 3.2,
				"dialogue": "En garde ! Essayons un duel amical au sabre laser cent vingt degrés !", "audio_path": "",
			},
			{
				"id": 3, "scene_id": "royaume_cubique", "scene_name": "Royaume Cubique",
				"hero1_id": "leo", "hero2_id": "zara",
				"speaker_slot": "hero1", "speaker_name": "Léo le Chevalier", "voice_role": "leo",
				"action_hero1": "force_lift", "action_hero2": "jump_flip",
				"camera": "hero_closeup", "duration_sec": 3.2,
				"dialogue": "Avec le pouvoir de la Force, on soulève les blocs de diamant jusqu'au ciel !", "audio_path": "",
			},
			{
				"id": 4, "scene_id": "arc_en_ciel_rigolo", "scene_name": "Ville Super Génial",
				"hero1_id": rigolo_id, "hero2_id": "leo",
				"speaker_slot": "hero2", "speaker_name": "Toute l'Équipe", "voice_role": "brik2",
				"action_hero1": "super_genial_dance", "action_hero2": "cheer",
				"camera": "panoramic_finale", "duration_sec": 3.2,
				"dialogue": "Bravo ! Tout est super génial dans notre court-métrage BrickTales !", "audio_path": "",
			},
		],
	}
	shots = storyboard["shots"]
	_rebuild_timeline_ui()
	_apply_shot(0, false)


func _rebuild_timeline_ui() -> void:
	for c in timeline_row.get_children():
		c.queue_free()
	timeline_buttons.clear()

	for i in range(shots.size()):
		var s: Dictionary = shots[i]
		var btn := Button.new()
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.size_flags_vertical = Control.SIZE_EXPAND_FILL
		btn.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		btn.add_theme_font_size_override("font_size", 13)
		btn.text = "Plan %d · %s\n%s (%.1fs)" % [
			i + 1,
			str(s.get("scene_name", s.get("scene_id", ""))).left(18),
			str(s.get("action_hero1", "idle")),
			float(s.get("duration_sec", 3.0)),
		]
		var idx := i
		btn.pressed.connect(func() -> void:
			is_playing = false
			play_btn.text = "▶ Lire Film"
			_apply_shot(idx, true)
		)
		timeline_row.add_child(btn)
		timeline_buttons.append(btn)
	_highlight_timeline()


func _highlight_timeline() -> void:
	for i in range(timeline_buttons.size()):
		var is_cur := (i == current_shot_idx)
		var bg := Color("#1D4ED8") if is_cur else Color(0.11, 0.15, 0.24, 0.95)
		var bd := Color("#FBBF24") if is_cur else Color("#334155")
		timeline_buttons[i].add_theme_stylebox_override("normal", _make_style(bg, bd, 3 if is_cur else 1))


func _apply_shot(idx: int, speak: bool) -> void:
	if shots.is_empty():
		return
	current_shot_idx = clampi(idx, 0, shots.size() - 1)
	shot_elapsed = 0.0
	var s: Dictionary = shots[current_shot_idx]
	var sid := str(s.get("scene_id", "galaxie_hangar"))
	if sid != loaded_scene_id:
		loaded_scene_id = sid
		scene_builder.build_scene(sid, world_env)

	_spawn_shot_actors(str(s.get("hero1_id", "leo")), str(s.get("hero2_id", "zara")))
	if is_instance_valid(actor1):
		actor1.set_action(str(s.get("action_hero1", "hero_super_pose")), true)
	if is_instance_valid(actor2):
		actor2.set_action(str(s.get("action_hero2", "guard")), true)

	subtitle_speaker.text = "%s :" % str(s.get("speaker_name", "Héros"))
	subtitle_text.text = "« %s »" % str(s.get("dialogue", ""))
	_highlight_timeline()

	if speak and voice_client and not is_exporting:
		var ap := str(s.get("audio_path", ""))
		var role := str(s.get("voice_role", "leo"))
		if not ap.is_empty() and voice_client.play_audio_file(ap, role):
			return
		voice_client.speak_live(role, str(s.get("dialogue", "")))


func _spawn_shot_actors(id1: String, id2: String) -> void:
	if is_instance_valid(actor1): actor1.queue_free()
	if is_instance_valid(actor2): actor2.queue_free()

	var cfg1: Dictionary = char_by_id.get(id1, all_characters[0] if all_characters.size() > 0 else {})
	var cfg2: Dictionary = char_by_id.get(id2, all_characters[1] if all_characters.size() > 1 else cfg1)

	actor1 = BrickCharScript.new()
	actor1.name = "MovieActor1"
	actor1.setup(cfg1)
	actor1.set_saber_ignited(str(cfg1.get("weapon", "saber")) == "saber")
	actor1.position = Vector3(-1.45, 0.0, 0.6)
	actor1.rotation.y = deg_to_rad(145.0)
	add_child(actor1)

	actor2 = BrickCharScript.new()
	actor2.name = "MovieActor2"
	actor2.setup(cfg2)
	actor2.set_saber_ignited(str(cfg2.get("weapon", "saber")) == "saber")
	actor2.position = Vector3(1.55, 0.0, 0.4)
	actor2.rotation.y = deg_to_rad(-145.0)
	add_child(actor2)


func _move_current_shot(delta_i: int) -> void:
	var nxt := current_shot_idx + delta_i
	if nxt < 0 or nxt >= shots.size():
		return
	var tmp: Dictionary = shots[current_shot_idx]
	shots[current_shot_idx] = shots[nxt]
	shots[nxt] = tmp
	current_shot_idx = nxt
	_rebuild_timeline_ui()
	_apply_shot(current_shot_idx, false)


func _cycle_shot_scene() -> void:
	if shots.is_empty() or scene_ids.is_empty():
		return
	var s: Dictionary = shots[current_shot_idx]
	var cur := str(s.get("scene_id", scene_ids[0]))
	var pos := scene_ids.find(cur)
	var nxt_idx := (pos + 1) % scene_ids.size()
	s["scene_id"] = scene_ids[nxt_idx]
	s["scene_name"] = str(all_scenes[nxt_idx].get("name", scene_ids[nxt_idx]))
	_rebuild_timeline_ui()
	_apply_shot(current_shot_idx, false)


func _cycle_shot_action() -> void:
	if shots.is_empty():
		return
	var s: Dictionary = shots[current_shot_idx]
	var cur := str(s.get("action_hero1", ACTION_PRESETS[0]))
	var pos := ACTION_PRESETS.find(cur)
	s["action_hero1"] = ACTION_PRESETS[(pos + 1) % ACTION_PRESETS.size()]
	_rebuild_timeline_ui()
	_apply_shot(current_shot_idx, false)


func _cycle_shot_camera() -> void:
	if shots.is_empty():
		return
	var s: Dictionary = shots[current_shot_idx]
	var cur := str(s.get("camera", CAMERA_PRESETS[0]))
	var pos := CAMERA_PRESETS.find(cur)
	s["camera"] = CAMERA_PRESETS[(pos + 1) % CAMERA_PRESETS.size()]
	_set_status("Caméra du plan %d : %s" % [current_shot_idx + 1, str(s["camera"])])


func _add_shot() -> void:
	if shots.size() >= 8:
		_set_status("Maximum 8 plans atteint pour garder un montage fluide !", Color("#FDBA74"))
		return
	var base: Dictionary = shots[current_shot_idx].duplicate(true) if not shots.is_empty() else {}
	base["id"] = shots.size() + 1
	base["dialogue"] = "Et l'aventure en briques continue de plus belle !"
	base["action_hero1"] = "jump_flip"
	base["audio_path"] = ""
	shots.append(base)
	_rebuild_timeline_ui()
	_apply_shot(shots.size() - 1, false)


func _delete_current_shot() -> void:
	if shots.size() <= 1:
		return
	shots.remove_at(current_shot_idx)
	current_shot_idx = clampi(current_shot_idx, 0, shots.size() - 1)
	_rebuild_timeline_ui()
	_apply_shot(current_shot_idx, false)


func _toggle_play_movie() -> void:
	is_playing = not is_playing
	play_btn.text = "⏸ Pause" if is_playing else "▶ Lire Film"
	if is_playing:
		_apply_shot(0, true)
		_set_status("Lecture du court-métrage en cours...", Color("#86EFAC"))


func _request_ai_movie(prompt: String) -> void:
	var p := prompt.strip_edges()
	if p.is_empty():
		p = "Un pirate et Léo découvrent un trésor sur l'île puis font la fête !"
	prompt_input.release_focus()
	_set_status("Création du storyboard & synthèse des voix FR HD...", Color("#FDE047"))
	var body := JSON.stringify({"prompt": p, "synthesize": true})
	var err := movie_http.request(SERVER_BASE + "/api/movie/create", PackedStringArray(["Content-Type: application/json"]), HTTPClient.METHOD_POST, body)
	if err != OK:
		_set_status("Serveur hors-ligne : storyboard local prêt !", Color("#FDBA74"))


func _on_movie_created(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_set_status("Serveur vocal injoignable (lance LANCER_BRICKTALES.cmd).", Color("#FDBA74"))
		return
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	if typeof(parsed) != TYPE_DICTIONARY or not bool(parsed.get("ok", false)):
		_set_status("Création bloquée : " + str(parsed.get("error", "Erreur")), Color("#FCA5A5"))
		return
	storyboard = parsed
	shots = storyboard.get("shots", [])
	_rebuild_timeline_ui()
	_apply_shot(0, true)
	_set_status("Court-métrage prêt (%d plans, %.1fs) ! Clique sur Lire Film ou Exporter MP4 !" % [shots.size(), float(storyboard.get("total_duration_sec", 12.0))], Color("#86EFAC"))


func _on_mic_state(listening: bool) -> void:
	mic_btn.text = "STOP (V)" if listening else "Dicter (V)"
	_set_status("Parle maintenant pour décrire ton film !" if listening else "Transcription de ton idée...", Color("#FDE047"))


func _on_mic_dictated(d: Dictionary) -> void:
	var txt := str(d.get("transcript", "")).strip_edges()
	if not txt.is_empty():
		prompt_input.text = txt
		_request_ai_movie(txt)


func _start_mp4_export() -> void:
	if is_exporting or shots.is_empty():
		return
	is_exporting = true
	is_playing = false
	export_btn.disabled = true
	var slug := str(storyboard.get("slug", "bricktales_film"))
	var movie_dir := ProjectSettings.globalize_path("res://").path_join("../renders/movies/" + slug)
	export_frames_dir = movie_dir.path_join("frames")
	DirAccess.make_dir_recursive_absolute(export_frames_dir)
	var sb_file := FileAccess.open(movie_dir.path_join("storyboard.json"), FileAccess.WRITE)
	if sb_file:
		sb_file.store_string(JSON.stringify(storyboard, "  "))
		sb_file.close()

	export_frame_idx = 0
	_set_status("Tournage 3D en cours pour l'export MP4...", Color("#FDE047"))
	call_deferred("_run_frame_capture_loop", movie_dir.path_join("storyboard.json"), false)


func _render_cli_movie(storyboard_path: String) -> void:
	if not FileAccess.file_exists(storyboard_path):
		push_error("Storyboard introuvable: " + storyboard_path)
		get_tree().quit(1)
		return
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(storyboard_path))
	if typeof(parsed) != TYPE_DICTIONARY:
		get_tree().quit(1)
		return
	storyboard = parsed
	shots = storyboard.get("shots", [])
	_rebuild_timeline_ui()
	is_exporting = true
	export_frames_dir = storyboard_path.get_base_dir().path_join("frames")
	DirAccess.make_dir_recursive_absolute(export_frames_dir)
	export_frame_idx = 0
	await _run_frame_capture_loop(storyboard_path, true)
	print("[MOVIE-CLI] Rendered %d frames into %s" % [export_frame_idx, export_frames_dir])
	get_tree().quit(0)


func _run_frame_capture_loop(storyboard_path: String, cli_mode: bool) -> void:
	var dt := 1.0 / float(export_fps)
	for s_idx in range(shots.size()):
		_apply_shot(s_idx, false)
		var dur := float(shots[s_idx].get("duration_sec", 3.0))
		var n_frames := maxi(12, int(round(dur * float(export_fps))))
		for _f in range(n_frames):
			shot_elapsed += dt
			_step_scene_visuals(dt)
			await get_tree().process_frame
			var img := get_viewport().get_texture().get_image()
			img.save_png(export_frames_dir.path_join("frame_%05d.png" % export_frame_idx))
			export_frame_idx += 1

	is_exporting = false
	export_btn.disabled = false
	if cli_mode:
		return

	_set_status("Assemblage MP4 (H.264 + Voix FR HD + Musique)...", Color("#FDE047"))
	var body := JSON.stringify({"storyboard_path": storyboard_path, "fps": export_fps})
	var err := export_http.request(SERVER_BASE + "/api/movie/export-mp4", PackedStringArray(["Content-Type: application/json"]), HTTPClient.METHOD_POST, body)
	if err != OK:
		_set_status("Images prêtes dans renders/movies/ (lance movie_exporter.py --export-mp4).", Color("#FDBA74"))


func _on_mp4_exported(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_set_status("Erreur export MP4 : vérifie le serveur vocal.", Color("#FCA5A5"))
		return
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	if typeof(parsed) == TYPE_DICTIONARY and bool(parsed.get("ok", false)):
		_set_status("FILM MP4 EXPORTÉ ! %s (%.1f Ko, %.1fs)" % [
			str(parsed.get("mp4_path", "")),
			float(parsed.get("size_kb", 0.0)),
			float(parsed.get("duration_sec", 0.0)),
		], Color("#86EFAC"))
	else:
		_set_status("Export MP4 échoué : " + str(parsed.get("error", "")), Color("#FCA5A5"))


func _capture_moviemaker_qa_snap() -> void:
	prompt_input.text = "Un pirate et Léo découvrent un trésor sur l'île puis dansent !"
	_apply_shot(0, false)
	for _i in range(16):
		await get_tree().process_frame
	var out_dir := ProjectSettings.globalize_path("res://").path_join("../docs/images")
	DirAccess.make_dir_recursive_absolute(out_dir)
	var img := get_viewport().get_texture().get_image()
	img.save_jpg(out_dir.path_join("movie_maker_studio_ui.jpg"), 0.90)
	print("[MOVIEMAKER-QA] Saved movie_maker_studio_ui.jpg!")
	get_tree().quit(0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if prompt_input and prompt_input.has_focus():
			if event.keycode == KEY_ESCAPE:
				prompt_input.release_focus()
			return
		if event.keycode == KEY_V and mic_controller:
			mic_controller.toggle_listening()
		elif event.keycode == KEY_SPACE:
			_toggle_play_movie()
		elif event.keycode == KEY_ESCAPE:
			get_tree().change_scene_to_file("res://scenes/StudioGallery.tscn")


func _step_scene_visuals(delta: float) -> void:
	scene_builder.step_animation(delta)
	if is_instance_valid(actor1): actor1.update_animation(delta)
	if is_instance_valid(actor2): actor2.update_animation(delta)

	var cam_mode := str(shots[current_shot_idx].get("camera", "wide_establishing")) if not shots.is_empty() else "wide_establishing"
	var t := shot_elapsed
	var pos := Vector3(0.0, 2.8, 7.6)
	var look := Vector3(0.0, 1.35, 0.3)
	match cam_mode:
		"wide_establishing":
			pos = Vector3(sin(t * 0.35) * 2.2, 3.3, 8.6)
			look = Vector3(0.0, 1.4, 0.0)
		"action_orbit":
			pos = Vector3(sin(t * 0.85) * 5.2, 2.4, cos(t * 0.85) * 5.6 + 1.2)
			look = Vector3(0.0, 1.25, 0.4)
		"hero_closeup":
			pos = Vector3(-0.6 + sin(t * 0.5) * 0.9, 1.9, 4.4)
			look = Vector3(-0.4, 1.35, 0.5)
		"panoramic_finale":
			pos = Vector3(sin(t * 0.4) * 4.5, 6.2, 13.5)
			look = Vector3(0.0, 1.8, -2.5)
	camera.position = camera.position.lerp(pos, clampf(delta * 4.5, 0.0, 1.0))
	camera.look_at(look, Vector3.UP)


func _process(delta: float) -> void:
	if is_exporting:
		return
	shot_elapsed += delta
	_step_scene_visuals(delta)
	if is_playing and not shots.is_empty():
		var dur := float(shots[current_shot_idx].get("duration_sec", 3.2))
		if shot_elapsed >= dur:
			if current_shot_idx + 1 < shots.size():
				_apply_shot(current_shot_idx + 1, true)
			else:
				is_playing = false
				play_btn.text = "▶ Lire Film"
				_set_status("Fin du court-métrage ! Clique sur Exporter MP4 pour le sauvegarder !", Color("#86EFAC"))
