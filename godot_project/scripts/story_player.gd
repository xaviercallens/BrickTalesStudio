extends Node3D

const StudioStageScript := preload("res://scripts/studio_stage.gd")
const VoiceClientScript := preload("res://scripts/voice_client.gd")

@onready var stage: StudioStageScript = $Stage
@onready var camera: Camera3D = $MainCamera
@onready var key_light: DirectionalLight3D = $KeyLight
@onready var world_env: WorldEnvironment = $WorldEnvironment

var story_data: Dictionary = {}
var current_shot_index: int = 0
var shot_elapsed: float = 0.0
var is_playing: bool = true
var total_time: float = 0.0

var title_label: Label
var speaker_label: Label
var dialogue_label: Label
var status_label: Label
var prompt_input: LineEdit
var voice_client: VoiceClientScript


func _ready() -> void:
	_setup_cinematic_environment()
	voice_client = VoiceClientScript.new()
	voice_client.name = "VoiceClient"
	voice_client.story_generated.connect(_on_ai_story_generated)
	add_child(voice_client)
	_build_ui()
	story_data = _load_example_story()
	_start_story(story_data)


func _setup_cinematic_environment() -> void:
	var env := Environment.new()
	var sky := Sky.new()
	var sky_mat := ProceduralSkyMaterial.new()
	sky_mat.sky_top_color = Color("#1B2D52")
	sky_mat.sky_horizon_color = Color("#F09D65")
	sky_mat.ground_bottom_color = Color("#3D2A20")
	sky_mat.ground_horizon_color = Color("#C98B5B")
	sky.sky_material = sky_mat

	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_SKY
	env.ambient_light_energy = 0.55
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_exposure = 1.05
	env.ssao_enabled = true
	env.ssao_intensity = 1.6
	env.glow_enabled = true
	env.glow_intensity = 0.75
	env.glow_bloom = 0.25
	world_env.environment = env


func _build_ui() -> void:
	var canvas := CanvasLayer.new()
	add_child(canvas)

	# Bandeau titre en haut
	var top_panel := PanelContainer.new()
	top_panel.position = Vector2(20, 16)
	canvas.add_child(top_panel)

	var top_box := VBoxContainer.new()
	top_panel.add_child(top_box)

	title_label = Label.new()
	title_label.text = "BrickTales Studio"
	title_label.add_theme_font_size_override("font_size", 22)
	top_box.add_child(title_label)

	status_label = Label.new()
	status_label.text = "Espace : Pause/Lecture | R : Rejouer | Tape une idée ci-dessous !"
	status_label.add_theme_font_size_override("font_size", 14)
	top_box.add_child(status_label)

	# Panneau sous-titres + prompt enfant en bas
	var bottom_panel := PanelContainer.new()
	bottom_panel.anchor_left = 0.08
	bottom_panel.anchor_right = 0.92
	bottom_panel.anchor_top = 0.74
	bottom_panel.anchor_bottom = 0.97
	canvas.add_child(bottom_panel)

	var margin := MarginContainer.new()
	margin.add_theme_constant_override("margin_left", 18)
	margin.add_theme_constant_override("margin_right", 18)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	bottom_panel.add_child(margin)

	var vbox := VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 8)
	margin.add_child(vbox)

	speaker_label = Label.new()
	speaker_label.add_theme_font_size_override("font_size", 18)
	speaker_label.modulate = Color("#FFD166")
	vbox.add_child(speaker_label)

	dialogue_label = Label.new()
	dialogue_label.add_theme_font_size_override("font_size", 22)
	dialogue_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	vbox.add_child(dialogue_label)

	var prompt_row := HBoxContainer.new()
	prompt_row.add_theme_constant_override("separation", 8)
	vbox.add_child(prompt_row)

	prompt_input = LineEdit.new()
	prompt_input.placeholder_text = "Demande une nouvelle histoire aux personnages (ex: Construisez une fusée vers la planète de glace !)"
	prompt_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prompt_input.text_submitted.connect(_on_prompt_submitted)
	prompt_row.add_child(prompt_input)

	var play_btn := Button.new()
	play_btn.text = "Jouer l'histoire !"
	play_btn.pressed.connect(func() -> void: _on_prompt_submitted(prompt_input.text))
	prompt_row.add_child(play_btn)


func _load_example_story() -> Dictionary:
	var project_dir := ProjectSettings.globalize_path("res://")
	var candidate := project_dir.path_join("../story_engine/examples/mission_sable_etoile.json")
	if FileAccess.file_exists(candidate):
		var raw := FileAccess.get_file_as_string(candidate)
		var parsed: Variant = JSON.parse_string(raw)
		if typeof(parsed) == TYPE_DICTIONARY:
			return parsed

	return {
		"title": "Mission Sable-Étoile (Démo intégrée)",
		"language": "fr-FR",
		"planet_mood": "desert_sunset",
		"characters": [
			{"id": "leo", "name": "Léo le Chevalier", "archetype": "knight", "primary_color": "#2A6FDB", "accent_color": "#F2C94C", "saber_color": "#33E6FF"},
			{"id": "brik2", "name": "BRIK-2 le Droïde", "archetype": "droid", "primary_color": "#F4F6FA", "accent_color": "#1E56C5", "saber_color": "#000000"},
			{"id": "zara", "name": "Capitaine Zara", "archetype": "captain", "primary_color": "#D93829", "accent_color": "#232730", "saber_color": "#FF4D6D"}
		],
		"shots": [
			{"id": 1, "speaker": "leo", "dialogue": "Bienvenue dans BrickTales Studio ! Prêt à inventer nos propres aventures en briques ?", "duration_sec": 4.5, "camera": "wide_stage", "action": "saber_swing"}
		]
	}


func _start_story(data: Dictionary) -> void:
	story_data = data
	current_shot_index = 0
	shot_elapsed = 0.0
	is_playing = true

	var mood: String = str(story_data.get("planet_mood", "desert_sunset"))
	stage.build_default_stage(story_data.get("characters", []), mood)
	title_label.text = str(story_data.get("title", "BrickTales Studio"))
	_apply_shot_ui()


func _on_prompt_submitted(user_text: String) -> void:
	var cleaned := user_text.strip_edges()
	if cleaned.is_empty():
		return
	prompt_input.text = ""
	prompt_input.release_focus()
	if voice_client and voice_client.server_online:
		status_label.text = "Conteur IA en train de préparer ton histoire avec les voix françaises..."
		voice_client.request_ai_story(cleaned)
		return
	_start_offline_custom_story(cleaned)


func _on_ai_story_generated(ok: bool, payload: Dictionary) -> void:
	if not ok:
		status_label.text = str(payload.get("reply", payload.get("error", "Mode hors-ligne activé.")))
		return
	var generated: Dictionary = payload.get("story", {})
	if not generated.get("shots", []).is_empty():
		status_label.text = "Histoire IA prête (%s) | Espace : Pause | R : Rejouer" % str(payload.get("llm_engine", "IA"))
		_start_story(generated)


func _start_offline_custom_story(cleaned: String) -> void:
	var mood := "ice_base" if ("glace" in cleaned.to_lower() or "neige" in cleaned.to_lower()) else "desert_sunset"
	var custom_story := {
		"title": "Histoire demandée : " + cleaned,
		"language": "fr-FR",
		"planet_mood": mood,
		"characters": story_data.get("characters", []),
		"shots": [
			{"id": 1, "speaker": "leo", "dialogue": "Super idée ! On lance la mission : " + cleaned + " !", "duration_sec": 4.2, "camera": "wide_stage", "action": "saber_swing"},
			{"id": 2, "speaker": "brik2", "dialogue": "Bip-boup ! Mes briques turbo sont prêtes, j'active les propulseurs !", "duration_sec": 4.0, "camera": "closeup_speaker", "action": "droid_spin"},
			{"id": 3, "speaker": "zara", "dialogue": "En avant toute l'équipe, c'est parti pour l'aventure !", "duration_sec": 4.2, "camera": "orbit_action", "action": "jump_cheer"}
		]
	}
	_start_story(custom_story)


func _unhandled_input(event: InputEvent) -> void:
	if prompt_input and prompt_input.has_focus():
		return
	if event is InputEventKey and event.pressed and not event.echo:
		if event.keycode == KEY_SPACE:
			is_playing = not is_playing
			status_label.text = ("Lecture en cours" if is_playing else "En pause") + " | Espace : Pause | R : Rejouer"
		elif event.keycode == KEY_R:
			_start_story(story_data)


func _apply_shot_ui() -> void:
	var shots: Array = story_data.get("shots", [])
	if shots.is_empty():
		return
	var shot: Dictionary = shots[current_shot_index]
	var speaker_id: String = str(shot.get("speaker", ""))
	var speaker_name: String = speaker_id
	for ch in story_data.get("characters", []):
		if str(ch.get("id", "")) == speaker_id:
			speaker_name = str(ch.get("name", speaker_id))
			break
	speaker_label.text = "%s  (Plan %d/%d)" % [speaker_name, current_shot_index + 1, shots.size()]
	dialogue_label.text = "« %s »" % str(shot.get("dialogue", ""))
	if voice_client:
		voice_client.play_shot_voice(shot, "")


func _process(delta: float) -> void:
	total_time += delta
	if stage.crystal_node:
		stage.crystal_node.rotation.y += delta * 0.9

	var shots: Array = story_data.get("shots", [])
	if shots.is_empty():
		return

	var shot: Dictionary = shots[current_shot_index]
	if is_playing:
		shot_elapsed += delta
		var dur: float = maxf(1.0, float(shot.get("duration_sec", 4.0)))
		if shot_elapsed >= dur:
			shot_elapsed = 0.0
			current_shot_index = (current_shot_index + 1) % shots.size()
			_apply_shot_ui()
			shot = shots[current_shot_index]

	_animate_characters(shot, delta)
	_update_camera(shot, delta)


func _animate_characters(shot: Dictionary, delta: float) -> void:
	var active_id: String = str(shot.get("speaker", ""))
	var action: String = str(shot.get("action", "talk_bounce"))

	for cid in stage.characters.keys():
		var node: Node3D = stage.characters[cid]
		var home: Vector3 = stage.character_home_positions[cid]
		if cid == active_id:
			match action:
				"jump_cheer":
					node.position.y = home.y + absf(sin(total_time * 7.5)) * 0.55
				"droid_spin":
					node.position.y = home.y + absf(sin(total_time * 6.0)) * 0.14
					var dome := node.get_node_or_null("DomePivot")
					if dome:
						dome.rotation.y += delta * 5.0
				"saber_swing":
					node.position.y = home.y + absf(sin(total_time * 4.5)) * 0.12
					var arm := node.get_node_or_null("RightArmPivot")
					if arm:
						arm.rotation.x = sin(total_time * 7.0) * 0.85 - 0.55
				"approach_center":
					var target := home.lerp(Vector3(0.0, home.y, 0.2), 0.35)
					node.position = node.position.lerp(target, delta * 2.5)
					node.position.y = home.y + absf(sin(total_time * 6.5)) * 0.15
				_:
					node.position.y = home.y + absf(sin(total_time * 6.0)) * 0.16
		else:
			node.position = node.position.lerp(home, delta * 3.0)
			var arm := node.get_node_or_null("RightArmPivot")
			if arm:
				arm.rotation.x = lerpf(arm.rotation.x, 0.0, delta * 4.0)


func _update_camera(shot: Dictionary, delta: float) -> void:
	var cam_mode: String = str(shot.get("camera", "wide_stage"))
	var active_id: String = str(shot.get("speaker", ""))
	var target_pos := Vector3(0.0, 1.1, -0.3)
	var desired_cam := Vector3(0.0, 3.2, 7.2)

	if stage.characters.has(active_id):
		var cpos: Vector3 = stage.characters[active_id].position
		if cam_mode == "closeup_speaker":
			target_pos = cpos + Vector3(0.0, 1.1, 0.0)
			desired_cam = cpos + Vector3(0.5, 1.65, 3.4)
		elif cam_mode == "hero_low_angle":
			target_pos = cpos + Vector3(0.0, 1.25, 0.0)
			desired_cam = cpos + Vector3(-1.3, 1.05, 3.1)
		elif cam_mode == "orbit_action":
			target_pos = Vector3(0.0, 1.0, -0.3)
			desired_cam = Vector3(sin(total_time * 0.7) * 6.8, 3.0, cos(total_time * 0.7) * 6.8)

	camera.position = camera.position.lerp(desired_cam, delta * 3.0)
	camera.look_at(target_pos, Vector3.UP)
