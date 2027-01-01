"""BrickTales Studio — Compilateur physique LDraw (.dat) -> OBJ/MTL pour Godot 4.7.

Convertit les pièces officielles de la bibliothèque LDraw (CC BY 4.0) en maillages
propres avec :
- Résolution récursive des sous-pièces et primitives haute résolution (p/48/)
- Gestion complète BFC (Back-Face Culling) pour des normales toujours orientées vers l'extérieur
- Calcul de normales lissées avec seuil d'arête (crease angle 38°) : courbes lisses + arêtes vives
- Préservation des groupes de couleurs LDraw (dont couleur 16 = couleur principale dynamique
  et couleurs d'impression 0/15/etc. pour les visages et plastrons)
- Échelle physique exacte : 1 LDU = 0.02 m (1 tenon = 0.40 m, 1 minifig = 1.92 m)
- Origine recalée sur le pivot mécanique exact de chaque articulation (hanche, épaule, poignet, cou)
"""

from __future__ import annotations

import argparse
import json
import math
import re
from collections import defaultdict
from pathlib import Path
from typing import Dict, List, Optional, Tuple

Vec3 = Tuple[float, float, float]
Mat4 = Tuple[
    Tuple[float, float, float, float],
    Tuple[float, float, float, float],
    Tuple[float, float, float, float],
    Tuple[float, float, float, float],
]

IDENTITY: Mat4 = (
    (1.0, 0.0, 0.0, 0.0),
    (0.0, 1.0, 0.0, 0.0),
    (0.0, 0.0, 1.0, 0.0),
    (0.0, 0.0, 0.0, 1.0),
)


def mat4_mul(a: Mat4, b: Mat4) -> Mat4:
    res = []
    for r in range(4):
        row = []
        for c in range(4):
            row.append(
                a[r][0] * b[0][c]
                + a[r][1] * b[1][c]
                + a[r][2] * b[2][c]
                + a[r][3] * b[3][c]
            )
        res.append(tuple(row))
    return tuple(res)  # type: ignore[return-value]


def mat4_det3(m: Mat4) -> float:
    return (
        m[0][0] * (m[1][1] * m[2][2] - m[1][2] * m[2][1])
        - m[0][1] * (m[1][0] * m[2][2] - m[1][2] * m[2][0])
        + m[0][2] * (m[1][0] * m[2][1] - m[1][1] * m[2][0])
    )


def transform_pt(m: Mat4, p: Vec3) -> Vec3:
    x, y, z = p
    return (
        m[0][0] * x + m[0][1] * y + m[0][2] * z + m[0][3],
        m[1][0] * x + m[1][1] * y + m[1][2] * z + m[1][3],
        m[2][0] * x + m[2][1] * y + m[2][2] * z + m[2][3],
    )


def vec_sub(a: Vec3, b: Vec3) -> Vec3:
    return (a[0] - b[0], a[1] - b[1], a[2] - b[2])


def vec_cross(a: Vec3, b: Vec3) -> Vec3:
    return (
        a[1] * b[2] - a[2] * b[1],
        a[2] * b[0] - a[0] * b[2],
        a[0] * b[1] - a[1] * b[0],
    )


def vec_dot(a: Vec3, b: Vec3) -> float:
    return a[0] * b[0] + a[1] * b[1] + a[2] * b[2]


def vec_norm(v: Vec3) -> Vec3:
    l = math.sqrt(v[0] * v[0] + v[1] * v[1] + v[2] * v[2])
    if l < 1e-12:
        return (0.0, 1.0, 0.0)
    return (v[0] / l, v[1] / l, v[2] / l)


def parse_ldconfig(ldraw_root: Path) -> Dict[int, Tuple[float, float, float]]:
    colors: Dict[int, Tuple[float, float, float]] = {
        0: (0.08, 0.09, 0.11),
        1: (0.07, 0.31, 0.67),
        2: (0.14, 0.47, 0.25),
        4: (0.78, 0.11, 0.13),
        7: (0.62, 0.64, 0.66),
        14: (0.96, 0.80, 0.14),
        15: (0.96, 0.96, 0.97),
        16: (0.85, 0.85, 0.85),
        19: (0.89, 0.78, 0.58),
        71: (0.64, 0.66, 0.68),
        72: (0.39, 0.41, 0.43),
    }
    cfg = ldraw_root / "LDConfig.ldr"
    if not cfg.exists():
        return colors
    pat = re.compile(r"CODE\s+(\d+)\s+VALUE\s+#([0-9A-Fa-f]{6})")
    for line in cfg.read_text(encoding="utf-8", errors="ignore").splitlines():
        m = pat.search(line)
        if m:
            code = int(m.group(1))
            hx = m.group(2)
            colors[code] = (
                int(hx[0:2], 16) / 255.0,
                int(hx[2:4], 16) / 255.0,
                int(hx[4:6], 16) / 255.0,
            )
    return colors


class LDrawLibrary:
    def __init__(self, root: Path, prefer_hires: bool = True) -> None:
        self.root = root
        self.prefer_hires = prefer_hires
        self._index: Dict[str, Path] = {}
        self._build_index()

    def _build_index(self) -> None:
        # Priorité : p/48 (haute résolution) > p/ > parts/ > parts/s/
        search_dirs = [
            self.root / "parts" / "s",
            self.root / "parts",
            self.root / "p",
        ]
        if self.prefer_hires and (self.root / "p" / "48").exists():
            search_dirs.append(self.root / "p" / "48")

        for base in search_dirs:
            if not base.exists():
                continue
            for p in base.rglob("*.dat"):
                rel = p.relative_to(base).as_posix().lower()
                self._index[rel] = p
                if base.name == "s":
                    self._index[f"s/{rel}"] = p
                if base.name == "48":
                    # Remplace la primitive standard par la version 48 segments
                    self._index[rel] = p
                    self._index[f"48/{rel}"] = p

    def resolve(self, filename: str) -> Optional[Path]:
        key = filename.strip().replace("\\", "/").lower()
        if key in self._index:
            return self._index[key]
        if key.startswith("parts/"):
            k2 = key[6:]
            if k2 in self._index:
                return self._index[k2]
        if key.startswith("p/"):
            k2 = key[2:]
            if k2 in self._index:
                return self._index[k2]
        return None


def collect_triangles(
    lib: LDrawLibrary,
    part_name: str,
    xform: Mat4,
    parent_color: int,
    invert_winding: bool,
    out_tris: List[Tuple[int, Vec3, Vec3, Vec3]],
    depth: int = 0,
) -> None:
    if depth > 24:
        return
    path = lib.resolve(part_name)
    if path is None:
        return

    local_ccw = True
    invert_next = False
    det_neg = mat4_det3(xform) < 0.0

    for raw in path.read_text(encoding="utf-8", errors="ignore").splitlines():
        line = raw.strip()
        if not line:
            continue
        tokens = line.split()
        ltype = tokens[0]

        if ltype == "0":
            upper = " ".join(tokens[1:]).upper()
            if "BFC" in upper:
                if "INVERTNEXT" in upper:
                    invert_next = True
                elif "CW" in upper and "CCW" not in upper:
                    local_ccw = False
                elif "CCW" in upper:
                    local_ccw = True
            continue

        if ltype == "1" and len(tokens) >= 15:
            col = int(tokens[1])
            eff_col = parent_color if col == 16 else col
            x, y, z = float(tokens[2]), float(tokens[3]), float(tokens[4])
            a, b, c = float(tokens[5]), float(tokens[6]), float(tokens[7])
            d, e, f = float(tokens[8]), float(tokens[9]), float(tokens[10])
            g, h, i = float(tokens[11]), float(tokens[12]), float(tokens[13])
            sub_file = " ".join(tokens[14:])
            sub_mat: Mat4 = (
                (a, b, c, x),
                (d, e, f, y),
                (g, h, i, z),
                (0.0, 0.0, 0.0, 1.0),
            )
            child_xform = mat4_mul(xform, sub_mat)
            child_invert = invert_winding ^ invert_next
            invert_next = False
            collect_triangles(lib, sub_file, child_xform, eff_col, child_invert, out_tris, depth + 1)
            continue

        # Reset INVERTNEXT if any non-type-1 line follows
        invert_next = False

        if ltype == "3" and len(tokens) >= 11:
            col = int(tokens[1])
            eff_col = parent_color if col == 16 else col
            p1 = transform_pt(xform, (float(tokens[2]), float(tokens[3]), float(tokens[4])))
            p2 = transform_pt(xform, (float(tokens[5]), float(tokens[6]), float(tokens[7])))
            p3 = transform_pt(xform, (float(tokens[8]), float(tokens[9]), float(tokens[10])))
            flip = (not local_ccw) ^ invert_winding ^ det_neg
            if flip:
                out_tris.append((eff_col, p1, p3, p2))
            else:
                out_tris.append((eff_col, p1, p2, p3))
        elif ltype == "4" and len(tokens) >= 14:
            col = int(tokens[1])
            eff_col = parent_color if col == 16 else col
            p1 = transform_pt(xform, (float(tokens[2]), float(tokens[3]), float(tokens[4])))
            p2 = transform_pt(xform, (float(tokens[5]), float(tokens[6]), float(tokens[7])))
            p3 = transform_pt(xform, (float(tokens[8]), float(tokens[9]), float(tokens[10])))
            p4 = transform_pt(xform, (float(tokens[11]), float(tokens[12]), float(tokens[13])))
            flip = (not local_ccw) ^ invert_winding ^ det_neg
            if flip:
                out_tris.append((eff_col, p1, p3, p2))
                out_tris.append((eff_col, p1, p4, p3))
            else:
                out_tris.append((eff_col, p1, p2, p3))
                out_tris.append((eff_col, p1, p3, p4))


def ldraw_to_godot_pt(
    p: Vec3,
    pivot_ldu: Vec3,
    scale: float,
    rot_y_deg: float,
    rot_x_deg: float = 0.0,
) -> Vec3:
    # 1. Décalage vers le pivot mécanique en LDU
    lx = p[0] - pivot_ldu[0]
    ly = p[1] - pivot_ldu[1]
    lz = p[2] - pivot_ldu[2]

    # 2. Passage LDraw (-Y haut, -Z avant, -X droite) -> Godot (+Y haut, -Z avant, +X droite)
    #    Transformation (-lx, -ly, +lz) : déterminant = +1 (rotation 180° autour de Z)
    #    - LDraw -Y (haut)   -> Godot +Y (haut)
    #    - LDraw -Z (avant)  -> Godot -Z (avant Godot !)
    #    - LDraw -X (droite) -> Godot +X (droite personnage !)
    gx = -lx * scale
    gy = -ly * scale
    gz = lz * scale

    if abs(rot_x_deg) > 1e-6:
        rx = math.radians(rot_x_deg)
        cx, sx = math.cos(rx), math.sin(rx)
        gy, gz = gy * cx - gz * sx, gy * sx + gz * cx

    if abs(rot_y_deg) > 1e-6:
        ry = math.radians(rot_y_deg)
        cy, sy = math.cos(ry), math.sin(ry)
        gx, gz = gx * cy + gz * sy, -gx * sy + gz * cy

    return (gx, gy, gz)


def export_obj(
    tris_ldraw: List[Tuple[int, Vec3, Vec3, Vec3]],
    out_obj: Path,
    colors: Dict[int, Tuple[float, float, float]],
    pivot_ldu: Vec3 = (0.0, 0.0, 0.0),
    scale: float = 0.02,
    rot_y_deg: float = 0.0,
    rot_x_deg: float = 0.0,
    crease_deg: float = 38.0,
    flip_winding: bool = False,
) -> dict:
    # Convertir tous les triangles en repère Godot et filtrer les dégénérés
    tris: List[Tuple[int, Vec3, Vec3, Vec3, Vec3]] = []
    min_b = [1e9, 1e9, 1e9]
    max_b = [-1e9, -1e9, -1e9]

    for col, a, b, c in tris_ldraw:
        ga = ldraw_to_godot_pt(a, pivot_ldu, scale, rot_y_deg, rot_x_deg)
        gb = ldraw_to_godot_pt(b, pivot_ldu, scale, rot_y_deg, rot_x_deg)
        gc = ldraw_to_godot_pt(c, pivot_ldu, scale, rot_y_deg, rot_x_deg)
        # Passage repère main gauche (LDraw) -> main droite (Godot) inverse le sens de parcours
        if not flip_winding:
            gb, gc = gc, gb
        n_raw = vec_cross(vec_sub(gb, ga), vec_sub(gc, ga))
        area2 = math.sqrt(vec_dot(n_raw, n_raw))
        if area2 < 1e-10:
            continue
        fn = (n_raw[0] / area2, n_raw[1] / area2, n_raw[2] / area2)
        tris.append((col, ga, gb, gc, fn))
        for pt in (ga, gb, gc):
            for k in range(3):
                if pt[k] < min_b[k]:
                    min_b[k] = pt[k]
                if pt[k] > max_b[k]:
                    max_b[k] = pt[k]

    # Indexation des sommets quantifiés pour calcul des normales lissées avec seuil d'arête
    def qkey(v: Vec3) -> Tuple[int, int, int]:
        return (round(v[0] * 10000), round(v[1] * 10000), round(v[2] * 10000))

    vert_faces: Dict[Tuple[int, int, int], List[Vec3]] = defaultdict(list)
    for _, ga, gb, gc, fn in tris:
        vert_faces[qkey(ga)].append(fn)
        vert_faces[qkey(gb)].append(fn)
        vert_faces[qkey(gc)].append(fn)

    cos_thresh = math.cos(math.radians(crease_deg))

    v_list: List[Vec3] = []
    v_map: Dict[Tuple[int, int, int], int] = {}
    vn_list: List[Vec3] = []
    vn_map: Dict[Tuple[int, int, int], int] = {}
    by_color: Dict[int, List[Tuple[Tuple[int, int], Tuple[int, int], Tuple[int, int]]]] = defaultdict(list)

    def get_v(p: Vec3) -> int:
        k = qkey(p)
        if k not in v_map:
            v_list.append(p)
            v_map[k] = len(v_list)
        return v_map[k]

    def get_vn(p: Vec3, fn: Vec3) -> int:
        sx, sy, sz = 0.0, 0.0, 0.0
        for other_n in vert_faces[qkey(p)]:
            if vec_dot(fn, other_n) >= cos_thresh:
                sx += other_n[0]
                sy += other_n[1]
                sz += other_n[2]
        sn = vec_norm((sx, sy, sz))
        nk = (round(sn[0] * 1000), round(sn[1] * 1000), round(sn[2] * 1000))
        if nk not in vn_map:
            vn_list.append(sn)
            vn_map[nk] = len(vn_list)
        return vn_map[nk]

    for col, ga, gb, gc, fn in tris:
        va, vb, vc = get_v(ga), get_v(gb), get_v(gc)
        na, nb, nc = get_vn(ga, fn), get_vn(gb, fn), get_vn(gc, fn)
        by_color[col].append(((va, na), (vb, nb), (vc, nc)))

    out_obj.parent.mkdir(parents=True, exist_ok=True)
    mtl_path = out_obj.with_suffix(".mtl")

    # Écriture .mtl
    mtl_lines = ["# BrickTales Studio LDraw Materials (CC BY 4.0 LDraw.org)"]
    for col in sorted(by_color.keys()):
        r, g, b = colors.get(col, (0.8, 0.8, 0.8))
        mtl_lines.append(f"newmtl ldraw_col_{col}")
        mtl_lines.append(f"Kd {r:.4f} {g:.4f} {b:.4f}")
        mtl_lines.append("Ks 0.45 0.45 0.45")
        mtl_lines.append("Ns 96.0")
        mtl_lines.append("d 1.0")
    mtl_path.write_text("\n".join(mtl_lines) + "\n", encoding="utf-8")

    # Écriture .obj
    obj_lines = [
        "# BrickTales Studio — Compiled from Official LDraw Parts Library (CC BY 4.0)",
        f"mtllib {mtl_path.name}",
    ]
    for vx, vy, vz in v_list:
        obj_lines.append(f"v {vx:.6f} {vy:.6f} {vz:.6f}")
    for nx, ny, nz in vn_list:
        obj_lines.append(f"vn {nx:.5f} {ny:.5f} {nz:.5f}")
    for col in sorted(by_color.keys()):
        obj_lines.append(f"g color_{col}")
        obj_lines.append(f"usemtl ldraw_col_{col}")
        for (va, na), (vb, nb), (vc, nc) in by_color[col]:
            obj_lines.append(f"f {va}//{na} {vb}//{nb} {vc}//{nc}")

    out_obj.write_text("\n".join(obj_lines) + "\n", encoding="utf-8")
    return {
        "file": str(out_obj),
        "triangles": len(tris),
        "vertices": len(v_list),
        "colors": sorted(by_color.keys()),
        "bounds_min": [round(x, 4) for x in min_b],
        "bounds_max": [round(x, 4) for x in max_b],
    }


def main() -> int:
    ap = argparse.ArgumentParser(description="Compile official LDraw .dat parts to Godot OBJ/MTL")
    ap.add_argument("--ldraw", type=Path, default=Path("third_party/ldraw"))
    ap.add_argument("--part", type=str, help="Single LDraw part filename (e.g. 3001.dat)")
    ap.add_argument("--out", type=Path, help="Output .obj path")
    ap.add_argument("--pivot", type=float, nargs=3, default=[0.0, 0.0, 0.0], help="Pivot offset in LDU")
    ap.add_argument("--scale", type=float, default=0.02, help="LDU to Godot meters (default 0.02)")
    ap.add_argument("--rot-y", type=float, default=0.0)
    ap.add_argument("--rot-x", type=float, default=0.0)
    ap.add_argument("--flip-winding", action="store_true")
    ap.add_argument("--manifest", type=Path, help="JSON batch manifest of parts to compile")
    args = ap.parse_args()

    lib = LDrawLibrary(args.ldraw, prefer_hires=True)
    colors = parse_ldconfig(args.ldraw)

    if args.manifest:
        spec = json.loads(args.manifest.read_text(encoding="utf-8"))
        out_dir = Path(spec["output_dir"])
        scale = float(spec.get("scale", 0.02))
        results = []
        for item in spec["parts"]:
            tris: List[Tuple[int, Vec3, Vec3, Vec3]] = []
            collect_triangles(lib, item["part"], IDENTITY, 16, False, tris)
            if not tris:
                print(f"[WARN] Part not found or empty: {item['part']}")
                continue
            piv = tuple(float(v) for v in item.get("pivot_ldu", [0.0, 0.0, 0.0]))
            info = export_obj(
                tris,
                out_dir / f"{item['name']}.obj",
                colors,
                pivot_ldu=piv,  # type: ignore[arg-type]
                scale=float(item.get("scale", scale)),
                rot_y_deg=float(item.get("rot_y_deg", 0.0)),
                rot_x_deg=float(item.get("rot_x_deg", 0.0)),
                crease_deg=float(item.get("crease_deg", 38.0)),
                flip_winding=bool(item.get("flip_winding", False)),
            )
            info["name"] = item["name"]
            info["part"] = item["part"]
            results.append(info)
            print(
                f"[OK] {item['name']:24s} ({item['part']:14s}) -> {info['triangles']:5d} tris | "
                f"bounds Y=[{info['bounds_min'][1]:.3f}, {info['bounds_max'][1]:.3f}] "
                f"Z=[{info['bounds_min'][2]:.3f}, {info['bounds_max'][2]:.3f}] cols={info['colors']}"
            )
        (out_dir / "compiled_index.json").write_text(
            json.dumps(results, indent=2, ensure_ascii=False), encoding="utf-8"
        )
        return 0

    if not args.part or not args.out:
        ap.print_help()
        return 1

    tris = []
    collect_triangles(lib, args.part, IDENTITY, 16, False, tris)
    info = export_obj(
        tris,
        args.out,
        colors,
        pivot_ldu=tuple(args.pivot),  # type: ignore[arg-type]
        scale=args.scale,
        rot_y_deg=args.rot_y,
        rot_x_deg=args.rot_x,
        flip_winding=args.flip_winding,
    )
    print(json.dumps(info, indent=2))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
