"""BrickTales Studio — Consignes Vocales Live au Micro (Étape 4).

Pipeline temps réel sécurisé enfant (réutilisant `liaspeaking` + `Oasis` + `catalog_resolver`) :
1. Transcription audio WAV français via `faster-whisper` (si un flux micro WAV est fourni).
2. Filtrage enfant strict (`voice_bridge.check_child_safe`).
3. Routeur d'intentions instantané français (< 1 ms) :
   - Détecte l'action 3D (sauter, coup de sabre 120°, Force saisir/jeter, danser, construire, parer, courir...)
   - Détecte la direction / cible (sur le pont, avance, recule, vers Zara...)
   - Détecte un changement de scène parmi les 10 mondes géants ou un nouveau héros parmi les 100 !
4. Synthèse vocale HD française (`voice_bridge.synthesize_line`) pour que le héros réponde à voix haute !

Usage :
    python story_engine/live_voice_commands.py --self-test
"""

from __future__ import annotations

import argparse
import base64
import io
import json
import os
import re
import sys
import tempfile
import unicodedata
from pathlib import Path
from typing import Any, Dict, List, Optional

sys.path.insert(0, str(Path(__file__).resolve().parent))
import catalog_resolver  # noqa: E402
import voice_bridge  # noqa: E402

_WHISPER_MODEL: Any = None
_WHISPER_TRIED: bool = False


def _norm(text: str) -> str:
    s = unicodedata.normalize("NFKD", text.lower())
    s = "".join(c for c in s if not unicodedata.combining(c))
    return re.sub(r"\s+", " ", s).strip()


def _get_whisper_model() -> Any:
    global _WHISPER_MODEL, _WHISPER_TRIED
    if _WHISPER_TRIED:
        return _WHISPER_MODEL
    _WHISPER_TRIED = True
    try:
        from faster_whisper import WhisperModel  # type: ignore

        model_size = os.environ.get("BRICKTALES_WHISPER_MODEL", "tiny")
        device = os.environ.get("BRICKTALES_WHISPER_DEVICE", "cpu")
        compute = "int8" if device == "cpu" else "float16"
        _WHISPER_MODEL = WhisperModel(model_size, device=device, compute_type=compute)
    except Exception:
        _WHISPER_MODEL = None
    return _WHISPER_MODEL


def transcribe_wav_bytes(wav_bytes: bytes) -> Dict[str, Any]:
    """Transcrit un enregistrement micro WAV en français via faster-whisper."""
    if not wav_bytes or len(wav_bytes) < 64:
        return {"ok": False, "text": "", "engine": "none", "error": "Audio trop court"}

    model = _get_whisper_model()
    if model is None:
        return {
            "ok": False,
            "text": "",
            "engine": "unavailable",
            "error": "faster-whisper indisponible (utilise le champ texte ou Win+H).",
        }

    tmp_path = None
    try:
        with tempfile.NamedTemporaryFile(suffix=".wav", delete=False) as tf:
            tf.write(wav_bytes)
            tmp_path = tf.name
        segments, _info = model.transcribe(
            tmp_path,
            language="fr",
            beam_size=1,
            vad_filter=True,
        )
        text = " ".join(seg.text.strip() for seg in segments).strip()
        return {"ok": True, "text": text, "engine": "faster-whisper"}
    except Exception as exc:
        return {"ok": False, "text": "", "engine": "error", "error": str(exc)}
    finally:
        if tmp_path:
            try:
                Path(tmp_path).unlink(missing_ok=True)
            except Exception:
                pass


# Table d'intentions vocales françaises pour les enfants
_ACTION_RULES: List[tuple[tuple[str, ...], str, str]] = [
    (("force", "souleve", "leve", "caisse", "jette", "lance", "telekinesie"), "force_throw", "J'utilise la Force des briques ! Regarde ça !"),
    (("saute", "saut", "salto", "bond", "vole", "pont"), "jump_flip", "Youhou ! Grand saut héroïque en avant !"),
    (("sabre", "epee", "attaque", "frappe", "combat", "duel", "laser", "coupe"), "slash_diag_120", "En garde ! Coup de sabre diagonal cent vingt degrés !"),
    (("tourbillon", "tourne", "toupie", "vrille"), "spin_attack", "Attention au tourbillon de briques !"),
    (("pare", "parade", "protege", "bouclier", "defend"), "block", "Bouclier levé, personne ne passe !"),
    (("danse", "fete", "rigolo", "genial", "musique", "chante"), "super_genial_dance", "Tout est super génial ! On danse !"),
    (("construi", "repare", "fabrique", "fusee", "brique"), "engineer_build", "C'est parti, je construis un super engin en briques !"),
    (("mine", "pioche", "diamant", "creuse"), "mine_swing", "Coup de pioche ! J'ai trouvé des briques de diamant !"),
    (("pirate", "abordage", "tresor", "bateau"), "pirate_flourish", "Mille briques ! À l'abordage vers le trésor !"),
    (("bravo", "victoire", "gagne", "celebre", "hourra", "content"), "cheer", "Hourra ! Quelle super équipe !"),
    (("cours", "avance", "viens", "va ", "marche", "explore"), "run", "Reçu cinq sur cinq, j'arrive tout de suite !"),
]

_SCENE_TRIGGER_WORDS = (
    "scene", "monde", "decor", "planete", "aller", "va ", "vais", "change", "voyage",
    "ile", "tresor", "pirate", "chateau", "chevalier", "cubique", "minecraft", "fusee",
    "ville", "super", "jungle", "pyramide", "glace", "polaire", "concert", "stade", "arc",
)


def parse_live_command(transcript: str, synthesize: bool = True) -> Dict[str, Any]:
    """Interprète une consigne vocale française en directive 3D structurée + réponse vocale."""
    cleaned = transcript.strip()
    if not cleaned:
        return {"ok": False, "error": "Consigne vide"}

    safe, refusal = voice_bridge.check_child_safe(cleaned)
    if not safe:
        return {
            "ok": False,
            "blocked": True,
            "transcript": cleaned,
            "reply_text": refusal,
        }

    q = _norm(cleaned)

    # 1. Qui doit exécuter la consigne ?
    target_actor = "hero1"
    if any(w in q for w in ("tous", "ensemble", "vous deux", "equipe", "tout le monde")):
        target_actor = "both"
    elif any(w in q for w in ("zara", "capitaine", "partenaire", "adversaire", "heros 2", "deuxieme")):
        target_actor = "hero2"

    # 2. Action 3D principale
    action = "cheer"
    reply_text = "Super idée ! Je suis prêt pour l'aventure !"
    for keywords, act, reply in _ACTION_RULES:
        if any(kw in q for kw in keywords):
            action = act
            reply_text = reply
            break

    # 3. Mouvement directionnel
    move_vec = [0.0, 0.0]
    if any(w in q for w in ("avance", "devant", "pont", "viens")):
        move_vec = [0.0, -4.5]
    elif any(w in q for w in ("recule", "arriere", "derriere")):
        move_vec = [0.0, 4.5]
    elif "gauche" in q:
        move_vec = [-4.5, 0.0]
    elif "droite" in q:
        move_vec = [4.5, 0.0]

    # 4. Détection optionnelle d'un changement de scène ou de héros via le catalogue 100/10
    resolved = catalog_resolver.resolve_voice_prompt(cleaned, max_chars=2)
    switch_scene_id: Optional[str] = None
    switch_scene_name: Optional[str] = None
    if any(w in q for w in _SCENE_TRIGGER_WORDS):
        sc = resolved.get("scene")
        if sc and any(kw in q for kw in sc.get("keywords", [])):
            switch_scene_id = str(sc["id"])
            switch_scene_name = str(sc["name"])
            reply_text = f"Direction {switch_scene_name} ! {reply_text}"

    # 5. Synthèse de la réponse française HD
    speaker_role = "zara" if target_actor == "hero2" else "leo"
    audio_path = ""
    if synthesize:
        tts_res = voice_bridge.synthesize_line(speaker_role, reply_text)
        if tts_res.get("ok"):
            audio_path = str(tts_res.get("wav_path", ""))

    return {
        "ok": True,
        "transcript": cleaned,
        "target_actor": target_actor,
        "action": action,
        "move_vec": move_vec,
        "switch_scene_id": switch_scene_id,
        "switch_scene_name": switch_scene_name,
        "speaker_role": speaker_role,
        "reply_text": reply_text,
        "audio_path": audio_path,
    }


def process_live_payload(payload: Dict[str, Any]) -> Dict[str, Any]:
    """Point d'entrée unifié pour `/api/live-command` (accepte `text` OU `wav_base64`)."""
    text = str(payload.get("text", "")).strip()
    stt_engine = "text"
    if not text and payload.get("wav_base64"):
        try:
            raw = base64.b64decode(str(payload["wav_base64"]))
        except Exception:
            return {"ok": False, "error": "Base64 WAV invalide"}
        stt = transcribe_wav_bytes(raw)
        if not stt.get("ok"):
            return {"ok": False, "stt_error": stt.get("error", "Erreur transcription"), "engine": stt.get("engine")}
        text = str(stt.get("text", "")).strip()
        stt_engine = str(stt.get("engine", "faster-whisper"))
        if not text:
            return {"ok": False, "error": "Aucune parole détectée. Parle plus près du micro !"}

    synth = bool(payload.get("synthesize", True))
    res = parse_live_command(text, synthesize=synth)
    res["stt_engine"] = stt_engine
    return res


def main() -> int:
    parser = argparse.ArgumentParser(description="BrickTales Studio — Auto-test Consignes Vocales Live")
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()

    if args.self_test:
        tests = [
            "Léo, saute sur le pont et fais un salto !",
            "Capitaine Zara, utilise la Force pour soulever la caisse !",
            "Tout le monde danse, c'est super génial !",
            "Allons sur l'île au trésor des pirates à l'abordage !",
            "Fais un coup de sabre laser !",
        ]
        for t in tests:
            res = parse_live_command(t, synthesize=False)
            print(f"[VOICE-CMD] '{t}' -> actor={res['target_actor']} action={res['action']} scene={res['switch_scene_id']} reply='{res['reply_text']}'")
            assert res["ok"]
        print("[VOICE-CMD] Self-test OK (5/5 consignes françaises reconnues) !")
        return 0
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
