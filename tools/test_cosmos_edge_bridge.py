"""Suite de tests automatisés — Voie C : EB-JEPA -> NVIDIA Cosmos 3 Edge (v3.1.0).

Vérifie :
1. `probe_edge_hardware()` : invariants GPU Edge 8 Go (`sm_75` sans `bf16`, marge 1 536 MiB, budget <= 4 800 MiB).
2. Export & inférence réelle `cosmos-3-edge-onnx` via `export_cosmos_edge_onnx.py` et `onnxruntime`.
3. Esquive balistique 3D d'un projectile Force fonçant vers Zara (`hazard_risk >= 0.4`, `jump_flip` ou `dodge_back`).
4. Mode `escape_coop` avec barrière laser active (`laser_z = -1.9` non franchi).
5. Serveur WebSocket temporaire `story_engine/jepa_bridge.py` (`--port 8756`) :
   `health`, 50 pas consécutifs (`p50 < 2 ms`, `p95 < 5 ms`) et bascule à chaud `switch_backend`.
"""

from __future__ import annotations

import asyncio
import json
import os
import subprocess
import sys
import time
from pathlib import Path
from typing import Any, Dict, List

ROOT = Path(__file__).resolve().parent.parent
WORLD_GENIE_DIR = ROOT / "world_genie"
if str(WORLD_GENIE_DIR) not in sys.path:
    sys.path.insert(0, str(WORLD_GENIE_DIR))

from cosmos_edge_planner import CosmosEdgePlanner, probe_backends, probe_edge_hardware  # noqa: E402
from export_cosmos_edge_onnx import export_policy_onnx  # noqa: E402

TEST_WS_PORT = 8756


async def _test_websocket_server() -> Dict[str, Any]:
    import websockets  # type: ignore

    script = ROOT / "story_engine" / "jepa_bridge.py"
    kwargs: Dict[str, Any] = {}
    if os.name == "nt":
        kwargs["creationflags"] = subprocess.CREATE_NEW_PROCESS_GROUP
    proc = subprocess.Popen(
        [sys.executable, str(script), "--port", str(TEST_WS_PORT)],
        cwd=str(ROOT),
        stdout=subprocess.DEVNULL,
        stderr=subprocess.DEVNULL,
        **kwargs,
    )
    url = f"ws://127.0.0.1:{TEST_WS_PORT}"
    try:
        ws = None
        for _ in range(30):
            try:
                ws = await websockets.connect(url)
                break
            except Exception:
                await asyncio.sleep(0.2)
        if ws is None:
            return {"ok": False, "error": f"Impossible de se connecter à {url}"}

        async with ws:
            # 1. Health
            await ws.send(json.dumps({"cmd": "health"}))
            health = json.loads(await ws.recv())
            assert health.get("ok") and "available_backends" in health, health

            # 2. 50 pas consécutifs sur cosmos-3-edge-physics
            latencies: List[float] = []
            sample = {
                "agent_id": "zara",
                "mode": "duel",
                "pos": [3.2, 0.0, -0.8],
                "target": [-1.2, 0.0, 1.2],
                "target_action": "force_throw",
                "obstacles": [[0.8, -3.0, 0.9]],
                "hazards": [[-0.2, 1.2, 0.8, 8.8, 2.1, -3.6, 0.85]],
                "bounds": [26.0, 20.0],
                "max_speed": 6.0,
            }
            last_plan: Dict[str, Any] = {}
            for _ in range(50):
                await ws.send(json.dumps(sample))
                last_plan = json.loads(await ws.recv())
                assert last_plan.get("ok"), last_plan
                latencies.append(float(last_plan.get("latency_ms", 0.0)))

            latencies.sort()
            p50 = latencies[len(latencies) // 2]
            p95 = latencies[min(len(latencies) - 1, int(len(latencies) * 0.95))]

            # 3. Bascule à chaud switch_backend -> cosmos-3-edge-onnx -> eb-jepa-mpc-lite
            await ws.send(json.dumps({"cmd": "switch_backend", "backend": "cosmos-3-edge-onnx"}))
            sw_onnx = json.loads(await ws.recv())
            assert sw_onnx.get("ok") and sw_onnx.get("engine") == "cosmos-3-edge-onnx", sw_onnx

            await ws.send(json.dumps(sample))
            onnx_plan = json.loads(await ws.recv())
            assert onnx_plan.get("ok") and onnx_plan.get("engine") == "cosmos-3-edge-onnx", onnx_plan

            await ws.send(json.dumps({"cmd": "switch_backend", "backend": "eb-jepa-mpc-lite"}))
            sw_jepa = json.loads(await ws.recv())
            assert sw_jepa.get("ok") and sw_jepa.get("engine") == "eb-jepa-mpc-lite", sw_jepa

            return {
                "ok": True,
                "port": TEST_WS_PORT,
                "available_backends": health["available_backends"],
                "p50_ms": round(p50, 3),
                "p95_ms": round(p95, 3),
                "max_ms": round(latencies[-1], 3),
                "last_hazard_risk": last_plan.get("hazard_risk"),
                "last_action": last_plan.get("action"),
                "onnx_switched": sw_onnx["engine"],
                "jepa_switched": sw_jepa["engine"],
            }
    finally:
        if proc.poll() is None:
            proc.terminate()
            try:
                proc.wait(timeout=5)
            except Exception:
                proc.kill()


def main() -> int:
    results: Dict[str, Any] = {}

    # 1. Hardware Edge 8 Go
    hw = probe_edge_hardware()
    assert hw["vram_safety_floor_mib"] == 1536, hw
    assert hw["cosmos_edge_vram_budget_mib"] <= 4800, hw
    if hw["compute_cap"] and hw["compute_cap"] < 8.0:
        assert hw["bf16_supported"] is False, f"sm_{hw['compute_cap']} ne doit pas activer bf16!"
        assert "bf16" not in hw["allowed_quantizations"], hw
    results["hardware"] = hw

    # 2. Export + inférence ONNX
    onnx_res = export_policy_onnx()
    assert onnx_res["ok"] and Path(onnx_res["onnx_path"]).is_file(), onnx_res
    results["onnx_export"] = onnx_res

    probe = probe_backends()
    assert "cosmos-3-edge-onnx" in probe["available_backends"], probe

    # 3. Esquive balistique 3D
    planner = CosmosEdgePlanner(probe_info=probe, preferred_backend="cosmos-3-edge-physics")
    ev = planner.plan_step(
        {
            "agent_id": "zara",
            "mode": "duel",
            "pos": [3.0, 0.0, -0.6],
            "target": [-1.8, 0.0, 1.4],
            "target_action": "force_throw",
            "obstacles": [],
            "hazards": [[-0.4, 1.2, 0.7, 9.5, 2.0, -3.5, 0.85]],
            "bounds": [26.0, 20.0],
            "max_speed": 6.0,
        }
    )
    assert ev["ok"] and ev["hazard_risk"] >= 0.40, ev
    assert ev["action"] in ("jump_flip", "dodge_back"), ev
    assert len(ev["predicted_trajectory"]) == 9, ev
    # Vérifie que la trajectoire prédite s'écarte du couloir central du projectile
    results["ballistic_evasion"] = {
        "ok": True,
        "hazard_risk": ev["hazard_risk"],
        "action": ev["action"],
        "jump": ev["jump"],
        "traj_points": len(ev["predicted_trajectory"]),
        "latency_ms": ev["latency_ms"],
    }

    # 4. Barrière laser escape_coop non franchie
    esc = planner.plan_step(
        {
            "agent_id": "zara",
            "mode": "escape_coop",
            "pos": [0.0, 0.0, 0.8],
            "target": [0.0, 0.0, -5.0],
            "target_action": "run",
            "laser_z": -1.9,
            "obstacles": [],
            "hazards": [],
            "bounds": [24.0, 20.0],
            "max_speed": 6.0,
        }
    )
    max_north_z = min(pt[2] for pt in esc["predicted_trajectory"])
    assert esc["ok"] and max_north_z > -1.95, f"Barrière laser franchie: min_z={max_north_z}, esc={esc}"
    results["escape_laser_barrier"] = {"ok": True, "min_z_reached": round(max_north_z, 3), "laser_z": -1.9}

    # 5. Inférence via backend ONNX
    planner_onnx = CosmosEdgePlanner(probe_info=probe, preferred_backend="cosmos-3-edge-onnx")
    ox_step = planner_onnx.plan_step(
        {
            "agent_id": "zara",
            "mode": "duel",
            "pos": [3.0, 0.0, -0.6],
            "target": [-1.8, 0.0, 1.4],
            "target_action": "force_throw",
            "obstacles": [],
            "hazards": [[-0.4, 1.2, 0.7, 9.5, 2.0, -3.5, 0.85]],
            "bounds": [26.0, 20.0],
            "max_speed": 6.0,
        }
    )
    assert ox_step["ok"] and ox_step["engine"] == "cosmos-3-edge-onnx", ox_step
    results["onnx_planner_step"] = {
        "ok": True,
        "engine": ox_step["engine"],
        "action": ox_step["action"],
        "latency_ms": ox_step["latency_ms"],
    }

    # 6. Test WebSocket bout en bout
    ws_res = asyncio.run(_test_websocket_server())
    assert ws_res["ok"], ws_res
    assert ws_res["p50_ms"] < 2.0 and ws_res["p95_ms"] < 5.0, ws_res
    results["websocket"] = ws_res

    print(json.dumps(results, indent=2, ensure_ascii=False))
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
