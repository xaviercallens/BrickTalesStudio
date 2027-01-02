class_name MicCommandController
extends Node

## Contrôleur de Consignes Vocales Live au Micro (Étape 4) — Godot 4.7 Natif !
## - Capture le micro via `AudioStreamMicrophone` + bus dédié muet `MicRecord` (`AudioEffectRecord`).
## - Encode un fichier WAV PCM 16-bit propre et l'envoie à `http://127.0.0.1:8745/api/live-command`
##   (transcription `faster-whisper` FR + filtre enfant + réponse vocale HD).
## - Accepte aussi les consignes texte / dictée Windows `Win+H` + repli local 100 % hors-ligne
##   si le serveur Python n'est pas lancé !

signal listening_changed(is_listening: bool)
signal command_received(directive: Dictionary)
signal command_error(message: String)

const SERVER_URL: String = "http://127.0.0.1:8745/api/live-command"
const MIC_BUS_NAME: String = "BrickTalesMic"

var is_listening: bool = false
var _mic_player: AudioStreamPlayer
var _record_effect: AudioEffectRecord
var _http: HTTPRequest
var _mic_ready: bool = false


func _ready() -> void:
	_http = HTTPRequest.new()
	_http.name = "LiveVoiceHTTP"
	_http.timeout = 22.0
	_http.request_completed.connect(_on_http_completed)
	add_child(_http)
	_setup_mic_bus()


func _setup_mic_bus() -> void:
	var bus_idx := AudioServer.get_bus_index(MIC_BUS_NAME)
	if bus_idx == -1:
		bus_idx = AudioServer.bus_count
		AudioServer.add_bus(bus_idx)
		AudioServer.set_bus_name(bus_idx, MIC_BUS_NAME)
		AudioServer.set_bus_mute(bus_idx, true)
		var rec := AudioEffectRecord.new()
		AudioServer.add_bus_effect(bus_idx, rec)
		_record_effect = rec
	else:
		for i in range(AudioServer.get_bus_effect_count(bus_idx)):
			var eff := AudioServer.get_bus_effect(bus_idx, i)
			if eff is AudioEffectRecord:
				_record_effect = eff
				break

	_mic_player = AudioStreamPlayer.new()
	_mic_player.name = "MicStreamPlayer"
	_mic_player.stream = AudioStreamMicrophone.new()
	_mic_player.bus = MIC_BUS_NAME
	add_child(_mic_player)
	_mic_ready = (_record_effect != null)


func toggle_listening() -> void:
	if is_listening:
		stop_and_send()
	else:
		start_listening()


func start_listening() -> void:
	if not _mic_ready or _record_effect == null:
		command_error.emit("Micro non détecté : utilise la barre de consigne texte (T) ou Win+H !")
		return
	if not _mic_player.playing:
		_mic_player.play()
	_record_effect.set_recording_active(true)
	is_listening = true
	listening_changed.emit(true)


func stop_and_send() -> void:
	if not is_listening:
		return
	is_listening = false
	listening_changed.emit(false)
	if _record_effect == null:
		return
	_record_effect.set_recording_active(false)
	var rec: AudioStreamWAV = _record_effect.get_recording()
	if rec == null or rec.data.size() < 256:
		command_error.emit("Son trop court — maintiens V puis parle clairement !")
		return
	var wav_bytes := _encode_wav_bytes(rec)
	var b64 := Marshalls.raw_to_base64(wav_bytes)
	_send_payload({"wav_base64": b64, "synthesize": true})


func send_text_command(text: String) -> void:
	var cleaned := text.strip_edges()
	if cleaned.is_empty():
		return
	if _http.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		_http.cancel_request()
	var body := JSON.stringify({"text": cleaned, "synthesize": true})
	var headers := PackedStringArray(["Content-Type: application/json"])
	var err := _http.request(SERVER_URL, headers, HTTPClient.METHOD_POST, body)
	if err != OK:
		# Repli local instantané pur GDScript si le serveur est arrêté
		command_received.emit(_fallback_parse_local(cleaned))


func _send_payload(payload: Dictionary) -> void:
	if _http.get_http_client_status() != HTTPClient.STATUS_DISCONNECTED:
		_http.cancel_request()
	var body := JSON.stringify(payload)
	var headers := PackedStringArray(["Content-Type: application/json"])
	var err := _http.request(SERVER_URL, headers, HTTPClient.METHOD_POST, body)
	if err != OK:
		command_error.emit("Serveur vocal hors-ligne (lance LANCER_BRICKTALES.cmd).")


func _on_http_completed(result: int, response_code: int, _headers: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or response_code != 200:
		command_error.emit("Serveur vocal injoignable — utilise la barre texte (mode hors-ligne actif).")
		return
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	if typeof(parsed) != TYPE_DICTIONARY:
		command_error.emit("Réponse vocale invalide.")
		return
	if bool(parsed.get("ok", false)):
		command_received.emit(parsed)
	else:
		var msg := str(parsed.get("reply_text", parsed.get("stt_error", parsed.get("error", "Consigne non comprise."))))
		command_error.emit(msg)


func _encode_wav_bytes(wav: AudioStreamWAV) -> PackedByteArray:
	var pcm: PackedByteArray = wav.data
	var channels: int = 2 if wav.stereo else 1
	var sample_rate: int = int(wav.mix_rate)
	var bits: int = 16 if wav.format == AudioStreamWAV.FORMAT_16_BITS else 8
	var byte_rate: int = sample_rate * channels * (bits / 8)
	var block_align: int = channels * (bits / 8)
	var data_size: int = pcm.size()

	var buf := StreamPeerBuffer.new()
	buf.big_endian = false
	buf.put_data("RIFF".to_ascii_buffer())
	buf.put_32(36 + data_size)
	buf.put_data("WAVE".to_ascii_buffer())
	buf.put_data("fmt ".to_ascii_buffer())
	buf.put_32(16)
	buf.put_16(1) # PCM
	buf.put_16(channels)
	buf.put_32(sample_rate)
	buf.put_32(byte_rate)
	buf.put_16(block_align)
	buf.put_16(bits)
	buf.put_data("data".to_ascii_buffer())
	buf.put_32(data_size)
	buf.put_data(pcm)
	return buf.data_array


func _fallback_parse_local(text: String) -> Dictionary:
	# Repli 100 % hors-ligne si Python n'est pas lancé
	var q := text.to_lower()
	var actor := "both" if ("tous" in q or "ensemble" in q) else ("hero2" if "zara" in q else "hero1")
	var act := "cheer"
	var reply := "C'est parti pour l'aventure !"
	var mv := [0.0, 0.0]
	if "force" in q or "caisse" in q or "jette" in q or "soul" in q:
		act = "force_throw"
		reply = "J'utilise la Force des briques !"
	elif "saut" in q or "salto" in q or "pont" in q:
		act = "jump_flip"
		mv = [0.0, -4.0]
		reply = "Youhou ! Grand saut héroïque !"
	elif "sabre" in q or "attaque" in q or "combat" in q:
		act = "slash_diag_120"
		reply = "En garde ! Coup laser 120 degrés !"
	elif "danse" in q or "genial" in q or "rigolo" in q:
		act = "super_genial_dance"
		reply = "Tout est super génial ! On danse !"
	elif "tourne" in q or "tourbillon" in q:
		act = "spin_attack"
		reply = "Tourbillon de briques !"
	return {
		"ok": true,
		"transcript": text,
		"target_actor": actor,
		"action": act,
		"move_vec": mv,
		"switch_scene_id": null,
		"speaker_role": "zara" if actor == "hero2" else "leo",
		"reply_text": reply,
		"audio_path": "",
		"stt_engine": "gdscript-offline",
	}
