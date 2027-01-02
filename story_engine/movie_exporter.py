"""BrickTales Studio — Studio de Court-Métrage Vocal & Exporteur MP4 (Étape 6).

Fonctionnalités 100 % autonomes (PyAV + NumPy, zéro `ffmpeg.exe` requis) :
1. `build_movie_storyboard(prompt)` : transforme une idée dictée à la voix par l'enfant
   en un storyboard multi-plans utilisant le catalogue 100 personnages & 10 grandes scènes,
   avec filtrage enfant strict et synthèse des voix françaises HD pour chaque plan.
2. `mux_movie_mp4(frames_dir, storyboard, out_mp4)` : assemble les images 3D rendues par
   Godot + les voix françaises HD + une petite bande-son cinématographique originale libre
   en un vrai film `.mp4` (H.264 + AAC 44.1 kHz stéréo) lisible partout en famille !

Usage CLI :
    python story_engine/movie_exporter.py --create "Un pirate et Émile trouvent un trésor"
    python story_engine/movie_exporter.py --export-mp4 renders/movies/mon_film/storyboard.json
"""

from __future__ import annotations

import argparse
import json
import math
import re
import sys
import time
from pathlib import Path
from typing import Any, Dict, List, Optional

import av
import numpy as np
from PIL import Image

sys.path.insert(0, str(Path(__file__).resolve().parent))
import catalog_resolver  # noqa: E402
import voice_bridge  # noqa: E402

ROOT_DIR = Path(__file__).resolve().parent.parent
MOVIES_DIR = ROOT_DIR / "renders" / "movies"


def _slugify(text: str) -> str:
    s = re.sub(r"[^a-zA-Z0-9]+", "_", text.lower()).strip("_")
    return (s[:36] or "mon_film_briques") + "_" + str(int(time.time()) % 10000)


def _decode_audio_mono_44k(audio_path: Path) -> np.ndarray:
    """Décode n'importe quel MP3/WAV en float32 mono 44100 Hz via PyAV."""
    if not audio_path.is_file():
        return np.zeros(0, dtype=np.float32)
    try:
        container = av.open(str(audio_path))
        resampler = av.AudioResampler(format="fltp", layout="mono", rate=44100)
        chunks: List[np.ndarray] = []
        for frame in container.decode(audio=0):
            for out_f in resampler.resample(frame):
                arr = out_f.to_ndarray()
                chunks.append(arr[0].astype(np.float32))
        container.close()
        if not chunks:
            return np.zeros(0, dtype=np.float32)
        return np.concatenate(chunks)
    except Exception:
        return np.zeros(0, dtype=np.float32)


def _synth_gentle_bgm(duration_sec: float, sr: int = 44100) -> np.ndarray:
    """Petite musique d'aventure originale 100 % libre (accords doux synthétisés)."""
    n = max(1, int(duration_sec * sr))
    t = np.arange(n, dtype=np.float32) / float(sr)
    # Progression joyeuse Do - Sol - Lam - Fa (en Hz)
    chords = [
        (261.63, 329.63, 392.00),
        (196.00, 246.94, 392.00),
        (220.00, 261.63, 329.63),
        (174.61, 220.00, 349.23),
    ]
    bar_len = 2.0
    sig = np.zeros(n, dtype=np.float32)
    for idx in range(int(math.ceil(duration_sec / bar_len))):
        i0 = int(idx * bar_len * sr)
        i1 = min(n, int((idx + 1) * bar_len * sr))
        if i0 >= i1:
            break
        lt = t[i0:i1] - idx * bar_len
        env = np.minimum(1.0, lt / 0.15) * np.minimum(1.0, np.maximum(0.0, (bar_len - lt) / 0.25))
        f1, f2, f3 = chords[idx % len(chords)]
        pad = (np.sin(2.0 * np.pi * f1 * lt) + 0.7 * np.sin(2.0 * np.pi * f2 * lt) + 0.5 * np.sin(2.0 * np.pi * f3 * lt)) / 3.0
        arp_freq = (f1, f2, f3, f2)[int(idx) % 4] * 2.0
        arp = 0.25 * np.sin(2.0 * np.pi * arp_freq * lt) * np.exp(-2.2 * (lt % 0.5))
        sig[i0:i1] = (pad + arp) * env * 0.085
    # Fondu entrée/sortie doux
    fade = min(int(0.5 * sr), n // 4)
    if fade > 0:
        sig[:fade] *= np.linspace(0.0, 1.0, fade, dtype=np.float32)
        sig[-fade:] *= np.linspace(1.0, 0.0, fade, dtype=np.float32)
    return sig


def build_movie_storyboard(prompt: str, synthesize: bool = True) -> Dict[str, Any]:
    """Construit un court-métrage multi-plans à partir d'une idée vocale d'enfant."""
    cleaned = prompt.strip() or "Léo le Chevalier et Capitaine Zara explorent la galaxie des briques !"
    safe, refusal = voice_bridge.check_child_safe(cleaned)
    if not safe:
        return {"ok": False, "blocked": True, "error": refusal}

    resolved = catalog_resolver.resolve_voice_prompt(cleaned, max_chars=3)
    primary_scene = resolved["scene"]
    chars = resolved["characters"]
    if len(chars) < 2:
        all_chars, _ = catalog_resolver.load_catalog()
        chars = (chars + all_chars)[:2]

    h1 = chars[0]
    h2 = chars[1]
    h3 = chars[2] if len(chars) >= 3 else h1

    _, all_scenes = catalog_resolver.load_catalog()
    second_scene = primary_scene
    for sc in all_scenes:
        if sc["id"] != primary_scene["id"]:
            second_scene = sc
            break

    slug = _slugify(cleaned)
    movie_dir = MOVIES_DIR / slug
    voices_dir = movie_dir / "voices"
    movie_dir.mkdir(parents=True, exist_ok=True)
    voices_dir.mkdir(parents=True, exist_ok=True)

    # Scénario structuré en 4 plans cinématiques adaptés aux héros & scènes choisis
    short_idea = cleaned[:95]
    raw_shots: List[Dict[str, Any]] = [
        {
            "id": 1,
            "scene_id": primary_scene["id"],
            "scene_name": primary_scene["name"],
            "hero1_id": h1["id"],
            "hero2_id": h2["id"],
            "speaker_slot": "hero1",
            "speaker_name": h1["name"],
            "voice_role": h1.get("voice_role", "leo"),
            "action_hero1": "hero_super_pose",
            "action_hero2": "guard",
            "camera": "wide_establishing",
            "duration_sec": 3.5,
            "dialogue": f"Bienvenue dans {primary_scene['name']} ! Aujourd'hui : {short_idea}",
        },
        {
            "id": 2,
            "scene_id": primary_scene["id"],
            "scene_name": primary_scene["name"],
            "hero1_id": h1["id"],
            "hero2_id": h2["id"],
            "speaker_slot": "hero2",
            "speaker_name": h2["name"],
            "voice_role": h2.get("voice_role", "zara"),
            "action_hero1": "slash_diag_120",
            "action_hero2": "block",
            "camera": "action_orbit",
            "duration_sec": 3.5,
            "dialogue": f"En garde {h1['name'].split()[0]} ! Montrons nos plus beaux mouvements en briques !",
        },
        {
            "id": 3,
            "scene_id": primary_scene["id"],
            "scene_name": primary_scene["name"],
            "hero1_id": h1["id"],
            "hero2_id": h2["id"],
            "speaker_slot": "hero1",
            "speaker_name": h1["name"],
            "voice_role": h1.get("voice_role", "leo"),
            "action_hero1": "force_lift",
            "action_hero2": "jump_flip",
            "camera": "hero_closeup",
            "duration_sec": 3.5,
            "dialogue": "Attention, j'active le super pouvoir des briques et un grand saut héroïque !",
        },
        {
            "id": 4,
            "scene_id": primary_scene["id"],
            "scene_name": primary_scene["name"],
            "hero1_id": h1["id"],
            "hero2_id": h3["id"],
            "speaker_slot": "hero2",
            "speaker_name": h3["name"],
            "voice_role": h3.get("voice_role", "brik2"),
            "action_hero1": "super_genial_dance",
            "action_hero2": "cheer",
            "camera": "panoramic_finale",
            "duration_sec": 3.5,
            "dialogue": "Mission accomplie ! Tout est super génial dans BrickTales Studio !",
        },
    ]

    for shot in raw_shots:
        audio_path = ""
        if synthesize:
            tts = voice_bridge.synthesize_line(
                shot["voice_role"],
                shot["dialogue"],
            )
            if tts.get("ok"):
                audio_path = str(tts.get("wav_path", ""))
                # Adapte la durée du plan à la durée réelle de la voix (+ 0.6s de respiration)
                samples = _decode_audio_mono_44k(Path(audio_path))
                if len(samples) > 4410:
                    shot["duration_sec"] = round(max(2.6, min(6.5, len(samples) / 44100.0 + 0.6)), 2)
        shot["audio_path"] = audio_path

    storyboard = {
        "ok": True,
        "slug": slug,
        "title": f"Court-Métrage : {cleaned[:54]}",
        "prompt": cleaned,
        "movie_dir": str(movie_dir),
        "primary_scene": primary_scene,
        "secondary_scene": second_scene,
        "cast": [h1, h2, h3],
        "shots": raw_shots,
        "total_duration_sec": round(sum(float(s["duration_sec"]) for s in raw_shots), 2),
    }
    sb_path = movie_dir / "storyboard.json"
    sb_path.write_text(json.dumps(storyboard, indent=2, ensure_ascii=False), encoding="utf-8")
    storyboard["storyboard_path"] = str(sb_path)
    return storyboard


def mux_movie_mp4(
    frames_dir: Path,
    storyboard: Dict[str, Any],
    out_mp4: Path,
    fps: int = 24,
) -> Dict[str, Any]:
    """Assemble frames PNG + voix françaises HD + bande-son douce en un MP4 H.264 + AAC."""
    frames = sorted(frames_dir.glob("frame_*.png"))
    if not frames:
        return {"ok": False, "error": f"Aucune image trouvée dans {frames_dir}"}

    first = Image.open(frames[0]).convert("RGB")
    w, h = first.size
    w -= w % 2
    h -= h % 2

    sr = 44100
    total_video_sec = len(frames) / float(fps)
    mix = _synth_gentle_bgm(total_video_sec, sr=sr)

    # Pose chaque piste vocale de plan au bon timestamp sur la timeline audio
    cursor_sec = 0.0
    for shot in storyboard.get("shots", []):
        ap = str(shot.get("audio_path", ""))
        dur = float(shot.get("duration_sec", 3.0))
        if ap and Path(ap).is_file():
            voice_sig = _decode_audio_mono_44k(Path(ap))
            if len(voice_sig) > 0:
                start_idx = int(cursor_sec * sr)
                end_idx = min(len(mix), start_idx + len(voice_sig))
                if start_idx < len(mix) and end_idx > start_idx:
                    seg_len = end_idx - start_idx
                    # Ducking léger de la musique pendant la voix
                    mix[start_idx:end_idx] = mix[start_idx:end_idx] * 0.45 + voice_sig[:seg_len] * 0.92
        cursor_sec += dur

    # Limiteur doux anti-clipping
    mix = np.tanh(mix * 1.05).astype(np.float32)

    out_mp4.parent.mkdir(parents=True, exist_ok=True)
    container = av.open(str(out_mp4), mode="w")

    vstream = container.add_stream("h264", rate=fps)
    vstream.width = w
    vstream.height = h
    vstream.pix_fmt = "yuv420p"
    vstream.options = {"crf": "21", "preset": "fast"}

    astream = container.add_stream("aac", rate=sr)
    astream.layout = "stereo"
    astream.bit_rate = 128000

    # 1. Encodage vidéo
    for fp in frames:
        im = Image.open(fp).convert("RGB")
        if im.size != (w, h):
            im = im.resize((w, h), Image.Resampling.LANCZOS)
        vf = av.VideoFrame.from_ndarray(np.asarray(im), format="rgb24")
        for pkt in vstream.encode(vf):
            container.mux(pkt)
    for pkt in vstream.encode():
        container.mux(pkt)

    # 2. Encodage audio stéréo AAC par blocs de 1024 échantillons
    chunk_size = 1024
    pts = 0
    for i in range(0, len(mix), chunk_size):
        mono = mix[i : i + chunk_size]
        if len(mono) < chunk_size:
            mono = np.pad(mono, (0, chunk_size - len(mono)))
        stereo = np.stack([mono, mono], axis=0)  # shape (2, N) fltp
        af = av.AudioFrame.from_ndarray(stereo, format="fltp", layout="stereo")
        af.sample_rate = sr
        af.pts = pts
        pts += chunk_size
        for pkt in astream.encode(af):
            container.mux(pkt)
    for pkt in astream.encode():
        container.mux(pkt)

    container.close()
    size_kb = round(out_mp4.stat().st_size / 1024.0, 1)
    return {
        "ok": True,
        "mp4_path": str(out_mp4),
        "frames": len(frames),
        "fps": fps,
        "duration_sec": round(total_video_sec, 2),
        "size_kb": size_kb,
    }


def main() -> int:
    parser = argparse.ArgumentParser(description="BrickTales Studio — Exporteur Court-Métrage MP4")
    parser.add_argument("--create", type=str, help="Crée un storyboard JSON + voix HD depuis un prompt")
    parser.add_argument("--export-mp4", type=str, help="Chemin du storyboard.json à muxer en MP4")
    parser.add_argument("--fps", type=int, default=24)
    parser.add_argument("--self-test", action="store_true")
    args = parser.parse_args()

    if args.self_test:
        sb = build_movie_storyboard("Un pirate et Léo découvrent un trésor sur l'île des briques !", synthesize=False)
        assert sb["ok"] and len(sb["shots"]) == 4
        print(f"[MOVIE-SELFTEST] Storyboard OK : {sb['title']} ({len(sb['shots'])} plans, {sb['total_duration_sec']}s)")
        return 0

    if args.create:
        sb = build_movie_storyboard(args.create, synthesize=True)
        print(json.dumps(sb, indent=2, ensure_ascii=False))
        return 0 if sb.get("ok") else 1

    if args.export_mp4:
        sb_path = Path(args.export_mp4)
        sb = json.loads(sb_path.read_text(encoding="utf-8"))
        movie_dir = sb_path.parent
        frames_dir = movie_dir / "frames"
        out_mp4 = movie_dir / f"{sb.get('slug', 'bricktales_film')}.mp4"
        res = mux_movie_mp4(frames_dir, sb, out_mp4, fps=args.fps)
        print(json.dumps(res, indent=2, ensure_ascii=False))
        return 0 if res.get("ok") else 1

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
