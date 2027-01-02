"""BrickTales Studio — Pont WebSocket Physique Unifié : EB-JEPA -> NVIDIA Cosmos 3 Edge (Voie C, v3.1).

Évolution directe du pont `v0.10.0` conservant la rétro-compatibilité complète sur
`ws://127.0.0.1:8746` tout en ajoutant :
- **Profil matériel Edge 8 Go VRAM** (`sm_75` RTX 2070 : FP16/INT8/Q4_K_M, jamais `bf16`).
- **Backends interchangeables à chaud** (`switch_backend` WebSocket ou `--backend`) :
  * `cosmos-3-edge-physics` (défaut local : balistique 3D Force, saut parabolique, barrière laser)
  * `cosmos-3-edge-onnx`    (politique neurale exportée via `onnxruntime`)
  * `cosmos-3-edge-http`    (serveur NIM / Cosmos 3 Edge externe via `COSMOS_EDGE_URL`)
  * `eb-jepa-run_s1`        (`SocrateAI-Scientific-Robotics` + `run_s1/latest.pt`)
  * `eb-jepa-mpc-lite`      (repli 2D NumPy léger)

Usage :
    python story_engine/jepa_bridge.py                      # ws://127.0.0.1:8746
    python story_engine/jepa_bridge.py --backend auto --self-test
    python story_engine/jepa_bridge.py --benchmark
"""

from __future__ import annotations

import argparse
import asyncio
import json
import os
import sys
import time
from pathlib import Path
from typing import Any, Dict, List

ROOT_DIR = Path(__file__).resolve().parent.parent
WORLD_GENIE_DIR = ROOT_DIR / "world_genie"
if str(WORLD_GENIE_DIR) not in sys.path:
    sys.path.insert(0, str(WORLD_GENIE_DIR))

from cosmos_edge_planner import CosmosEdgePlanner, probe_backends, probe_edge_hardware  # noqa: E402

HOST = "127.0.0.1"
PORT = int(os.environ.get("BRICKTALES_JEPA_PORT", "8746"))


def _probe_local_eb_jepa() -> Dict[str, Any]:
    """Alias conservé pour compatibilité ascendante."""
    return probe_backends()


class BrickJepaPlanner(CosmosEdgePlanner):
    """Alias rétro-compatible de CosmosEdgePlanner."""


def run_benchmark(planner: CosmosEdgePlanner, steps: int = 50) -> Dict[str, Any]:
    sample = {
        "agent_id": "zara",
        "mode": "duel",
        "pos": [3.5, 0.0, -1.0],
        "target": [0.0, 0.0, 1.0],
        "target_action": "force_throw",
        "obstacles": [[1.5, -2.5, 0.9]],
        "hazards": [[0.2, 1.3, 0.8, 7.2, 2.2, -3.8, 0.85]],
        "bounds": [26.0, 20.0],
        "max_speed": 6.0,
    }
    latencies: List[float] = []
    last_res: Dict[str, Any] = {}
    for _ in range(steps):
        last_res = planner.plan_step(sample)
        latencies.append(float(last_res.get("latency_ms", 0.0)))
    latencies.sort()
    p50 = latencies[len(latencies) // 2]
    p95 = latencies[min(len(latencies) - 1, int(len(latencies) * 0.95))]
    return {
        "steps": steps,
        "engine": planner.engine_name,
        "p50_ms": round(p50, 3),
        "p95_ms": round(p95, 3),
        "max_ms": round(latencies[-1], 3),
        "last_hazard_risk": last_res.get("hazard_risk", 0.0),
        "last_action": last_res.get("action"),
    }


async def _run_server(host: str, port: int, planner: CosmosEdgePlanner) -> None:
    import websockets  # type: ignore

    async def handler(websocket: Any) -> None:
        try:
            async for raw in websocket:
                try:
                    msg = json.loads(raw)
                except Exception:
                    await websocket.send(json.dumps({"ok": False, "error": "invalid_json"}))
                    continue

                cmd = msg.get("cmd")
                if cmd in ("health", "capabilities"):
                    await websocket.send(
                        json.dumps(
                            {
                                "ok": True,
                                "protocol_version": "3.1-cosmos-edge",
                                "engine": planner.engine_name,
                                "backend_family": planner._backend_family(planner.engine_name),
                                "available_backends": planner.available_backends,
                                "edge_hw": planner.edge_hw,
                                "probe_info": planner.probe_info,
                            }
                        )
                    )
                    continue

                if cmd in ("switch_backend", "set_backend"):
                    sw = planner.switch_backend(str(msg.get("backend", "auto")))
                    await websocket.send(json.dumps(sw))
                    continue

                reply = planner.plan_step(msg)
                await websocket.send(json.dumps(reply))
        except Exception:
            pass

    print(
        f"[COSMOS-EDGE-BRIDGE] WebSocket prêt sur ws://{host}:{port} "
        f"(moteur={planner.engine_name}, disponibles={planner.available_backends}, "
        f"GPU={planner.edge_hw.get('gpu_name')}, budget={planner.edge_hw.get('cosmos_edge_vram_budget_mib')} MiB)",
        flush=True,
    )
    async with websockets.serve(handler, host, port):
        await asyncio.Future()


def main() -> int:
    parser = argparse.ArgumentParser(description="BrickTales Studio — Pont WebSocket EB-JEPA -> NVIDIA Cosmos 3 Edge")
    parser.add_argument("--host", default=HOST)
    parser.add_argument("--port", type=int, default=PORT)
    parser.add_argument(
        "--backend",
        default="auto",
        choices=("auto", "cosmos-3-edge-physics", "cosmos-3-edge-onnx", "cosmos-3-edge-http", "eb-jepa-run_s1", "eb-jepa-mpc-lite"),
    )
    parser.add_argument("--self-test", action="store_true", help="Teste duel classique + esquive balistique Force")
    parser.add_argument("--benchmark", action="store_true", help="Exécute 50 pas consécutifs et affiche p50/p95")
    args = parser.parse_args()

    probe = probe_backends()
    planner = CosmosEdgePlanner(probe_info=probe, preferred_backend=args.backend)

    if args.benchmark:
        bench = run_benchmark(planner, steps=50)
        print("[COSMOS-EDGE-BENCH]", json.dumps(bench, ensure_ascii=False))
        return 0

    if args.self_test:
        print("[COSMOS-EDGE-SELFTEST] Hardware :", json.dumps(probe_edge_hardware(), ensure_ascii=False))
        print("[COSMOS-EDGE-SELFTEST] Backends :", json.dumps(probe["available_backends"], ensure_ascii=False))

        # Test 1 : Duel classique (rétro-compatibilité v0.10)
        sample_duel = {
            "agent_id": "zara",
            "mode": "duel",
            "pos": [4.5, 0.0, -2.0],
            "target": [0.0, 0.0, 0.0],
            "target_action": "slash_diag_120",
            "obstacles": [[2.2, -1.0, 0.9]],
            "bounds": [26.0, 20.0],
        }
        res1 = planner.plan_step(sample_duel)
        print("[COSMOS-EDGE-SELFTEST] Duel    :", json.dumps(res1, ensure_ascii=False))
        assert res1["ok"] and len(res1["predicted_trajectory"]) >= 7
        assert res1["action"] in ("block", "run", "guard", "slash_diag_120")

        # Test 2 : Esquive balistique d'un projectile Force fonçant vers Zara
        sample_haz = {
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
        res2 = planner.plan_step(sample_haz)
        print("[COSMOS-EDGE-SELFTEST] Evasion :", json.dumps(res2, ensure_ascii=False))
        assert res2["ok"] and res2["hazard_risk"] >= 0.40
        assert res2["action"] in ("jump_flip", "dodge_back")
        print(
            f"[COSMOS-EDGE-SELFTEST] OK (engine={res2['engine']}, latence={res2['latency_ms']} ms, "
            f"hazard_risk={res2['hazard_risk']}, action={res2['action']})"
        )
        return 0

    try:
        asyncio.run(_run_server(args.host, args.port, planner))
    except KeyboardInterrupt:
        pass
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
