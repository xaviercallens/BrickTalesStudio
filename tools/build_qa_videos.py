"""BrickTales Studio — Assembleur de Vidéos QA (.mp4) & Planches d'Analyse 10 FPS.

Lit les séquences d'images 30 FPS générées par `CaptureMotionQA.tscn` dans
`renders/qa_videos/frames/<clip>/f_XXXX.png` et produit :
1. Une vraie vidéo H.264 `.mp4` fluide à 30 FPS (`renders/qa_videos/<clip>.mp4`) via PyAV / OpenCV.
2. Une planche chronologique exacte à **10 images par seconde (10 FPS)** (`t = 0.0s, 0.1s, 0.2s, ..., 2.9s`,
   soit 30 vignettes annotées en grille 5x6) dans `renders/qa_videos/sheets/<clip>_10fps_sheet.png`
   pour vérification visuelle image par image des transitions et angles de frappe !
"""

from __future__ import annotations

from pathlib import Path
import cv2
import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
FRAMES_ROOT = ROOT / "renders" / "qa_videos" / "frames"
OUT_VIDEOS = ROOT / "renders" / "qa_videos"
OUT_SHEETS = OUT_VIDEOS / "sheets"


def encode_mp4(frame_paths: list[Path], out_mp4: Path, fps: int = 30) -> None:
    if not frame_paths:
        return
    try:
        import av  # PyAV (H.264 haute compatibilité Windows/Web)

        first = Image.open(frame_paths[0]).convert("RGB")
        w, h = first.size
        with av.open(str(out_mp4), mode="w") as container:
            stream = container.add_stream("libx264", rate=fps)
            stream.width = w
            stream.height = h
            stream.pix_fmt = "yuv420p"
            stream.options = {"crf": "20", "preset": "fast"}
            for fp in frame_paths:
                img = Image.open(fp).convert("RGB")
                frame = av.VideoFrame.from_image(img)
                for pkt in stream.encode(frame):
                    container.mux(pkt)
            for pkt in stream.encode():
                container.mux(pkt)
        print(f"[MP4-H264] {out_mp4.name} ({len(frame_paths)} frames @ {fps} FPS)")
        return
    except Exception as exc:
        print(f"[WARN] PyAV fallback to OpenCV mp4v: {exc}")

    first_bgr = cv2.imread(str(frame_paths[0]))
    h, w = first_bgr.shape[:2]
    fourcc = cv2.VideoWriter_fourcc(*"mp4v")
    writer = cv2.VideoWriter(str(out_mp4), fourcc, float(fps), (w, h))
    for fp in frame_paths:
        writer.write(cv2.imread(str(fp)))
    writer.release()
    print(f"[MP4-CV2]  {out_mp4.name} ({len(frame_paths)} frames @ {fps} FPS)")


def build_10fps_sheet(frame_paths: list[Path], clip_name: str, out_png: Path, capture_fps: int = 30) -> None:
    # Échantillonnage exact à 10 FPS : 1 image sur 3 (t = 0.0s, 0.1s, 0.2s, ..., 2.9s)
    step = max(1, capture_fps // 10)
    sampled = frame_paths[::step][:30]
    if not sampled:
        return

    cols, rows = 5, 6
    tw, th = 320, 180
    header_h = 34
    sheet = Image.new("RGB", (cols * tw, rows * th + header_h), (12, 16, 26))
    draw = ImageDraw.Draw(sheet)
    draw.text((12, 10), f"QA 10 FPS — {clip_name} ({len(sampled)} images, pas = 0.10 s)", fill=(110, 220, 255))

    for idx, fp in enumerate(sampled):
        r = idx // cols
        c = idx % cols
        thumb = Image.open(fp).convert("RGB").resize((tw, th), Image.Resampling.BILINEAR)
        x0, y0 = c * tw, header_h + r * th
        sheet.paste(thumb, (x0, y0))
        t_sec = idx * 0.1
        # Badge horodatage clair en bas à gauche de chaque vignette
        draw.rectangle([x0 + 4, y0 + th - 22, x0 + 78, y0 + th - 4], fill=(10, 14, 24))
        draw.text((x0 + 8, y0 + th - 19), f"t={t_sec:0.1f}s", fill=(255, 224, 102))
        draw.rectangle([x0, y0, x0 + tw - 1, y0 + th - 1], outline=(45, 60, 88))

    out_png.parent.mkdir(parents=True, exist_ok=True)
    sheet.save(out_png)
    print(f"[SHEET-10FPS] {out_png.name} ({len(sampled)} vignettes)")


def main() -> int:
    OUT_VIDEOS.mkdir(parents=True, exist_ok=True)
    OUT_SHEETS.mkdir(parents=True, exist_ok=True)
    clips = sorted(p for p in FRAMES_ROOT.iterdir() if p.is_dir())
    if not clips:
        print("Aucun dossier d'images trouvé dans", FRAMES_ROOT)
        return 1

    for clip_dir in clips:
        frames = sorted(clip_dir.glob("f_*.png"))
        encode_mp4(frames, OUT_VIDEOS / f"{clip_dir.name}.mp4", fps=30)
        build_10fps_sheet(frames, clip_dir.name, OUT_SHEETS / f"{clip_dir.name}_10fps_sheet.png", capture_fps=30)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
