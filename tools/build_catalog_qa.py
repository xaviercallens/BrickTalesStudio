"""Assemble les planches QA haute résolution (10 scènes + 100 personnages) et encode
les 4 courtes vidéos MP4 H.264 + planches chronologiques 10 FPS depuis renders/qa_catalog/."""

from __future__ import annotations

import shutil
from pathlib import Path

import av
import numpy as np
from PIL import Image, ImageDraw

ROOT = Path(__file__).resolve().parent.parent
QA_ROOT = ROOT / "renders" / "qa_catalog"
VID_DIR = QA_ROOT / "videos"
SHEET_DIR = QA_ROOT / "sheets"
DOCS_IMG = ROOT / "docs" / "images"


def build_contact_sheet(images: list[Path], out_path: Path, cols: int, tile_w: int, tile_h: int, header: str) -> None:
    if not images:
        return
    rows = (len(images) + cols - 1) // cols
    pad = 8
    top_bar = 44
    W = cols * tile_w + (cols + 1) * pad
    H = top_bar + rows * tile_h + (rows + 1) * pad
    canvas = Image.new("RGB", (W, H), (16, 22, 34))
    draw = ImageDraw.Draw(canvas)
    draw.text((16, 12), header, fill=(255, 212, 59))

    for i, p in enumerate(images):
        r, c = divmod(i, cols)
        im = Image.open(p).convert("RGB").resize((tile_w, tile_h), Image.Resampling.LANCZOS)
        x = pad + c * (tile_w + pad)
        y = top_bar + pad + r * (tile_h + pad)
        canvas.paste(im, (x, y))
    out_path.parent.mkdir(parents=True, exist_ok=True)
    canvas.save(out_path, quality=90)
    print(f"[SHEET] {out_path} ({W}x{H})")


def encode_mp4_and_10fps_sheet(frames_dir: Path, clip_name: str) -> None:
    frames = sorted(frames_dir.glob("frame_*.png"))
    if not frames:
        return
    VID_DIR.mkdir(parents=True, exist_ok=True)
    SHEET_DIR.mkdir(parents=True, exist_ok=True)

    first = Image.open(frames[0]).convert("RGB")
    w, h = first.size
    w -= w % 2
    h -= h % 2

    mp4_path = VID_DIR / f"{clip_name}.mp4"
    container = av.open(str(mp4_path), mode="w")
    stream = container.add_stream("h264", rate=30)
    stream.width = w
    stream.height = h
    stream.pix_fmt = "yuv420p"
    stream.options = {"crf": "22", "preset": "fast"}

    for fp in frames:
        im = Image.open(fp).convert("RGB").resize((w, h))
        vf = av.VideoFrame.from_ndarray(np.asarray(im), format="rgb24")
        for pkt in stream.encode(vf):
            container.mux(pkt)
    for pkt in stream.encode():
        container.mux(pkt)
    container.close()
    print(f"[MP4] {mp4_path} ({len(frames)} frames @ 30 FPS)")

    # Planche 10 FPS (1 frame sur 3 = 20 vignettes pour 2.0 s)
    sampled = frames[::3]
    build_contact_sheet(
        sampled,
        SHEET_DIR / f"{clip_name}_10fps_sheet.png",
        cols=5,
        tile_w=280,
        tile_h=158,
        header=f"QA Vidéo 10 FPS ({len(sampled)} images / 2.0s) — {clip_name}",
    )


def main() -> int:
    scene_imgs = sorted((QA_ROOT / "scenes").glob("scene_*.png"))
    cat_imgs = sorted((QA_ROOT / "categories").glob("cat_*.png"))

    build_contact_sheet(
        scene_imgs,
        SHEET_DIR / "all_10_scenes_sheet.jpg",
        cols=5,
        tile_w=340,
        tile_h=192,
        header="BrickTales Studio — Les 10 Scènes 3D LEGO (LDraw CC BY 4.0)",
    )
    build_contact_sheet(
        cat_imgs,
        SHEET_DIR / "all_100_characters_6cats_sheet.jpg",
        cols=3,
        tile_w=480,
        tile_h=270,
        header="BrickTales Studio — Les 100 Personnages LEGO (6 Catégories Thématiques)",
    )

    frames_root = QA_ROOT / "frames"
    if frames_root.exists():
        for sub in sorted(frames_root.iterdir()):
            if sub.is_dir():
                encode_mp4_and_10fps_sheet(sub, sub.name)
        # Nettoyer les frames PNG brutes après encodage MP4 + planche 10 FPS pour économiser l'espace disque
        shutil.rmtree(frames_root, ignore_errors=True)

    # Copier les 2 grandes planches dans docs/images/ pour le README GitHub !
    DOCS_IMG.mkdir(parents=True, exist_ok=True)
    for fname in ("all_10_scenes_sheet.jpg", "all_100_characters_6cats_sheet.jpg"):
        src = SHEET_DIR / fname
        if src.exists():
            shutil.copy2(src, DOCS_IMG / fname)
            print(f"[DOCS] Copied {fname} -> docs/images/")

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
