"""BrickTales Studio — Pont Vocal Multi-Personnages & Conteur IA Sécurisé Enfant.

Réutilise les concepts et configurations de :
- `xaviercallens/liaspeaking` (filtrage enfant, Google Cloud TTS Neural2/WaveNet, Mistral, Edge/SAPI)
- `xaviercallens/SocrateAI-Scientific-Robotics` (`lia_voice.py` : cascade AUTO Gemini + Ollama local)

Zéro clé secrète dans ce dépôt : les clés sont lues uniquement depuis les variables
d'environnement (et optionnellement un fichier `.env` local hors dépôt via `LIA_SPEAKING_ENV`).
"""

from __future__ import annotations

import asyncio
import base64
import hashlib
import importlib.util
import io
import json
import math
import os
import re
import subprocess
import unicodedata
import urllib.error
import urllib.request
import wave
from pathlib import Path
from typing import Any, Dict, List, Optional, Tuple

import numpy as np

ROOT_DIR = Path(__file__).resolve().parent.parent
VOICE_CACHE_DIR = ROOT_DIR / "renders" / "voices"
OLLAMA_URL = os.environ.get("OLLAMA_HOST", "http://127.0.0.1:11434").rstrip("/")

PREFERRED_OLLAMA_MODELS = (
    "qwen2.5-coder:7b-instruct",
    "qwen2.5-coder:3b-instruct",
    "granite3.1-moe:3b",
    "qwen2.5-coder:1.5b-instruct",
    "mistral",
)
PREFERRED_GEMINI_MODELS = ("gemini-2.5-flash", "gemini-2.0-flash", "gemini-1.5-flash")

# Profils vocaux français distincts par personnage en briques
CHARACTER_VOICE_PROFILES: Dict[str, Dict[str, Any]] = {
    "leo": {
        "display_name": "Léo le Chevalier",
        "edge_voice": "fr-FR-HenriNeural",
        "edge_pitch": "+8Hz",      # Jeune héros français énergique
        "edge_rate": "+6%",
        "google_voice": "fr-FR-Neural2-B",
        "google_pitch": 3.5,
        "google_rate": 1.07,
        "sapi_rate": 1,
        "sapi_pitch_ratio": 0.88,  # Timbre plus grave si repli SAPI mono-voix
        "droid_fx": False,
    },
    "zara": {
        "display_name": "Capitaine Zara",
        "edge_voice": "fr-FR-DeniseNeural",
        "edge_pitch": "+2Hz",      # Voix d'héroïne dynamique et chaleureuse
        "edge_rate": "+5%",
        "google_voice": "fr-FR-Neural2-C",
        "google_pitch": 0.5,
        "google_rate": 1.05,
        "sapi_rate": 1,
        "sapi_pitch_ratio": 1.02,
        "droid_fx": False,
    },
    "brik2": {
        "display_name": "BRIK-2 le Droïde",
        "edge_voice": "fr-FR-EloiseNeural",
        "edge_pitch": "+14Hz",     # Voix espiègle + effet DSP droïde bip-boup !
        "edge_rate": "+10%",
        "google_voice": "fr-FR-Neural2-D",
        "google_pitch": 5.0,
        "google_rate": 1.13,
        "sapi_rate": 2,
        "sapi_pitch_ratio": 1.16,
        "droid_fx": True,
    },
}

# Filtrage de sécurité enfant strict (adapté de liaspeaking/core/filters.py pour aventures tout public)
BANNED_CHILD_WORDS = (
    "tuer", "meurtre", "assassin", "sang", "sanglant", "pistolet", "fusil",
    "couteau", "bombe", "terroriste", "attentat", "suicide", "automutilation",
    "drogue", "cocaine", "heroine", "cannabis", "alcool", "cigarette",
    "sexe", "pornographie", "nudite", "xxx", "horreur", "cauchemar",
    "contourner securite", "desactiver securite", "pirater",
)


def _normalize_text(text: str) -> str:
    s = unicodedata.normalize("NFKD", text.lower())
    s = "".join(c for c in s if not unicodedata.combining(c))
    return re.sub(r"\s+", " ", s).strip()


def load_local_env_keys() -> Dict[str, str]:
    """Charge sans jamais afficher les secrets les clés présentes en environnement ou dans un .env local."""
    keys: Dict[str, str] = {}
    env_candidates = [
        ROOT_DIR / ".env",
        Path(os.environ.get("LIA_SPEAKING_ENV", r"D:\AssistantVocal\lia_speaking\.env")),
    ]
    for path in env_candidates:
        if path.exists() and path.is_file():
            for line in path.read_text(encoding="utf-8", errors="ignore").splitlines():
                m = re.match(r"^\s*([A-Za-z_][A-Za-z0-9_]*)\s*=\s*(.+?)\s*$", line)
                if m:
                    k, v = m.group(1), m.group(2).strip().strip('"').strip("'")
                    if v and not v.lower().startswith(("your_", "changeme", "xxx")):
                        keys.setdefault(k, v)

    for k in ("GEMINI_API_KEY", "GOOGLE_API_KEY", "GOOGLE_TTS_API_KEY", "MISTRAL_API_KEY"):
        val = os.environ.get(k, "").strip()
        if val:
            keys[k] = val

    return keys


def check_child_safe(text: str) -> Tuple[bool, Optional[str]]:
    """Filtre de sécurité enfant hérité de LIA Speaking."""
    norm = _normalize_text(text)
    for bad in BANNED_CHILD_WORDS:
        if re.search(rf"\b{re.escape(bad)}\b", norm):
            return False, (
                "Oups ! Cette idée n'est pas adaptée aux aventures tout public de BrickTales Studio. "
                "Propose plutôt une mission spatiale, une construction en briques ou un duel amical au sabre !"
            )
    return True, None


# ── Effet DSP Droïde (Bip-Boup + légère modulation robotique claire) ──────────

def _make_droid_chirp(sample_rate: int = 24000) -> np.ndarray:
    """Synthétise un petit 'bip-boup' joyeux de droïde avant la réplique de BRIK-2."""
    parts = []
    notes = [(980.0, 1480.0, 0.085), (0.0, 0.0, 0.035), (1320.0, 860.0, 0.095), (0.0, 0.0, 0.05)]
    for f0, f1, dur in notes:
        n = int(sample_rate * dur)
        if f0 <= 0.0:
            parts.append(np.zeros(n, dtype=np.float32))
        else:
            t = np.linspace(0.0, dur, n, endpoint=False, dtype=np.float32)
            freq = np.linspace(f0, f1, n, dtype=np.float32)
            phase = 2.0 * np.pi * np.cumsum(freq) / sample_rate
            env = np.maximum(0.0, np.sin(np.pi * np.linspace(0.0, 1.0, n, dtype=np.float32))) ** 0.7
            parts.append(0.28 * env * np.sin(phase))
    return np.concatenate(parts)


def apply_pitch_shift_wav(wav_bytes: bytes, ratio: float = 1.0) -> bytes:
    """Ajuste légèrement le timbre (rééchantillonnage doux) pour distinguer les personnages en repli SAPI."""
    if abs(ratio - 1.0) < 0.02:
        return wav_bytes
    with wave.open(io.BytesIO(wav_bytes), "rb") as wf:
        sr = wf.getframerate()
        nch = wf.getnchannels()
        sw = wf.getsampwidth()
        raw = wf.readframes(wf.getnframes())
    if sw != 2 or not raw:
        return wav_bytes
    pcm = np.frombuffer(raw, dtype=np.int16).astype(np.float32) / 32768.0
    if nch > 1:
        pcm = pcm.reshape(-1, nch).mean(axis=1)
    n_out = max(1, int(len(pcm) / ratio))
    x_old = np.linspace(0.0, 1.0, len(pcm), dtype=np.float32)
    x_new = np.linspace(0.0, 1.0, n_out, dtype=np.float32)
    shifted = np.interp(x_new, x_old, pcm).astype(np.float32)
    out_i16 = (np.clip(np.nan_to_num(shifted), -0.98, 0.98) * 32767.0).astype(np.int16)
    buf = io.BytesIO()
    with wave.open(buf, "wb") as wf_out:
        wf_out.setnchannels(1)
        wf_out.setsampwidth(2)
        wf_out.setframerate(sr)
        wf_out.writeframes(out_i16.tobytes())
    return buf.getvalue()


def apply_droid_dsp_wav(wav_bytes: bytes) -> bytes:
    """Ajoute le bip-boup + timbre robotique léger tout en gardant le français très clair."""
    with wave.open(io.BytesIO(wav_bytes), "rb") as wf:
        sr = wf.getframerate()
        nch = wf.getnchannels()
        sw = wf.getsampwidth()
        raw = wf.readframes(wf.getnframes())

    if sw != 2:
        return wav_bytes

    pcm = np.frombuffer(raw, dtype=np.int16).astype(np.float32) / 32768.0
    if nch > 1:
        pcm = pcm.reshape(-1, nch).mean(axis=1)

    t = np.arange(len(pcm), dtype=np.float32) / float(sr)
    # Légère modulation en anneau (18% robotique + 82% voix claire)
    carrier = np.sin(2.0 * np.pi * 165.0 * t)
    robot = 0.82 * pcm + 0.18 * (pcm * carrier)
    chirp = _make_droid_chirp(sr)
    out = np.clip(np.nan_to_num(np.concatenate([chirp, robot])), -0.98, 0.98)
    out_i16 = (out * 32767.0).astype(np.int16)

    buf = io.BytesIO()
    with wave.open(buf, "wb") as wf_out:
        wf_out.setnchannels(1)
        wf_out.setsampwidth(2)
        wf_out.setframerate(sr)
        wf_out.writeframes(out_i16.tobytes())
    return buf.getvalue()


def wav_duration_sec(wav_path: Path) -> float:
    try:
        with wave.open(str(wav_path), "rb") as wf:
            return round(wf.getnframes() / float(max(1, wf.getframerate())), 2)
    except Exception:
        return 3.0


# ── Synthèse Vocale (Google Cloud TTS -> Windows SAPI5 offline) ───────────────

def _mp3_bytes_to_wav24k(mp3_bytes: bytes, target_sr: int = 24000) -> Optional[bytes]:
    """Décode des octets MP3 en WAV PCM 16-bit mono 24 kHz via PyAV (sans besoin de ffmpeg.exe)."""
    try:
        import av  # type: ignore

        container = av.open(io.BytesIO(mp3_bytes), format="mp3")
        resampler = av.AudioResampler(format="s16", layout="mono", rate=target_sr)
        chunks: List[bytes] = []
        for frame in container.decode(audio=0):
            for rf in resampler.resample(frame):
                chunks.append(rf.to_ndarray().tobytes())
        container.close()
        pcm = b"".join(chunks)
        if len(pcm) < 512:
            return None
        buf = io.BytesIO()
        with wave.open(buf, "wb") as wf:
            wf.setnchannels(1)
            wf.setsampwidth(2)
            wf.setframerate(target_sr)
            wf.writeframes(pcm)
        return buf.getvalue()
    except Exception:
        return None


def _tts_edge_neural(text: str, profile: Dict[str, Any]) -> Optional[bytes]:
    """Synthèse neurale française Edge-TTS (comme liaspeaking/_tts_edge.py) -> WAV 24 kHz."""
    if not (importlib.util.find_spec("edge_tts") and importlib.util.find_spec("av")):
        return None
    try:
        import edge_tts  # type: ignore

        async def _collect() -> bytes:
            comm = edge_tts.Communicate(
                text=text,
                voice=profile["edge_voice"],
                rate=profile.get("edge_rate", "+0%"),
                pitch=profile.get("edge_pitch", "+0Hz"),
            )
            audio = bytearray()
            async for chunk in comm.stream():
                if chunk.get("type") == "audio":
                    audio.extend(chunk["data"])
            return bytes(audio)

        mp3_bytes = asyncio.run(_collect())
        if not mp3_bytes:
            return None
        return _mp3_bytes_to_wav24k(mp3_bytes, target_sr=24000)
    except Exception:
        return None


def _tts_google_cloud(text: str, profile: Dict[str, Any], api_key: str) -> Optional[bytes]:
    url = f"https://texttospeech.googleapis.com/v1/text:synthesize?key={api_key}"
    payload = {
        "input": {"text": text},
        "voice": {"languageCode": "fr-FR", "name": profile["google_voice"]},
        "audioConfig": {
            "audioEncoding": "LINEAR16",
            "sampleRateHertz": 24000,
            "speakingRate": profile["google_rate"],
            "pitch": profile["google_pitch"],
        },
    }
    req = urllib.request.Request(
        url,
        data=json.dumps(payload).encode("utf-8"),
        headers={"Content-Type": "application/json"},
        method="POST",
    )
    try:
        with urllib.request.urlopen(req, timeout=12) as resp:
            data = json.loads(resp.read().decode("utf-8"))
        b64 = data.get("audioContent")
        if b64:
            return base64.b64decode(b64)
    except Exception:
        return None
    return None


def _tts_windows_sapi(text: str, out_wav: Path, rate: int = 1) -> bool:
    """Repli 100 % hors-ligne via Windows System.Speech (voix française système si présente)."""
    if os.name != "nt":
        return False
    ps = (
        "Add-Type -AssemblyName System.Speech; "
        "$s = New-Object System.Speech.Synthesis.SpeechSynthesizer; "
        "$v = $s.GetInstalledVoices() | Where-Object { $_.VoiceInfo.Culture.Name -like 'fr*' } | Select-Object -First 1; "
        "if ($v) { $s.SelectVoice($v.VoiceInfo.Name) }; "
        f"$s.Rate = {int(rate)}; "
        f"$s.SetOutputToWaveFile('{str(out_wav).replace(chr(39), chr(39)*2)}'); "
        f"$s.Speak('{text.replace(chr(39), chr(39)*2)}'); "
        "$s.Dispose();"
    )
    try:
        res = subprocess.run(
            ["powershell", "-NoProfile", "-Command", ps],
            capture_output=True,
            timeout=15,
            check=False,
        )
        return res.returncode == 0 and out_wav.exists() and out_wav.stat().st_size > 256
    except Exception:
        return False


def synthesize_line(
    speaker: str,
    text: str,
    out_wav: Optional[Path] = None,
    force: bool = False,
) -> Dict[str, Any]:
    """Synthétise une réplique française en fichier WAV 16-bit prêt pour Godot 4.7."""
    profile = CHARACTER_VOICE_PROFILES.get(speaker, CHARACTER_VOICE_PROFILES["leo"])
    VOICE_CACHE_DIR.mkdir(parents=True, exist_ok=True)

    if out_wav is None:
        h = hashlib.sha1(f"{speaker}|{text}".encode("utf-8")).hexdigest()[:12]
        out_wav = VOICE_CACHE_DIR / "live" / f"{speaker}_{h}.wav"
    out_wav.parent.mkdir(parents=True, exist_ok=True)

    if out_wav.exists() and out_wav.stat().st_size > 256 and not force:
        return {
            "ok": True,
            "wav_path": str(out_wav),
            "engine": "cache",
            "duration_sec": wav_duration_sec(out_wav),
            "speaker": speaker,
        }

    keys = load_local_env_keys()
    engine_used = "none"

    # 1. Edge-TTS Neural FR (hérité de liaspeaking/_tts_edge.py : 3 vraies voix françaises distinctes, gratuit !)
    wav_bytes = _tts_edge_neural(text, profile)
    if wav_bytes:
        if profile.get("droid_fx"):
            wav_bytes = apply_droid_dsp_wav(wav_bytes)
        out_wav.write_bytes(wav_bytes)
        engine_used = f"edge_tts:{profile['edge_voice']}"

    # 2. Google Cloud TTS (Neural2 / WaveNet si clé Cloud TTS autorisée)
    if engine_used == "none":
        tts_key = keys.get("GOOGLE_TTS_API_KEY") or keys.get("GOOGLE_API_KEY")
        if tts_key:
            wav_bytes = _tts_google_cloud(text, profile, tts_key)
            if wav_bytes:
                if profile.get("droid_fx"):
                    wav_bytes = apply_droid_dsp_wav(wav_bytes)
                out_wav.write_bytes(wav_bytes)
                engine_used = f"google_tts:{profile['google_voice']}"

    # 3. Repli Windows SAPI5 (100 % hors-ligne + DSP timbre/droïde pour distinguer les 3 personnages)
    if engine_used == "none":
        if _tts_windows_sapi(text, out_wav, rate=int(profile.get("sapi_rate", 1))):
            raw_wav = out_wav.read_bytes()
            raw_wav = apply_pitch_shift_wav(raw_wav, float(profile.get("sapi_pitch_ratio", 1.0)))
            if profile.get("droid_fx"):
                raw_wav = apply_droid_dsp_wav(raw_wav)
            out_wav.write_bytes(raw_wav)
            engine_used = "windows_sapi_fr_dsp"

    if engine_used == "none":
        return {"ok": False, "error": "Aucun moteur TTS disponible", "speaker": speaker}

    return {
        "ok": True,
        "wav_path": str(out_wav),
        "engine": engine_used,
        "duration_sec": wav_duration_sec(out_wav),
        "speaker": speaker,
    }


# ── Conteur IA Multi-Moteurs (Ollama local / Gemini / Mistral) ────────────────

STORY_SYSTEM_PROMPT = """Tu es le Conteur 3D de BrickTales Studio pour un enfant de 8 à 12 ans.
Transforme l'idée de l'enfant en un mini-film drôle, héroïque et 100 % bienveillant en 4 plans JSON.
Personnages disponibles :
- "leo" : Léo le Chevalier (sabre laser bleu, gentil et courageux)
- "zara" : Capitaine Zara (sabre laser rouge, agile et maline, cape rouge)
- "brik2" : BRIK-2 le Droïde (rigolo, dit parfois "Bip-boup !")

Actions autorisées : "guard", "walk", "run", "talk_bounce", "slash_diag_120", "slash_left", "block", "clash_lock", "jump_flip", "force_lift", "force_throw", "spin_attack", "bow", "cheer", "droid_spin".
Caméras autorisées : "wide_arena", "over_shoulder_leo", "over_shoulder_zara", "clash_closeup", "hero_low_angle", "bridge_tracking", "dramatic_orbit".
FX autorisés : "none", "saber_ignite", "clash_sparks", "force_grab_0_leo", "force_throw_0_at_zara", "force_grab_1_zara", "force_throw_1_at_leo", "crate_smash_2", "hyper_flash".

Réponds UNIQUEMENT avec un objet JSON valide (sans markdown) au format exact :
{
  "title": "Titre court et magique",
  "shots": [
    {
      "id": 1,
      "act": 1,
      "act_title": "Aventure Demandée",
      "speaker": "leo",
      "dialogue": "1 à 2 phrases courtes en français facile à prononcer !",
      "duration_sec": 5.5,
      "camera": "wide_arena",
      "leo_pos": [-2.2, 0.25, 0.0],
      "leo_action": "talk_bounce",
      "leo_saber": true,
      "zara_pos": [2.2, 0.25, 0.0],
      "zara_action": "guard",
      "zara_saber": true,
      "brik2_action": "droid_spin",
      "fx": "none"
    }
  ]
}"""


def detect_available_engines() -> Dict[str, Any]:
    keys = load_local_env_keys()
    ollama_models: List[str] = []
    try:
        with urllib.request.urlopen(f"{OLLAMA_URL}/api/tags", timeout=1.5) as resp:
            data = json.loads(resp.read().decode("utf-8"))
            ollama_models = [m.get("name", "") for m in data.get("models", []) if m.get("name")]
    except Exception:
        pass
    chosen_ollama = next((m for m in PREFERRED_OLLAMA_MODELS if m in ollama_models), ollama_models[0] if ollama_models else None)
    return {
        "child_safety_filter": True,
        "edge_tts_ready": bool(importlib.util.find_spec("edge_tts") and importlib.util.find_spec("av")),
        "google_tts_ready": bool(keys.get("GOOGLE_TTS_API_KEY") or keys.get("GOOGLE_API_KEY")),
        "windows_sapi_ready": os.name == "nt",
        "ollama_ready": bool(chosen_ollama),
        "ollama_model": chosen_ollama,
        "gemini_ready": bool(keys.get("GEMINI_API_KEY") or keys.get("GOOGLE_API_KEY")),
        "mistral_ready": bool(keys.get("MISTRAL_API_KEY")),
    }


def _extract_json_block(raw: str) -> Optional[Dict[str, Any]]:
    raw = raw.strip()
    m = re.search(r"\{[\s\S]*\}", raw)
    if not m:
        return None
    try:
        obj = json.loads(m.group(0))
        if isinstance(obj, dict) and isinstance(obj.get("shots"), list) and len(obj["shots"]) >= 1:
            return obj
    except Exception:
        return None
    return None


def _ask_gemini_story(prompt: str, api_key: str) -> Tuple[Optional[Dict[str, Any]], str]:
    full = f"{STORY_SYSTEM_PROMPT}\n\nIdée de l'enfant : {prompt}"
    for model in PREFERRED_GEMINI_MODELS:
        url = f"https://generativelanguage.googleapis.com/v1beta/models/{model}:generateContent?key={api_key}"
        payload = {
            "contents": [{"parts": [{"text": full}]}],
            "generationConfig": {"temperature": 0.7, "responseMimeType": "application/json"},
        }
        req = urllib.request.Request(
            url,
            data=json.dumps(payload).encode("utf-8"),
            headers={"Content-Type": "application/json"},
            method="POST",
        )
        try:
            with urllib.request.urlopen(req, timeout=16) as resp:
                data = json.loads(resp.read().decode("utf-8"))
            txt = data["candidates"][0]["content"]["parts"][0]["text"]
            parsed = _extract_json_block(txt)
            if parsed:
                return parsed, f"gemini:{model}"
        except Exception:
            continue
    return None, "gemini:unavailable"


def _ask_mistral_story(prompt: str, api_key: str) -> Tuple[Optional[Dict[str, Any]], str]:
    url = "https://api.mistral.ai/v1/chat/completions"
    payload = {
        "model": "mistral-small-latest",
        "temperature": 0.7,
        "response_format": {"type": "json_object"},
        "messages": [
            {"role": "system", "content": STORY_SYSTEM_PROMPT},
            {"role": "user", "content": f"Idée de l'enfant : {prompt}"},
        ],
    }
    req = urllib.request.Request(
        url,
        data=json.dumps(payload).encode("utf-8"),
        headers={"Content-Type": "application/json", "Authorization": f"Bearer {api_key}"},
        method="POST",
    )
    try:
        with urllib.request.urlopen(req, timeout=16) as resp:
            data = json.loads(resp.read().decode("utf-8"))
        txt = data["choices"][0]["message"]["content"]
        parsed = _extract_json_block(txt)
        if parsed:
            return parsed, "mistral:mistral-small-latest"
    except Exception:
        pass
    return None, "mistral:unavailable"


def _ask_ollama_story(prompt: str, model: str) -> Tuple[Optional[Dict[str, Any]], str]:
    payload = {
        "model": model,
        "stream": False,
        "format": "json",
        "messages": [
            {"role": "system", "content": STORY_SYSTEM_PROMPT},
            {"role": "user", "content": f"Idée de l'enfant : {prompt}"},
        ],
    }
    req = urllib.request.Request(
        f"{OLLAMA_URL}/api/chat",
        data=json.dumps(payload).encode("utf-8"),
        headers={"Content-Type": "application/json"},
        method="POST",
    )
    try:
        with urllib.request.urlopen(req, timeout=35) as resp:
            data = json.loads(resp.read().decode("utf-8"))
        txt = data.get("message", {}).get("content", "")
        parsed = _extract_json_block(txt)
        if parsed:
            return parsed, f"ollama:{model}"
    except Exception:
        pass
    return None, "ollama:unavailable"


def _fallback_story(prompt: str) -> Dict[str, Any]:
    return {
        "title": f"Histoire : {prompt[:46]}",
        "shots": [
            {
                "id": 1, "act": 1, "act_title": "Histoire Inventée",
                "speaker": "leo",
                "dialogue": f"Super idée ! En avant pour notre nouvelle aventure : {prompt} !",
                "duration_sec": 5.0, "camera": "wide_arena",
                "leo_pos": [-2.4, 0.25, 0.0], "leo_action": "talk_bounce", "leo_saber": True,
                "zara_pos": [2.4, 0.25, 0.0], "zara_action": "guard", "zara_saber": True,
                "brik2_action": "droid_spin", "fx": "saber_ignite",
            },
            {
                "id": 2, "act": 1, "act_title": "Histoire Inventée",
                "speaker": "brik2",
                "dialogue": "Bip-boup ! J'active le pouvoir de la Force sur les caisses en briques !",
                "duration_sec": 5.2, "camera": "over_shoulder_leo",
                "leo_pos": [-2.4, 0.25, 0.2], "leo_action": "force_lift", "leo_saber": True,
                "zara_pos": [2.4, 0.25, 0.2], "zara_action": "guard", "zara_saber": True,
                "brik2_action": "cheer", "fx": "force_grab_0_leo",
            },
            {
                "id": 3, "act": 1, "act_title": "Histoire Inventée",
                "speaker": "zara",
                "dialogue": "Attention au grand saut Jedi et au coup laser diagonal !",
                "duration_sec": 5.2, "camera": "clash_closeup",
                "leo_pos": [-1.05, 0.25, 0.0], "leo_action": "slash_diag_120", "leo_saber": True,
                "zara_pos": [1.05, 0.25, 0.0], "zara_action": "jump_flip", "zara_saber": True,
                "brik2_action": "droid_spin", "fx": "force_throw_0_at_zara",
            },
            {
                "id": 4, "act": 1, "act_title": "Histoire Inventée",
                "speaker": "leo",
                "dialogue": "Mission réussie ! Bravo à toute l'équipe des briques !",
                "duration_sec": 4.8, "camera": "dramatic_orbit",
                "leo_pos": [-1.3, 0.25, 0.2], "leo_action": "cheer", "leo_saber": True,
                "zara_pos": [1.3, 0.25, 0.2], "zara_action": "cheer", "zara_saber": True,
                "brik2_action": "cheer", "fx": "hyper_flash",
            },
        ],
    }


def _sanitize_generated_story(raw_story: Dict[str, Any]) -> Dict[str, Any]:
    valid_speakers = {"leo", "zara", "brik2"}
    valid_cams = {
        "wide_arena", "over_shoulder_leo", "over_shoulder_zara",
        "clash_closeup", "hero_low_angle", "bridge_tracking", "dramatic_orbit",
    }
    valid_actions = {
        "idle", "guard", "walk", "run", "talk_bounce", "slash_diag_120", "slash_right",
        "slash_left", "overhead_strike", "block", "clash_lock", "jump_flip",
        "force_lift", "force_throw", "spin_attack", "dodge_back", "knockback",
        "bow", "cheer", "droid_spin",
    }
    clean_shots = []
    for idx, s in enumerate(raw_story.get("shots", [])[:6], start=1):
        spk = str(s.get("speaker", "leo")).lower()
        if spk not in valid_speakers:
            spk = "leo"
        dlg = str(s.get("dialogue", "En avant les héros !")).strip()
        ok, _ = check_child_safe(dlg)
        if not ok:
            dlg = "En avant pour une super aventure en briques !"
        cam = str(s.get("camera", "wide_arena"))
        if cam not in valid_cams:
            cam = "wide_arena"
        la = str(s.get("leo_action", "guard"))
        za = str(s.get("zara_action", "guard"))
        ba = str(s.get("brik2_action", "droid_spin"))
        def _clamp_pos(val: Any, fallback: List[float]) -> List[float]:
            if isinstance(val, list) and len(val) >= 3:
                try:
                    x = max(-5.5, min(5.5, float(val[0])))
                    z = max(-3.5, min(3.5, float(val[2])))
                    return [round(x, 2), 0.25, round(z, 2)]
                except Exception:
                    pass
            return fallback

        clean_shots.append({
            "id": idx,
            "act": 1,
            "act_title": str(s.get("act_title", raw_story.get("title", "Histoire Inventée"))),
            "speaker": spk,
            "dialogue": dlg,
            "duration_sec": max(3.5, min(9.0, float(s.get("duration_sec", 5.0)))),
            "camera": cam,
            "leo_pos": _clamp_pos(s.get("leo_pos"), [-1.8, 0.25, 0.0]),
            "leo_action": la if la in valid_actions else "guard",
            "leo_saber": bool(s.get("leo_saber", True)),
            "zara_pos": _clamp_pos(s.get("zara_pos"), [1.8, 0.25, 0.0]),
            "zara_action": za if za in valid_actions else "guard",
            "zara_saber": bool(s.get("zara_saber", True)),
            "brik2_action": ba if ba in valid_actions else "droid_spin",
            "fx": str(s.get("fx", "none")),
        })

    return {
        "title": str(raw_story.get("title", "Aventure BrickTales")),
        "language": "fr-FR",
        "planet_mood": "dark_hangar",
        "characters": [
            {"id": "leo", "name": "Léo le Chevalier", "archetype": "knight", "primary_color": "#1252C4", "accent_color": "#F5C724", "saber_color": "#1498FF"},
            {"id": "zara", "name": "Capitaine Zara", "archetype": "captain", "primary_color": "#D61E2A", "accent_color": "#171B24", "saber_color": "#FF1828"},
            {"id": "brik2", "name": "BRIK-2 le Droïde", "archetype": "droid", "primary_color": "#F4F6FA", "accent_color": "#1E56C5", "saber_color": "#000000"},
        ],
        "shots": clean_shots,
    }


def generate_voiced_story(prompt: str, mode: str = "auto", synthesize: bool = True) -> Dict[str, Any]:
    """Vérifie la sécurité enfant, génère une histoire JSON via LLM et synthétise les voix FR."""
    safe, refusal = check_child_safe(prompt)
    if not safe:
        return {"ok": False, "blocked": True, "reply": refusal}

    keys = load_local_env_keys()
    engines = detect_available_engines()
    story_raw: Optional[Dict[str, Any]] = None
    llm_used = "fallback"

    if mode in ("auto", "gemini") and (keys.get("GEMINI_API_KEY") or keys.get("GOOGLE_API_KEY")):
        story_raw, llm_used = _ask_gemini_story(prompt, keys.get("GEMINI_API_KEY") or keys["GOOGLE_API_KEY"])

    if story_raw is None and mode in ("auto", "mistral") and keys.get("MISTRAL_API_KEY"):
        story_raw, llm_used = _ask_mistral_story(prompt, keys["MISTRAL_API_KEY"])

    if story_raw is None and mode in ("auto", "local") and engines.get("ollama_model"):
        story_raw, llm_used = _ask_ollama_story(prompt, str(engines["ollama_model"]))

    if story_raw is None:
        story_raw = _fallback_story(prompt)
        llm_used = "deterministic_fallback"

    story = _sanitize_generated_story(story_raw)

    tts_engines = set()
    if synthesize:
        for shot in story["shots"]:
            res = synthesize_line(shot["speaker"], shot["dialogue"])
            if res.get("ok"):
                shot["audio_path"] = res["wav_path"]
                # Ajuste la durée du plan pour laisser toute la phrase se terminer proprement
                shot["duration_sec"] = round(max(float(shot["duration_sec"]), float(res["duration_sec"]) + 0.9), 1)
                tts_engines.add(res["engine"])

    return {
        "ok": True,
        "llm_engine": llm_used,
        "tts_engines": sorted(tts_engines),
        "story": story,
    }


def prerender_story_voices(story_json_path: Path, out_subdir: str = "duel_3min") -> List[Dict[str, Any]]:
    """Pré-génère tous les fichiers WAV français pour une lecture instantanée à 0 ms dans Godot."""
    data = json.loads(story_json_path.read_text(encoding="utf-8"))
    out_dir = VOICE_CACHE_DIR / out_subdir
    out_dir.mkdir(parents=True, exist_ok=True)
    results = []
    for shot in data.get("shots", []):
        sid = int(shot["id"])
        wav_path = out_dir / f"shot_{sid:02d}.wav"
        res = synthesize_line(shot["speaker"], shot["dialogue"], out_wav=wav_path)
        res["shot_id"] = sid
        results.append(res)
        print(
            f"[VOICE {sid:02d}] {shot['speaker']:5s} -> {res.get('engine', 'err'):28s} "
            f"({res.get('duration_sec', 0):.2f}s) | {shot['dialogue'][:48]}"
        )
    return results
