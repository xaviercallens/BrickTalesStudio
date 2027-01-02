# Voie C — Pont Physique Unifié `EB-JEPA → NVIDIA Cosmos 3 Edge` (`v3.1.0`)

Ce guide documente l'évolution du pont WebSocket `story_engine/jepa_bridge.py` (`v0.10.0`) vers une architecture de planification physique 3D unifiée compatible **GPU Edge 8 Go VRAM** (dont notre **NVIDIA GeForce RTX 2070 `sm_75`**) et **Meta Quest 3S** (export ONNX).

---

## 1. Architecture & Backends Interchangeables à Chaud

```mermaid
flowchart LR
    GODOT["Godot 4.7 + Jolt Physics\njepa_npc_client.gd"] <-->|"WebSocket ws://127.0.0.1:8746\n(80 ms / 12.5 Hz)"| BRIDGE["jepa_bridge.py\nCosmosEdgePlanner"]
    BRIDGE --> B1["cosmos-3-edge-physics\nBalistique 3D Force + Saut + Lasers\n(0 Go VRAM, < 1 ms/pas)"]
    BRIDGE --> B2["cosmos-3-edge-onnx\nPolitique neurale ONNX Runtime\n(renders/models/cosmos_edge_policy.onnx)"]
    BRIDGE --> B3["cosmos-3-edge-http\nServeur externe NIM / Cosmos 3 Edge\n(COSMOS_EDGE_URL)"]
    BRIDGE --> B4["eb-jepa-run_s1 / mpc-lite\nCompatibilité descendante v0.10\n(SocrateAI-Scientific-Robotics)"]
```

- **Bascule à chaud dans le jeu :** appuie sur la touche **`K`** en mode Arène Jouable (`StudioGallery.tscn`) pour alterner entre les backends disponibles sans redémarrer Godot.
- **Repli 0 dépendance :** si le serveur Python n'est pas lancé, `jepa_npc_client.gd` exécute le même planificateur physique 3D en GDScript pur.

---

## 2. Profil Matériel Edge 8 Go (`RTX 2070 Turing sm_75`)

`probe_edge_hardware()` interroge `nvidia-smi` au démarrage et applique automatiquement les invariants de sécurité matérielle :

| Paramètre | Valeur sur RTX 2070 (8 GiB) | Raison |
| :--- | :---: | :--- |
| **Compute Capability** | `7.5` (Turing `sm_75`) | Pas de support `bf16` matériel |
| **`bf16_supported`** | `false` | Évite les fallbacks lents ou erreurs CUDA |
| **Quantifications autorisées** | `["int8", "q4_k_m", "fp16"]` | Compatible Tensor Cores Turing & ONNX Runtime |
| **Plancher de sécurité VRAM** | `1 536 MiB` | Préserve Godot Forward+, Jolt & l'OS Windows |
| **Budget max Cosmos 3 Edge** | `<= 4 800 MiB` | `min(4800, vram_total - 3072)` |

### Profils de quantification Edge 8 Go recommandés

| Profil Cosmos 3 Edge | Format / Précision | VRAM estimée | RTX 2070 (8 Go `sm_75`) | T4 (16 Go) | Ada/Hopper (`sm_89+`) |
| :--- | :---: | :---: | :---: | :---: | :---: |
| **`int4_gguf_2.4b`** *(recommandé 8 Go)* | INT4 / GGUF | ~2,2 Go | **Oui** | Oui | Oui |
| **`int4_awq_4b`** | INT4 AWQ | ~3,4 Go | **Oui** *(si `>= 4,2 Go` libres)* | Oui | Oui |
| **`fp16_reasoner_2.4b`** | FP16 natif | ~5,1 Go | Serré avec Godot | **Oui** | Oui |
| **`fp8_edge_4b`** | FP8 natif | ~4,6 Go | Non (`sm_75` sans FP8 natif) | Non | **Oui** |
| **`eb-jepa-run_s1`** | FP16 PyTorch | ~43,7 Mo | **Oui** | Oui | Oui |
| **`cosmos-3-edge-physics`** | NumPy / GDScript pur | 0 Mo | **Oui (< 1 ms/pas)** | Oui | Oui |

> **Action Chunking 8 pas (zéro blocage 60 Hz)** : chaque réponse renvoie également un bloc prédictif de 8 pas (`action_chunk` / `predicted_trajectory` sur `1,6 s`) consommé progressivement côté Godot entre deux paquets WebSocket.

---

## 3. Protocole WebSocket (`ws://127.0.0.1:8746`)

### Commandes de contrôle
- **État & matériel :** `{"cmd": "health"}` ou `{"cmd": "capabilities"}` → retourne `engine`, `backend_family`, `available_backends`, `edge_hw` et `probe_info`.
- **Changement à chaud :** `{"cmd": "switch_backend", "backend": "cosmos-3-edge-onnx"}` (alias `set_backend`).

### Requête de planification physique 3D
```json
{
  "agent_id": "zara",
  "mode": "duel",
  "pos": [3.0, 0.0, -0.6],
  "target": [-1.8, 0.0, 1.4],
  "target_action": "force_throw",
  "obstacles": [[1.5, -2.5, 0.9]],
  "hazards": [[-0.4, 1.2, 0.7, 9.5, 2.0, -3.5, 0.85]],
  "laser_z": -1.9,
  "bounds": [26.0, 20.0],
  "max_speed": 6.0
}
```

### Réponse (rétro-compatible `v0.10` + enrichissements `v3.1`)
- `vx`, `vy`, `vz`, `jump` (`bool` : arc parabolique d'esquive 3D)
- `action` (`jump_flip`, `dodge_back`, `block`, `slash_diag_120`, `run`, `guard`, `idle`)
- `ik_mode` / `ik_target` (ciblage adaptatif sabre/projectile Force)
- `predicted_trajectory` (**9 points 3D** `[x, y, z]` sur horizon `1,6 s`)
- `hazard_risk` ($\in [0, 1]$) & `physics_confidence` ($\in [0.55, 0.99]$)
- `engine`, `backend_family` (`cosmos3_edge` | `eb_jepa`), `edge_hw`, `latency_ms`

---

## 4. Export ONNX Edge & Connecteur HTTP Externe

### Export ONNX local (`renders/models/cosmos_edge_policy.onnx`, hors Git)
```bash
python world_genie/export_cosmos_edge_onnx.py
python story_engine/jepa_bridge.py --backend cosmos-3-edge-onnx --self-test
```

### Connecteur HTTP NIM / Cosmos 3 Edge distant
Définis simplement la variable d'environnement `COSMOS_EDGE_URL=http://<host>:<port>` : le pont sonde `/health` au démarrage et envoie chaque état sur `/plan` (timeout `250 ms` avec repli immédiat transparent sur `cosmos-3-edge-physics`).

---

## 5. Tests & Benchmarks
```bash
python story_engine/jepa_bridge.py --self-test
python story_engine/jepa_bridge.py --benchmark
python tools/test_cosmos_edge_bridge.py
```
Voir également [docs/ARCHITECTURE_V3_GENIE_WORLD.md](ARCHITECTURE_V3_GENIE_WORLD.md).
