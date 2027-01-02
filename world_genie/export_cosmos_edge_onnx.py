"""BrickTales Studio v3.1 — Exportateur ONNX Léger pour Cosmos 3 Edge (CPU/8 Go VRAM).

Exporte une petite politique physique `CosmosEdgePolicyNet` (MLP 12 -> 32 -> 32 -> 4 :
`[vx_norm, vz_norm, jump_logit, attack_logit]`) au format ONNX dans
`renders/models/cosmos_edge_policy.onnx` (hors Git) et vérifie immédiatement
l'inférence via `onnxruntime`.

Usage :
    python world_genie/export_cosmos_edge_onnx.py
"""

from __future__ import annotations

import argparse
import json
import time
from pathlib import Path
from typing import Dict, Any

import numpy as np

ROOT_DIR = Path(__file__).resolve().parent.parent
DEFAULT_OUT = ROOT_DIR / "renders" / "models" / "cosmos_edge_policy.onnx"


def export_policy_onnx(out_path: Path = DEFAULT_OUT) -> Dict[str, Any]:
    import onnxruntime as ort  # type: ignore
    import torch
    import torch.nn as nn

    torch.manual_seed(42)

    class CosmosEdgePolicyNet(nn.Module):
        def __init__(self) -> None:
            super().__init__()
            self.fc1 = nn.Linear(12, 32)
            self.fc2 = nn.Linear(32, 32)
            self.out = nn.Linear(32, 4)
            # Initialisation physique cohérente : poursuit la cible, saute si projectile proche
            with torch.no_grad():
                nn.init.normal_(self.fc1.weight, std=0.08)
                nn.init.zeros_(self.fc1.bias)
                nn.init.normal_(self.fc2.weight, std=0.08)
                nn.init.zeros_(self.fc2.bias)
                nn.init.normal_(self.out.weight, std=0.05)
                nn.init.zeros_(self.out.bias)
                # Canal 0/1 : suivi dx/dz de la cible
                self.fc1.weight[0, 0] = 1.6
                self.fc1.weight[1, 1] = 1.6
                self.fc2.weight[0, 0] = 1.2
                self.fc2.weight[1, 1] = 1.2
                self.out.weight[0, 0] = 1.0
                self.out.weight[1, 1] = 1.0
                # Canal 2 : évitement latéral + saut si projectile rapide
                self.fc1.weight[2, 7] = 1.4
                self.fc1.weight[2, 8] = 1.4
                self.fc2.weight[2, 2] = 1.2
                self.out.weight[2, 2] = 1.2
                self.out.bias[2] = -0.3

        def forward(self, state: torch.Tensor) -> torch.Tensor:
            h = torch.tanh(self.fc1(state))
            h = torch.tanh(self.fc2(h))
            return self.out(h)

    model = CosmosEdgePolicyNet().eval()
    out_path.parent.mkdir(parents=True, exist_ok=True)
    dummy = torch.zeros(1, 12, dtype=torch.float32)

    exported_with = "torch.onnx.export(dynamo=False)"
    try:
        torch.onnx.export(
            model,
            dummy,
            str(out_path),
            export_params=True,
            opset_version=17,
            do_constant_folding=True,
            input_names=["state"],
            output_names=["action"],
            dynamo=False,
        )
    except Exception:
        # Fallback propre via torch.onnx.export par défaut si dynamo=False non accepté
        exported_with = "torch.onnx.export(default)"
        torch.onnx.export(
            model,
            dummy,
            str(out_path),
            export_params=True,
            opset_version=17,
            input_names=["state"],
            output_names=["action"],
        )

    # Vérification immédiate via ONNX Runtime
    sess = ort.InferenceSession(str(out_path), providers=["CPUExecutionProvider"])
    in_name = sess.get_inputs()[0].name
    sample = np.zeros((1, 12), dtype=np.float32)
    sample[0, 0] = 0.45
    sample[0, 1] = -0.30
    sample[0, 7] = 0.85

    t0 = time.perf_counter()
    for _ in range(50):
        pred = sess.run(None, {in_name: sample})[0]
    avg_ms = round(((time.perf_counter() - t0) / 50.0) * 1000.0, 4)

    return {
        "ok": True,
        "onnx_path": str(out_path),
        "size_kb": round(out_path.stat().st_size / 1024.0, 2),
        "exported_with": exported_with,
        "sample_output": [round(float(x), 4) for x in pred[0]],
        "avg_latency_ms": avg_ms,
        "providers": sess.get_providers(),
    }


def main() -> int:
    parser = argparse.ArgumentParser(description="Export ONNX léger Cosmos 3 Edge")
    parser.add_argument("--out", type=Path, default=DEFAULT_OUT)
    args = parser.parse_args()
    res = export_policy_onnx(args.out)
    print(json.dumps(res, indent=2, ensure_ascii=False))
    return 0 if res.get("ok") else 1


if __name__ == "__main__":
    raise SystemExit(main())
