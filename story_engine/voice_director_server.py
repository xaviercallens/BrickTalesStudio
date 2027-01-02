"""BrickTales Studio — Serveur Local Voix Françaises & Conteur IA (HTTP 127.0.0.1:8745).

Zéro dépendance externe (stdlib Python + numpy) :
- GET  /api/health     -> État des moteurs TTS/LLM & sécurité enfant (aucune clé exposée)
- POST /api/speak      -> {"speaker": "leo|zara|brik2", "text": "..."} -> WAV français
- POST /api/story      -> {"prompt": "...", "engine": "auto|local|gemini|mistral"} -> Scénario JSON + WAV
- POST /api/prerender  -> Pré-génère les 27 répliques de duel_3min.json

Usage :
    python story_engine/voice_director_server.py
    python story_engine/voice_director_server.py --prerender-duel
"""

from __future__ import annotations

import argparse
import json
import os
import sys
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
sys.path.insert(0, str(Path(__file__).resolve().parent.parent / "world_genie"))
import genie_world_bridge  # noqa: E402
import live_voice_commands  # noqa: E402
import movie_exporter  # noqa: E402
import voice_bridge  # noqa: E402

HOST = "127.0.0.1"
PORT = int(os.environ.get("BRICKTALES_VOICE_PORT", "8745"))


class VoiceDirectorHandler(BaseHTTPRequestHandler):
    def log_message(self, fmt: str, *args: object) -> None:
        print(f"[VOICE-SRV] {self.address_string()} - {fmt % args}", flush=True)

    def _send_json(self, payload: dict, status: int = 200) -> None:
        body = json.dumps(payload, ensure_ascii=False).encode("utf-8")
        self.send_response(status)
        self.send_header("Content-Type", "application/json; charset=utf-8")
        self.send_header("Content-Length", str(len(body)))
        self.send_header("Access-Control-Allow-Origin", "*")
        self.end_headers()
        self.wfile.write(body)

    def _read_json(self) -> dict:
        length = int(self.headers.get("Content-Length", "0"))
        if length <= 0:
            return {}
        raw = self.rfile.read(length).decode("utf-8", errors="ignore")
        try:
            return json.loads(raw)
        except Exception:
            return {}

    def do_GET(self) -> None:
        if self.path == "/api/health":
            self._send_json({
                "status": "ok",
                "service": "BrickTales Voice & Story Director",
                "engines": voice_bridge.detect_available_engines(),
            })
            return
        self._send_json({"error": "Not found"}, status=404)

    def do_POST(self) -> None:
        data = self._read_json()

        if self.path == "/api/speak":
            speaker = str(data.get("speaker", "leo"))
            text = str(data.get("text", "")).strip()
            if not text:
                self._send_json({"ok": False, "error": "Texte vide"}, status=400)
                return
            safe, refusal = voice_bridge.check_child_safe(text)
            if not safe:
                self._send_json({"ok": False, "blocked": True, "reply": refusal}, status=200)
                return
            res = voice_bridge.synthesize_line(speaker, text)
            self._send_json(res, status=200 if res.get("ok") else 500)
            return

        if self.path == "/api/story":
            prompt = str(data.get("prompt", "")).strip()
            mode = str(data.get("engine", "auto")).strip()
            if not prompt:
                self._send_json({"ok": False, "error": "Prompt vide"}, status=400)
                return
            res = voice_bridge.generate_voiced_story(prompt, mode=mode, synthesize=True)
            self._send_json(res, status=200)
            return

        if self.path == "/api/prerender":
            duel_path = voice_bridge.ROOT_DIR / "story_engine" / "examples" / "duel_3min.json"
            results = voice_bridge.prerender_story_voices(duel_path, out_subdir="duel_3min")
            self._send_json({"ok": True, "count": len(results), "results": results})
            return

        if self.path == "/api/live-command":
            res = live_voice_commands.process_live_payload(data)
            self._send_json(res, status=200)
            return

        if self.path == "/api/stt":
            b64 = str(data.get("wav_base64", ""))
            if not b64:
                self._send_json({"ok": False, "error": "wav_base64 manquant"}, status=400)
                return
            import base64
            res = live_voice_commands.transcribe_wav_bytes(base64.b64decode(b64))
            self._send_json(res, status=200)
            return

        if self.path == "/api/movie/create":
            prompt = str(data.get("prompt", "")).strip()
            synth = bool(data.get("synthesize", True))
            res = movie_exporter.build_movie_storyboard(prompt, synthesize=synth)
            self._send_json(res, status=200)
            return

        if self.path == "/api/movie/export-mp4":
            sb_path = Path(str(data.get("storyboard_path", "")))
            fps = int(data.get("fps", 18))
            if not sb_path.is_file():
                self._send_json({"ok": False, "error": f"Storyboard introuvable : {sb_path}"}, status=400)
                return
            sb = json.loads(sb_path.read_text(encoding="utf-8"))
            movie_dir = sb_path.parent
            out_mp4 = movie_dir / f"{sb.get('slug', 'bricktales_film')}.mp4"
            res = movie_exporter.mux_movie_mp4(movie_dir / "frames", sb, out_mp4, fps=fps)
            self._send_json(res, status=200)
            return

        if self.path == "/api/genie/generate":
            prompt = str(data.get("prompt", "")).strip()
            res = genie_world_bridge.generate_world_graph(prompt)
            self._send_json(res, status=200)
            return

        if self.path == "/api/genie/edit":
            world = data.get("world", {})
            edit_txt = str(data.get("edit", "")).strip()
            res = genie_world_bridge.edit_world_graph(world, edit_txt)
            self._send_json(res, status=200)
            return

        if self.path == "/api/genie/export-seed":
            img_p = Path(str(data.get("image_path", "")))
            prompt = str(data.get("prompt", "Monde LEGO BrickTales"))
            slug = str(data.get("slug", "lego_seed"))
            res = genie_world_bridge.export_genie_seed_pack(img_p, prompt, slug=slug)
            self._send_json(res, status=200)
            return

        self._send_json({"error": "Not found"}, status=404)


def main() -> int:
    parser = argparse.ArgumentParser(description="BrickTales Studio — Serveur Vocal & Conteur IA")
    parser.add_argument("--prerender-duel", action="store_true", help="Pré-synthétise les 27 voix de duel_3min.json et quitte")
    parser.add_argument("--test-story", type=str, help="Teste la génération d'une histoire vocale en CLI")
    parser.add_argument("--port", type=int, default=PORT)
    args = parser.parse_args()

    print("=== BrickTales Voice & Story Director ===")
    print("Moteurs détectés :", json.dumps(voice_bridge.detect_available_engines(), ensure_ascii=False))

    if args.prerender_duel:
        duel_path = voice_bridge.ROOT_DIR / "story_engine" / "examples" / "duel_3min.json"
        voice_bridge.prerender_story_voices(duel_path, out_subdir="duel_3min")
        return 0

    if args.test_story:
        res = voice_bridge.generate_voiced_story(args.test_story, mode="auto", synthesize=True)
        print(json.dumps(res, indent=2, ensure_ascii=False))
        return 0

    srv = ThreadingHTTPServer((HOST, args.port), VoiceDirectorHandler)
    print(f"Serveur prêt sur http://{HOST}:{args.port} (/api/health, /api/speak, /api/story)", flush=True)
    try:
        srv.serve_forever()
    except KeyboardInterrupt:
        pass
    finally:
        srv.server_close()
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
