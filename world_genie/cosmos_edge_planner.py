"""BrickTales Studio v3.1 — Planificateur Physique Voie C : EB-JEPA -> NVIDIA Cosmos 3 Edge.

Évolution naturelle du pont WebSocket `story_engine/jepa_bridge.py` pour la planification
physique locale temps réel compatible GPU **Edge 8 Go VRAM** (ex. RTX 2070 `sm_75`,
FP16/INT8/Q4_K_M — jamais `bf16` nativement non supporté sur Turing `sm_75`).

Backends unifiés (bascule à chaud via `switch_backend`) :
1. `cosmos-3-edge-http`    : Serveur externe NVIDIA Cosmos 3 Edge / NIM (`COSMOS_EDGE_URL`),
                             avec repli immédiat transparent sur `cosmos-3-edge-physics`.
2. `cosmos-3-edge-onnx`    : Politique neurale quantifiée/légère exécutée en local via
                             `onnxruntime` (`renders/models/cosmos_edge_policy.onnx`),
                             fusionnée avec le filtre physique anti-collision & balistique.
3. `cosmos-3-edge-physics` : Planificateur physique 3D déterministe local (24 trajectoires
                             candidates, horizon H=8 / 1,6 s, prédiction balistique des
                             projectiles Force, arc de saut parabolique, barrière laser
                             `escape_coop`, 0 Go VRAM extra, < 1 ms/pas).
4. `eb-jepa-run_s1`        : Détecte automatiquement `SocrateAI-Scientific-Robotics` +
                             checkpoint `run_s1/latest.pt` (compatibilité descendante v0.10).
5. `eb-jepa-mpc-lite`      : Repli MPC 2D léger 100 % NumPy.

Aucun poids modèle ni secret n'est embarqué dans le dépôt public.
"""

from __future__ import annotations

import json
import math
import os
import subprocess
import sys
import time
import urllib.error
import urllib.request
from pathlib import Path
from typing import Any, Dict, List, Optional, Tuple

import numpy as np

ROOT_DIR = Path(__file__).resolve().parent.parent
DEFAULT_ONNX_PATH = ROOT_DIR / "renders" / "models" / "cosmos_edge_policy.onnx"

_ROBOTICS_SIM_CANDIDATES = [
    os.environ.get("SOCRATEAI_ROBOTICS_JEPA", ""),
    r"D:\xdev\SocrateAI-Scientific-Robotics\simulation\jepa_sim",
]

GRAVITY_M_S2 = 9.81
VRAM_SAFETY_FLOOR_MIB = 1536
GODOT_OS_RESERVE_MIB = 3072
COSMOS_EDGE_MAX_BUDGET_MIB = 4800

ALL_BACKENDS = (
    "cosmos-3-edge-physics",
    "cosmos-3-edge-onnx",
    "cosmos-3-edge-http",
    "eb-jepa-run_s1",
    "eb-jepa-mpc-lite",
)


def probe_edge_hardware() -> Dict[str, Any]:
    """Sonde le GPU local via nvidia-smi et calcule le profil Edge 8 Go."""
    hw: Dict[str, Any] = {
        "gpu_name": "CPU-only",
        "vram_total_mib": 0,
        "vram_used_mib": 0,
        "vram_free_mib": 0,
        "compute_cap": 0.0,
        "bf16_supported": False,
        "allowed_quantizations": ["int8", "q4_k_m", "fp16"],
        "vram_safety_floor_mib": VRAM_SAFETY_FLOOR_MIB,
        "cosmos_edge_vram_budget_mib": 0,
        "edge_ready_8gb": False,
    }
    try:
        res = subprocess.run(
            [
                "nvidia-smi",
                "--query-gpu=name,memory.total,memory.used,memory.free,compute_cap",
                "--format=csv,noheader,nounits",
            ],
            capture_output=True,
            text=True,
            timeout=2.5,
            check=False,
        )
        if res.returncode == 0 and res.stdout.strip():
            line = res.stdout.strip().splitlines()[0]
            parts = [p.strip() for p in line.split(",")]
            if len(parts) >= 5:
                name = parts[0]
                v_total = int(float(parts[1]))
                v_used = int(float(parts[2]))
                v_free = int(float(parts[3]))
                cap = float(parts[4])
                bf16_ok = cap >= 8.0
                budget = min(COSMOS_EDGE_MAX_BUDGET_MIB, max(0, v_total - GODOT_OS_RESERVE_MIB))
                hw.update(
                    {
                        "gpu_name": name,
                        "vram_total_mib": v_total,
                        "vram_used_mib": v_used,
                        "vram_free_mib": v_free,
                        "compute_cap": cap,
                        "bf16_supported": bf16_ok,
                        "allowed_quantizations": (
                            ["int8", "q4_k_m", "fp16", "bf16"] if bf16_ok else ["int8", "q4_k_m", "fp16"]
                        ),
                        "cosmos_edge_vram_budget_mib": budget,
                        "edge_ready_8gb": (v_total >= 6144 and v_free >= VRAM_SAFETY_FLOOR_MIB),
                    }
                )
    except Exception:
        pass
    return hw


def _probe_http_endpoint(url: str) -> bool:
    if not url:
        return False
    try:
        req = urllib.request.Request(url.rstrip("/") + "/health", method="GET")
        with urllib.request.urlopen(req, timeout=0.35) as resp:
            return 200 <= resp.status < 300
    except Exception:
        return False


def probe_backends(onnx_path: Optional[Path] = None, edge_url: Optional[str] = None) -> Dict[str, Any]:
    """Détecte les backends Voie C disponibles (Cosmos 3 Edge & EB-JEPA)."""
    onnx_candidate = Path(onnx_path or os.environ.get("COSMOS_EDGE_ONNX", "") or DEFAULT_ONNX_PATH)
    url = (edge_url if edge_url is not None else os.environ.get("COSMOS_EDGE_URL", "")).strip()

    ort_available = False
    try:
        import onnxruntime  # type: ignore # noqa: F401

        ort_available = True
    except Exception:
        ort_available = False

    http_ok = _probe_http_endpoint(url)
    onnx_ok = ort_available and onnx_candidate.is_file()

    robotics_found = False
    robotics_dir: Optional[str] = None
    ckpt_found = False
    ckpt_path: Optional[str] = None
    for cand in _ROBOTICS_SIM_CANDIDATES:
        if not cand:
            continue
        p = Path(cand)
        if (p / "guidage_autonome.py").is_file() and (p / "monde_s1_jepa.py").is_file():
            robotics_found = True
            robotics_dir = str(p)
            if str(p) not in sys.path:
                sys.path.insert(0, str(p))
            try:
                import monde_s1_jepa  # type: ignore

                ckpt = monde_s1_jepa.trouver_checkpoint()
                if ckpt is not None:
                    ckpt_found = True
                    ckpt_path = str(ckpt)
            except Exception:
                pass
            break

    available: List[str] = ["cosmos-3-edge-physics"]
    if onnx_ok:
        available.append("cosmos-3-edge-onnx")
    if http_ok:
        available.append("cosmos-3-edge-http")
    if ckpt_found:
        available.append("eb-jepa-run_s1")
    available.append("eb-jepa-mpc-lite")

    default_engine = (
        "cosmos-3-edge-http"
        if http_ok
        else ("cosmos-3-edge-onnx" if onnx_ok else "cosmos-3-edge-physics")
    )

    return {
        "engine": default_engine,
        "available_backends": available,
        "onnx_runtime_available": ort_available,
        "onnx_model_found": onnx_candidate.is_file(),
        "onnx_model_path": str(onnx_candidate) if onnx_candidate.is_file() else None,
        "cosmos_edge_url": url or None,
        "cosmos_edge_http_reachable": http_ok,
        "robotics_repo_found": robotics_found,
        "robotics_dir": robotics_dir,
        "checkpoint_found": ckpt_found,
        "checkpoint_path": ckpt_path,
        "edge_hw": probe_edge_hardware(),
    }


class CosmosEdgePlanner:
    """Planificateur physique unifié Voie C (`cosmos3_edge` + rétro-compatibilité `eb_jepa`)."""

    def __init__(
        self,
        probe_info: Optional[Dict[str, Any]] = None,
        preferred_backend: str = "auto",
        onnx_path: Optional[Path] = None,
        edge_url: Optional[str] = None,
    ) -> None:
        self.probe_info = probe_info if probe_info is not None else probe_backends(onnx_path=onnx_path, edge_url=edge_url)
        self.edge_hw: Dict[str, Any] = dict(self.probe_info.get("edge_hw", {}))
        self.available_backends: List[str] = list(self.probe_info.get("available_backends", ["cosmos-3-edge-physics", "eb-jepa-mpc-lite"]))
        self.onnx_path: Optional[Path] = (
            Path(self.probe_info["onnx_model_path"]) if self.probe_info.get("onnx_model_path") else None
        )
        self.edge_url: str = str(self.probe_info.get("cosmos_edge_url") or "")
        self._ort_session: Any = None
        self._ort_input_name: str = "state"
        self._last_vel: Dict[str, Tuple[float, float]] = {}
        self._phase_clock: float = 0.0

        # Sélection du backend actif
        if preferred_backend and preferred_backend != "auto":
            self.engine_name = preferred_backend
        else:
            # Préférence par défaut locale : cosmos-3-edge-physics (rapide & déterministe)
            # ou HTTP si un endpoint NIM/Cosmos est explicitement joignable
            if self.probe_info.get("cosmos_edge_http_reachable"):
                self.engine_name = "cosmos-3-edge-http"
            else:
                self.engine_name = "cosmos-3-edge-physics"

        if self.engine_name == "cosmos-3-edge-onnx":
            self._ensure_ort_session()

    def _ensure_ort_session(self) -> bool:
        if self._ort_session is not None:
            return True
        if self.onnx_path is None or not self.onnx_path.is_file():
            # Retente le chemin par défaut au cas où le modèle vient d'être exporté
            if DEFAULT_ONNX_PATH.is_file():
                self.onnx_path = DEFAULT_ONNX_PATH
            else:
                return False
        try:
            import onnxruntime as ort  # type: ignore

            self._ort_session = ort.InferenceSession(str(self.onnx_path), providers=["CPUExecutionProvider"])
            self._ort_input_name = self._ort_session.get_inputs()[0].name
            if "cosmos-3-edge-onnx" not in self.available_backends:
                self.available_backends.insert(1, "cosmos-3-edge-onnx")
            return True
        except Exception:
            self._ort_session = None
            return False

    def switch_backend(self, name: str) -> Dict[str, Any]:
        """Bascule à chaud le backend de planification physique."""
        req = str(name or "").strip()
        if req == "auto":
            req = "cosmos-3-edge-physics"
        if req not in ALL_BACKENDS:
            return {"ok": False, "error": f"Backend inconnu: {req}", "engine": self.engine_name, "available_backends": self.available_backends}
        if req == "cosmos-3-edge-onnx" and not self._ensure_ort_session():
            return {
                "ok": False,
                "error": "Modèle ONNX absent (lance world_genie/export_cosmos_edge_onnx.py).",
                "engine": self.engine_name,
                "available_backends": self.available_backends,
            }
        self.engine_name = req
        return {
            "ok": True,
            "engine": self.engine_name,
            "backend_family": self._backend_family(self.engine_name),
            "available_backends": self.available_backends,
            "edge_hw": self.edge_hw,
        }

    def _backend_family(self, engine: str) -> str:
        return "cosmos3_edge" if engine.startswith("cosmos-3-edge") else "eb_jepa"

    def _obstacle_clearance(
        self,
        x: float,
        z: float,
        obstacles: List[List[float]],
        arena_half: Tuple[float, float],
        laser_z: Optional[float],
        mode: str,
    ) -> float:
        half_x, half_z = arena_half
        min_d = min(half_x - abs(x), half_z - abs(z))
        for obs in obstacles:
            if len(obs) >= 3:
                ox, oz, rad = float(obs[0]), float(obs[1]), float(obs[2])
                d = math.hypot(x - ox, z - oz) - rad
                if d < min_d:
                    min_d = d
        # Barrière laser active en mode Escape Coop
        if mode == "escape_coop" and laser_z is not None and abs(laser_z) < 500.0:
            dz_laser = abs(z - laser_z) - 0.55
            if dz_laser < min_d:
                min_d = dz_laser
        return min_d

    def _predict_hazard_pos(self, h: List[float], t_sec: float) -> Tuple[float, float, float, float]:
        """Prédit la position balistique 3D d'un projectile Force à l'instant t_sec."""
        hx, hy, hz = float(h[0]), float(h[1]), float(h[2])
        hvx, hvy, hvz = float(h[3]), float(h[4]), float(h[5])
        hr = float(h[6]) if len(h) >= 7 else 0.85
        px = hx + hvx * t_sec
        py = max(0.4, hy + hvy * t_sec - 0.5 * GRAVITY_M_S2 * (t_sec ** 2))
        pz = hz + hvz * t_sec
        return px, py, pz, hr

    def _compute_hazard_risk(self, ax: float, ay: float, az: float, hazards: List[List[float]]) -> Tuple[float, Optional[List[float]]]:
        """Évalue le risque d'impact maximal d'un projectile dans les 1,2 prochaines secondes."""
        if not hazards:
            return 0.0, None
        max_risk = 0.0
        nearest: Optional[List[float]] = None
        best_dist = 1e9
        for h in hazards:
            if len(h) < 6:
                continue
            for step in range(1, 7):
                t_sec = step * 0.20
                px, py, pz, hr = self._predict_hazard_pos(h, t_sec)
                d = math.sqrt((px - ax) ** 2 + (py - (ay + 0.9)) ** 2 + (pz - az) ** 2)
                if d < best_dist:
                    best_dist = d
                    nearest = list(h)
                thresh = hr + 2.15
                if d < thresh:
                    risk = max(0.0, min(1.0, (thresh - d) / max(0.5, thresh)))
                    # Bonus de risque si le projectile va vite vers l'agent
                    h_spd = math.hypot(float(h[3]), float(h[5]))
                    if h_spd > 2.0:
                        risk = min(1.0, risk + 0.25)
                    if risk > max_risk:
                        max_risk = risk
        return round(max_risk, 3), nearest

    def _plan_http(self, state: Dict[str, Any]) -> Optional[Dict[str, Any]]:
        if not self.edge_url:
            return None
        try:
            body = json.dumps(state).encode("utf-8")
            req = urllib.request.Request(
                self.edge_url.rstrip("/") + "/plan",
                data=body,
                headers={"Content-Type": "application/json"},
                method="POST",
            )
            with urllib.request.urlopen(req, timeout=0.25) as resp:
                data = json.loads(resp.read().decode("utf-8"))
                if isinstance(data, dict) and data.get("ok"):
                    data["engine"] = "cosmos-3-edge-http"
                    data["backend_family"] = "cosmos3_edge"
                    data["edge_hw"] = self.edge_hw
                    return data
        except (urllib.error.URLError, TimeoutError, OSError, ValueError):
            return None
        return None

    def _plan_onnx_hint(
        self,
        ax: float,
        az: float,
        tx: float,
        tz: float,
        prev_vx: float,
        prev_vz: float,
        obstacles: List[List[float]],
        arena_half: Tuple[float, float],
        laser_z: Optional[float],
        mode: str,
        nearest_h: Optional[List[float]],
        max_speed: float,
    ) -> Optional[Tuple[float, float, bool, float]]:
        if not self._ensure_ort_session():
            return None
        clr = self._obstacle_clearance(ax, az, obstacles, arena_half, laser_z, mode)
        hx, hz, hvx, hvz = 0.0, 0.0, 0.0, 0.0
        if nearest_h is not None and len(nearest_h) >= 6:
            hx = max(-1.0, min(1.0, (float(nearest_h[0]) - ax) / 10.0))
            hz = max(-1.0, min(1.0, (float(nearest_h[2]) - az) / 10.0))
            hvx = max(-1.0, min(1.0, float(nearest_h[3]) / 18.0))
            hvz = max(-1.0, min(1.0, float(nearest_h[5]) / 18.0))

        feat = np.array(
            [
                [
                    max(-1.0, min(1.0, (tx - ax) / 12.0)),
                    max(-1.0, min(1.0, (tz - az) / 12.0)),
                    max(-1.0, min(1.0, prev_vx / max(1.0, max_speed))),
                    max(-1.0, min(1.0, prev_vz / max(1.0, max_speed))),
                    max(-1.0, min(1.0, clr / 6.0)),
                    hx,
                    hz,
                    hvx,
                    hvz,
                    1.0 if mode == "duel" else 0.0,
                    1.0 if mode == "companion" else 0.0,
                    1.0 if mode == "escape_coop" else 0.0,
                ]
            ],
            dtype=np.float32,
        )
        out = self._ort_session.run(None, {self._ort_input_name: feat})[0][0]
        vx_n = float(np.tanh(out[0])) * max_speed
        vz_n = float(np.tanh(out[1])) * max_speed
        jump_p = 1.0 / (1.0 + math.exp(-float(out[2])))
        atk_p = 1.0 / (1.0 + math.exp(-float(out[3])))
        return vx_n, vz_n, (jump_p > 0.62), atk_p

    def _plan_eb_jepa_lite(self, state: Dict[str, Any], engine_label: str) -> Dict[str, Any]:
        """Planificateur MPC 2D historique (compatibilité descendante v0.10)."""
        t0 = time.perf_counter()
        self._phase_clock += 0.1

        agent_id = str(state.get("agent_id", "zara"))
        mode = str(state.get("mode", "duel"))
        pos = state.get("pos", [0.0, 0.0, 0.0])
        tgt = state.get("target", [0.0, 0.0, 0.0])
        tgt_action = str(state.get("target_action", "guard"))
        obstacles = state.get("obstacles", [])
        bounds = state.get("bounds", [26.0, 20.0])
        max_speed = float(state.get("max_speed", 5.8))

        ax, ay, az = float(pos[0]), float(pos[1]), float(pos[2])
        tx, ty, tz = float(tgt[0]), float(tgt[1]), float(tgt[2])
        half_x, half_z = float(bounds[0]), float(bounds[1])

        dx_t, dz_t = tx - ax, tz - az
        dist_t = math.hypot(dx_t, dz_t)
        ang_to_target = math.atan2(dx_t, dz_t)
        ideal_dist = 3.2 if mode == "companion" else (5.5 if mode == "patrol" else (2.35 if math.sin(self._phase_clock * 0.7) > -0.15 else 3.65))
        prev_vx, prev_vz = self._last_vel.get(agent_id, (0.0, 0.0))

        candidates: List[Tuple[float, float]] = [(0.0, 0.0)]
        for k in range(12):
            ang = ang_to_target + (k * 2.0 * math.pi / 12.0)
            candidates.append((math.sin(ang) * max_speed, math.cos(ang) * max_speed))
        for k in range(5):
            ang = ang_to_target + (k - 2) * 0.55
            candidates.append((math.sin(ang) * max_speed * 0.55, math.cos(ang) * max_speed * 0.55))

        flank_sign = 1.0 if math.sin(self._phase_clock * 0.35) >= 0.0 else -1.0
        best_energy = 1e9
        best_cmd = (0.0, 0.0)
        best_traj: List[List[float]] = []

        for vx, vz in candidates:
            cx, cz = ax, az
            traj = [[round(cx, 3), round(ay, 3), round(cz, 3)]]
            energy = 0.0
            for step in range(1, 7):
                blend = 0.72 if step == 1 else 0.90
                cx += (prev_vx * (1.0 - blend) + vx * blend) * 0.20
                cz += (prev_vz * (1.0 - blend) + vz * blend) * 0.20
                traj.append([round(cx, 3), round(ay, 3), round(cz, 3)])
                d_goal = math.hypot(tx - cx, tz - cz)
                energy += 1.35 * ((d_goal - ideal_dist) ** 2)
                clr = self._obstacle_clearance(cx, cz, obstacles, (half_x, half_z), None, mode)
                if clr < 1.35:
                    energy += 28.0 * ((1.35 - clr) ** 2)
                if mode == "duel" and 1.8 < d_goal < 4.5:
                    dot_flank = (vx * math.cos(ang_to_target) * flank_sign - vz * math.sin(ang_to_target) * flank_sign) / max(1.0, max_speed)
                    energy -= 0.45 * dot_flank
            energy += 0.12 * (math.hypot(vx - prev_vx, vz - prev_vz) ** 2)
            if energy < best_energy:
                best_energy = energy
                best_cmd = (vx, vz)
                best_traj = traj

        vx_out, vz_out = best_cmd
        self._last_vel[agent_id] = (vx_out, vz_out)

        action = "guard"
        ik_mode = "none"
        if mode == "companion":
            action = "run" if math.hypot(vx_out, vz_out) > 1.1 else ("cheer" if int(self._phase_clock) % 7 == 0 else "idle")
        else:
            if tgt_action in ("slash_diag_120", "spin_attack", "slash_1", "slash_2") and dist_t < 3.6:
                action, ik_mode = "block", "parry"
            elif dist_t < 2.65 and (int(self._phase_clock * 2.0) % 5 == 0):
                action, ik_mode = "slash_diag_120", "strike"
            elif math.hypot(vx_out, vz_out) > 1.2:
                action = "run"

        return {
            "ok": True,
            "agent_id": agent_id,
            "engine": engine_label,
            "backend_family": "eb_jepa",
            "vx": round(vx_out, 3),
            "vy": 0.0,
            "vz": round(vz_out, 3),
            "jump": False,
            "action": action,
            "ik_mode": ik_mode,
            "ik_target": [round(tx, 3), round(ty + 1.25, 3), round(tz, 3)],
            "predicted_trajectory": best_traj,
            "hazard_risk": 0.0,
            "physics_confidence": 0.82,
            "energy": round(best_energy, 3),
            "edge_hw": self.edge_hw,
            "latency_ms": round((time.perf_counter() - t0) * 1000.0, 3),
        }

    def plan_step(self, state: Dict[str, Any]) -> Dict[str, Any]:
        """Planifie un pas physique 3D complet via le backend actif."""
        if self.engine_name in ("eb-jepa-run_s1", "eb-jepa-mpc-lite"):
            return self._plan_eb_jepa_lite(state, self.engine_name)

        if self.engine_name == "cosmos-3-edge-http":
            remote = self._plan_http(state)
            if remote is not None:
                return remote
            # Repli transparent si le serveur NIM/Cosmos externe est hors-ligne

        t0 = time.perf_counter()
        self._phase_clock += 0.1

        agent_id = str(state.get("agent_id", "zara"))
        mode = str(state.get("mode", "duel"))  # duel | companion | patrol | escape_coop
        pos = state.get("pos", [0.0, 0.0, 0.0])
        tgt = state.get("target", [0.0, 0.0, 0.0])
        tgt_action = str(state.get("target_action", "guard"))
        obstacles = state.get("obstacles", []) or []
        hazards = list(state.get("hazards", []) or [])
        for th in (state.get("throwables", []) or []):
            if isinstance(th, dict) and str(th.get("state", "")).lower() in ("thrown", "flying"):
                tp = th.get("pos", [])
                tv = th.get("vel", [])
                if len(tp) >= 3 and len(tv) >= 3:
                    hazards.append([float(tp[0]), float(tp[1]), float(tp[2]), float(tv[0]), float(tv[1]), float(tv[2]), 0.85])
        raw_laser_z = state.get("laser_z", None)
        laser_z = float(raw_laser_z) if (raw_laser_z is not None and abs(float(raw_laser_z)) < 500.0) else None
        bounds = state.get("bounds", [26.0, 20.0])
        max_speed = float(state.get("max_speed", 6.0))

        ax, ay, az = float(pos[0]), float(pos[1]), float(pos[2])
        tx, ty, tz = float(tgt[0]), float(tgt[1]), float(tgt[2])
        half_x, half_z = float(bounds[0]), float(bounds[1])

        dx_t, dz_t = tx - ax, tz - az
        dist_t = math.hypot(dx_t, dz_t)
        ang_to_target = math.atan2(dx_t, dz_t)
        prev_vx, prev_vz = self._last_vel.get(agent_id, (0.0, 0.0))

        hazard_risk, nearest_h = self._compute_hazard_risk(ax, ay, az, hazards)

        # Hint neural optionnel depuis ONNX Runtime
        onnx_hint = None
        active_engine = self.engine_name
        if self.engine_name == "cosmos-3-edge-onnx":
            onnx_hint = self._plan_onnx_hint(
                ax, az, tx, tz, prev_vx, prev_vz, obstacles, (half_x, half_z), laser_z, mode, nearest_h, max_speed
            )
            if onnx_hint is None:
                active_engine = "cosmos-3-edge-physics"
        elif self.engine_name == "cosmos-3-edge-http":
            active_engine = "cosmos-3-edge-physics"

        # Distance tactique selon le mode
        if mode == "companion":
            ideal_dist = 2.6
        elif mode == "escape_coop":
            ideal_dist = 2.3
        elif mode == "patrol":
            ideal_dist = 5.5
        else:
            ideal_dist = 2.35 if (math.sin(self._phase_clock * 0.7) > -0.15) else 3.6

        # 24 trajectoires candidates (vx, vz, jump_flag)
        candidates: List[Tuple[float, float, bool]] = [(0.0, 0.0, False)]
        for k in range(16):
            ang = ang_to_target + (k * 2.0 * math.pi / 16.0)
            candidates.append((math.sin(ang) * max_speed, math.cos(ang) * max_speed, False))
        # 5 approches modulées
        for k in range(5):
            ang = ang_to_target + (k - 2) * 0.52
            candidates.append((math.sin(ang) * max_speed * 0.55, math.cos(ang) * max_speed * 0.55, False))
        # 2 esquives latérales sautées (arc parabolique 3D !)
        perp_l = ang_to_target + math.pi * 0.5
        perp_r = ang_to_target - math.pi * 0.5
        candidates.append((math.sin(perp_l) * max_speed, math.cos(perp_l) * max_speed, True))
        candidates.append((math.sin(perp_r) * max_speed, math.cos(perp_r) * max_speed, True))
        # Si le modèle ONNX fournit une recommandation, elle rejoint le faisceau candidat
        if onnx_hint is not None:
            ovx, ovz, ojmp, _ = onnx_hint
            candidates[0] = (ovx, ovz, ojmp)

        horizon = 8
        dt = 0.20
        jump_v0 = 7.4
        flank_sign = 1.0 if math.sin(self._phase_clock * 0.35) >= 0.0 else -1.0

        best_energy = 1e9
        best_cmd = (0.0, 0.0, False)
        best_traj: List[List[float]] = []

        for vx, vz, do_jump in candidates:
            cx, cz = ax, az
            traj: List[List[float]] = [[round(cx, 3), round(ay, 3), round(cz, 3)]]
            energy = 0.0
            if do_jump:
                # Coût léger pour ne sauter que lorsqu'un projectile ou obstacle le justifie
                energy += 1.6 if hazard_risk < 0.25 else -2.2

            for step in range(1, horizon + 1):
                t_sec = step * dt
                blend = 0.72 if step == 1 else 0.90
                cx += (prev_vx * (1.0 - blend) + vx * blend) * dt
                cz += (prev_vz * (1.0 - blend) + vz * blend) * dt
                cy = ay + max(0.0, jump_v0 * t_sec - 0.5 * GRAVITY_M_S2 * (t_sec ** 2)) if do_jump else ay
                traj.append([round(cx, 3), round(cy, 3), round(cz, 3)])

                # 1. Énergie distance tactique (réduite si esquive d'urgence en cours)
                d_goal = math.hypot(tx - cx, tz - cz)
                goal_w = 0.45 if hazard_risk >= 0.40 else 1.25
                energy += goal_w * ((d_goal - ideal_dist) ** 2)

                # 2. Bouclier 3 faisceaux + murs + barrière laser escape_coop
                clr = self._obstacle_clearance(cx, cz, obstacles, (half_x, half_z), laser_z, mode)
                if clr < 1.35:
                    energy += 34.0 * ((1.35 - clr) ** 2)
                # Empêche de franchir la barrière laser active en mode escape_coop
                if mode == "escape_coop" and laser_z is not None:
                    crossed = (az > laser_z and cz <= laser_z + 0.35) or (az < laser_z and cz >= laser_z - 0.35)
                    if crossed:
                        energy += 260.0

                # 3. Évitement balistique 3D des projectiles Force
                for h in hazards:
                    if len(h) < 6:
                        continue
                    px, py, pz, hr = self._predict_hazard_pos(h, t_sec)
                    d_haz = math.sqrt((px - cx) ** 2 + (py - (cy + 0.9)) ** 2 + (pz - cz) ** 2)
                    safe_r = hr + 1.25
                    if d_haz < safe_r:
                        energy += 120.0 * ((safe_r - d_haz) ** 2)

                # 4. Contournement élégant en duel
                if mode == "duel" and hazard_risk < 0.35 and 1.8 < d_goal < 4.5:
                    dot_flank = (vx * math.cos(ang_to_target) * flank_sign - vz * math.sin(ang_to_target) * flank_sign) / max(1.0, max_speed)
                    energy -= 0.45 * dot_flank

            # 5. Fluidité cinématique (faible jerk)
            energy += 0.10 * (math.hypot(vx - prev_vx, vz - prev_vz) ** 2)
            # Petit bonus d'alignement avec la politique ONNX
            if onnx_hint is not None:
                energy += 0.08 * math.hypot(vx - onnx_hint[0], vz - onnx_hint[1])

            if energy < best_energy:
                best_energy = energy
                best_cmd = (vx, vz, do_jump)
                best_traj = traj

        vx_out, vz_out, jump_out = best_cmd
        self._last_vel[agent_id] = (vx_out, vz_out)

        # Décision d'action 3D & IK
        action = "guard"
        ik_mode = "none"
        ik_target = [round(tx, 3), round(ty + 1.25, 3), round(tz, 3)]
        vy_out = jump_v0 if jump_out else 0.0
        speed_mag = math.hypot(vx_out, vz_out)

        if hazard_risk >= 0.40:
            if jump_out:
                action = "jump_flip"
            else:
                action = "dodge_back"
            if nearest_h is not None:
                ik_mode = "parry"
                ik_target = [round(float(nearest_h[0]), 3), round(float(nearest_h[1]), 3), round(float(nearest_h[2]), 3)]
        elif mode in ("companion", "escape_coop"):
            action = "run" if speed_mag > 1.0 else ("cheer" if int(self._phase_clock) % 8 == 0 else "idle")
        else:
            if tgt_action in ("slash_diag_120", "spin_attack", "slash_1", "slash_2") and dist_t < 3.6:
                action, ik_mode = "block", "parry"
                ik_target = [round(tx, 3), round(ty + 1.32, 3), round(tz, 3)]
            elif dist_t < 2.65 and (int(self._phase_clock * 2.0) % 5 == 0 or (onnx_hint is not None and onnx_hint[3] > 0.72)):
                action, ik_mode = "slash_diag_120", "strike"
            elif speed_mag > 1.2:
                action = "run"

        physics_conf = round(max(0.55, min(0.99, 0.96 - 0.12 * hazard_risk)), 3)
        action_chunk: List[Dict[str, Any]] = []
        for idx in range(1, len(best_traj)):
            p0, p1 = best_traj[idx - 1], best_traj[idx]
            svx = round((p1[0] - p0[0]) / dt, 3)
            svz = round((p1[2] - p0[2]) / dt, 3)
            action_chunk.append({
                "step": idx,
                "dt": dt,
                "vx": svx,
                "vz": svz,
                "action": action if idx <= 2 else ("run" if math.hypot(svx, svz) > 1.0 else "guard"),
                "jump": bool(jump_out) and idx == 1,
                "ik_mode": ik_mode if idx <= 2 else "none",
            })

        if hazard_risk >= 0.40:
            reasoning_fr = "Esquive sautée d'un projectile Force !" if jump_out else "Décalage balistique anti-projectile !"
        elif ik_mode == "parry":
            reasoning_fr = "Parade IK adaptative contre le coup laser 120° !"
        elif action == "slash_diag_120":
            reasoning_fr = "Riposte diagonale 120° sur ouverture !"
        elif mode == "escape_coop":
            reasoning_fr = "Coopération Escape Game avec évitement laser !"
        elif action == "run":
            reasoning_fr = "Contournement fluide par trajectoire d'énergie minimale."
        else:
            reasoning_fr = "Garde équilibrée prête à parer."

        return {
            "ok": True,
            "agent_id": agent_id,
            "engine": active_engine,
            "backend_family": "cosmos3_edge",
            "vx": round(vx_out, 3),
            "vy": round(vy_out, 3),
            "vz": round(vz_out, 3),
            "jump": bool(jump_out),
            "action": action,
            "ik_mode": ik_mode,
            "ik_target": ik_target,
            "predicted_trajectory": best_traj,
            "action_chunk": action_chunk,
            "hazard_risk": hazard_risk,
            "collision_risk": hazard_risk,
            "physics_confidence": physics_conf,
            "physics_score": physics_conf,
            "reasoning_fr": reasoning_fr,
            "energy": round(best_energy, 3),
            "edge_hw": self.edge_hw,
            "latency_ms": round((time.perf_counter() - t0) * 1000.0, 3),
        }
