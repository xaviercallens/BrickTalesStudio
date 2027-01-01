extends Node

## Client vocal multi-personnages & Conteur IA pour Godot 4.7 (Étape 2).
## Lit instantanément les WAV français pré-calculés (`renders/voices/...`) via
## `AudioStreamWAV.load_from_file` et dialogue en asynchrone avec
## `story_engine/voice_director_server.py` (http://127.0.0.1:8745).

signal server_status_changed(online: bool, info: Dictionary)
signal story_generated(ok: bool, payload: Dictionary)
signal voice_started(speaker_id: String)
signal voice_finished()

const SERVER_BASE_URL: String = "http://127.0.0.1:8745"

var enabled: bool = true
var server_online: bool = false
var server_info: Dictionary = {}
var current_speaker_id: String = ""
var _pending_speak_speaker: String = ""

var _player: AudioStreamPlayer
var _chirp_player: AudioStreamPlayer
var _health_http: HTTPRequest
var _speak_http: HTTPRequest
var _story_http: HTTPRequest


func _ready() -> void:
	_player = AudioStreamPlayer.new()
	_player.name = "VoiceAudioPlayer"
	_player.volume_db = 0.0
	_player.finished.connect(_on_audio_finished)
	add_child(_player)

	_chirp_player = AudioStreamPlayer.new()
	_chirp_player.name = "DroidChirpPlayer"
	_chirp_player.volume_db = -4.0
	add_child(_chirp_player)

	_health_http = HTTPRequest.new()
	_health_http.name = "HealthHTTP"
	_health_http.timeout = 2.0
	_health_http.request_completed.connect(_on_health_completed)
	add_child(_health_http)

	_speak_http = HTTPRequest.new()
	_speak_http.name = "SpeakHTTP"
	_speak_http.timeout = 18.0
	_speak_http.request_completed.connect(_on_speak_completed)
	add_child(_speak_http)

	_story_http = HTTPRequest.new()
	_story_http.name = "StoryHTTP"
	_story_http.timeout = 60.0
	_story_http.request_completed.connect(_on_story_completed)
	add_child(_story_http)

	check_server_health()


func check_server_health() -> void:
	if _health_http.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		return
	var err := _health_http.request(SERVER_BASE_URL + "/api/health")
	if err != OK:
		server_online = false
		server_status_changed.emit(false, {})


func set_enabled(is_on: bool) -> void:
	enabled = is_on
	if not enabled:
		stop_voice()


func stop_voice() -> void:
	if _player and _player.playing:
		_player.stop()
	current_speaker_id = ""
	voice_finished.emit()


func is_speaking() -> bool:
	return enabled and _player != null and _player.playing


func play_wav_file(abs_path: String, speaker_id: String = "") -> bool:
	return play_audio_file(abs_path, speaker_id)


func play_audio_file(abs_path: String, speaker_id: String = "") -> bool:
	if not enabled:
		return false
	if abs_path.is_empty() or not FileAccess.file_exists(abs_path):
		return false
	var stream: AudioStream = null
	if abs_path.to_lower().ends_with(".mp3"):
		stream = AudioStreamMP3.load_from_file(abs_path)
	else:
		stream = AudioStreamWAV.load_from_file(abs_path)
	if stream == null:
		return false
	_player.stop()
	_player.stream = stream
	current_speaker_id = speaker_id
	if speaker_id == "brik2" and _chirp_player:
		var project_dir := ProjectSettings.globalize_path("res://")
		var chirp_path := project_dir.path_join("../renders/voices/brik2_chirp.wav")
		if FileAccess.file_exists(chirp_path):
			var cstream := AudioStreamWAV.load_from_file(chirp_path)
			if cstream:
				_chirp_player.stream = cstream
				_chirp_player.play()
	_player.play()
	voice_started.emit(speaker_id)
	return true


func play_shot_voice(shot: Dictionary, cache_subdir: String = "duel_3min") -> void:
	if not enabled:
		return
	var speaker_id: String = str(shot.get("speaker", "leo"))
	var dialogue: String = str(shot.get("dialogue", "")).strip_edges()
	if dialogue.is_empty():
		return

	# 1. Chemin audio explicite (histoires IA générées en direct : MP3 ou WAV)
	var explicit_path: String = str(shot.get("audio_path", ""))
	if not explicit_path.is_empty() and play_audio_file(explicit_path, speaker_id):
		return

	# 2. Cache pré-calculé (préfère le MP3 HD natif sans ré-encodage, sinon WAV)
	var sid: int = int(shot.get("id", 0))
	if sid > 0 and not cache_subdir.is_empty():
		var project_dir: String = ProjectSettings.globalize_path("res://")
		var cached_mp3: String = project_dir.path_join(
			"../renders/voices/%s/shot_%02d.mp3" % [cache_subdir, sid]
		)
		if play_audio_file(cached_mp3, speaker_id):
			return
		var cached_wav: String = project_dir.path_join(
			"../renders/voices/%s/shot_%02d.wav" % [cache_subdir, sid]
		)
		if play_audio_file(cached_wav, speaker_id):
			return

	# 3. Synthèse live via serveur Python local (si actif)
	if server_online:
		speak_live(speaker_id, dialogue)


func speak_live(speaker_id: String, text: String) -> void:
	if not enabled or not server_online:
		return
	var cleaned: String = text.strip_edges()
	if cleaned.is_empty():
		return
	if _speak_http.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		_speak_http.cancel_request()
	_pending_speak_speaker = speaker_id
	var body: String = JSON.stringify({"speaker": speaker_id, "text": cleaned})
	var headers := PackedStringArray(["Content-Type: application/json"])
	_speak_http.request(SERVER_BASE_URL + "/api/speak", headers, HTTPClient.METHOD_POST, body)


func request_ai_story(prompt: String, mode: String = "auto") -> bool:
	var cleaned: String = prompt.strip_edges()
	if cleaned.is_empty():
		return false
	if _story_http.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		_story_http.cancel_request()
	var body: String = JSON.stringify({"prompt": cleaned, "mode": mode, "synthesize": true})
	var headers := PackedStringArray(["Content-Type: application/json"])
	var err := _story_http.request(SERVER_BASE_URL + "/api/story", headers, HTTPClient.METHOD_POST, body)
	if err != OK:
		story_generated.emit(false, {"error": "Impossible de contacter le serveur vocal local (port 8745)."})
		return false
	return true


func _on_audio_finished() -> void:
	current_speaker_id = ""
	voice_finished.emit()


func _on_health_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result == HTTPRequest.RESULT_SUCCESS and response_code == 200:
		var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
		if typeof(parsed) == TYPE_DICTIONARY:
			server_online = true
			server_info = parsed
			server_status_changed.emit(true, server_info)
			return
	server_online = false
	server_info = {}
	server_status_changed.emit(false, {})


func _on_speak_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		return
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	if typeof(parsed) == TYPE_DICTIONARY and bool(parsed.get("ok", false)):
		var wav_path: String = str(parsed.get("wav_path", ""))
		play_wav_file(wav_path, _pending_speak_speaker)


func _on_story_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS:
		server_online = false
		story_generated.emit(false, {"error": "Serveur vocal hors-ligne. Lance `lancer_studio_vocal.cmd` pour activer le Conteur IA !"})
		return
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	if typeof(parsed) != TYPE_DICTIONARY:
		story_generated.emit(false, {"error": "Réponse inattendue du Conteur IA."})
		return
	server_online = true
	if response_code == 200 and bool(parsed.get("ok", false)):
		story_generated.emit(true, parsed)
	else:
		story_generated.emit(false, parsed)
