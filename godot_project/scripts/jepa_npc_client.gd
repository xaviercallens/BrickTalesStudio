class_name JepaNpcClient
extends Node3D

## Client WebSocket Physique Unifié : EB-JEPA -> NVIDIA Cosmos 3 Edge (Voie C, v3.1).
## - Se connecte en asynchrone à `ws://127.0.0.1:8746` (`story_engine/jepa_bridge.py`).
## - Supporte la bascule à chaud (`cycle_backend()`, touche `K`) entre :
##   `cosmos-3-edge-physics` <-> `cosmos-3-edge-onnx` <-> `eb-jepa-run_s1` <-> `eb-jepa-mpc-lite`.
## - Prédiction balistique 3D des projectiles Force (`hazards`) + barrière laser `escape_coop`
##   + repli heuristique pur GDScript si Python n'est pas lancé.
## - Visualiseur 3D 9 nœuds / 8 segments avec arc de saut et couleur orange-rouge si `hazard_risk > 0.35`.

signal status_changed(connected: bool, engine_name: String)

const WS_URL: String = "ws://127.0.0.1:8746"
const BrickMat := preload("res://scripts/brick_materials.gd")

const CYCLE_ORDER := [
	"cosmos-3-edge-physics",
	"cosmos-3-edge-onnx",
	"eb-jepa-run_s1",
	"eb-jepa-mpc-lite",
]

var enabled: bool = true
var ws_connected: bool = false
var engine_name: String = "gdscript-edge-fallback"
var backend_family: String = "cosmos3_edge"
var available_backends: Array = ["cosmos-3-edge-physics", "eb-jepa-mpc-lite"]
var debug_trajectories: bool = false
var _backend_cycle_idx: int = 0

var last_cmd: Dictionary = {
	"vx": 0.0,
	"vy": 0.0,
	"vz": 0.0,
	"jump": false,
	"action": "guard",
	"ik_mode": "none",
	"ik_target": [0.0, 1.3, 0.0],
	"predicted_trajectory": [],
	"hazard_risk": 0.0,
	"physics_confidence": 0.9,
	"energy": 0.0,
	"latency_ms": 0.0,
}

var _ws: WebSocketPeer = WebSocketPeer.new()
var _send_accum: float = 0.0
var _reconnect_timer: float = 0.0
var _phase_clock: float = 0.0
var _prev_vel: Vector2 = Vector2.ZERO
var _health_requested: bool = false

# Visualiseur pédagogique 3D des trajectoires prédites (9 jalons lumineux + 8 segments)
var _viz_root: Node3D
var _viz_nodes: Array[MeshInstance3D] = []
var _viz_segs: Array[MeshInstance3D] = []
var _viz_safe_mats: Array[Material] = []
var _viz_warn_mats: Array[Material] = []


func _ready() -> void:
	_build_trajectory_visualizer()
	_try_connect()


func _build_trajectory_visualizer() -> void:
	_viz_root = Node3D.new()
	_viz_root.name = "JepaTrajectoryViz"
	_viz_root.visible = debug_trajectories
	add_child(_viz_root)

	var orb_mesh := SphereMesh.new()
	orb_mesh.radius = 0.14
	orb_mesh.height = 0.28
	var seg_mesh := CylinderMesh.new()
	seg_mesh.top_radius = 0.04
	seg_mesh.bottom_radius = 0.04
	seg_mesh.height = 1.0

	for i in range(9):
		var frac := float(i) / 8.0
		var col_safe := Color("#00E5FF").lerp(Color("#A855F7"), frac)
		var col_warn := Color("#FF3B30").lerp(Color("#FF9500"), frac)
		var m_safe := BrickMat.plasma_glow(col_safe, 4.2)
		var m_warn := BrickMat.plasma_glow(col_warn, 5.2)
		_viz_safe_mats.append(m_safe)
		_viz_warn_mats.append(m_warn)

		var mi := MeshInstance3D.new()
		mi.mesh = orb_mesh
		mi.material_override = m_safe
		mi.visible = false
		_viz_root.add_child(mi)
		_viz_nodes.append(mi)

		if i < 8:
			var sm := MeshInstance3D.new()
			sm.mesh = seg_mesh
			sm.material_override = m_safe
			sm.visible = false
			_viz_root.add_child(sm)
			_viz_segs.append(sm)


func _try_connect() -> void:
	_health_requested = false
	_ws = WebSocketPeer.new()
	var err := _ws.connect_to_url(WS_URL)
	if err != OK:
		ws_connected = false


func set_debug_trajectory_visible(show: bool) -> void:
	debug_trajectories = show
	if _viz_root:
		_viz_root.visible = show


func cycle_backend() -> String:
	var pool: Array = available_backends if available_backends.size() > 1 else CYCLE_ORDER
	var cur_idx := pool.find(engine_name)
	var next_idx := (cur_idx + 1) % pool.size() if cur_idx >= 0 else ((_backend_cycle_idx + 1) % pool.size())
	_backend_cycle_idx = next_idx
	var next_name := str(pool[next_idx])

	if ws_connected and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
		_ws.send_text(JSON.stringify({"cmd": "switch_backend", "backend": next_name}))
	else:
		engine_name = next_name
		backend_family = "cosmos3_edge" if next_name.begins_with("cosmos-3-edge") else "eb_jepa"
	return next_name


func _short_engine_label() -> String:
	if engine_name.begins_with("cosmos-3-edge-onnx"):
		return "Cosmos3-ONNX"
	elif engine_name.begins_with("cosmos-3-edge-http"):
		return "Cosmos3-HTTP"
	elif engine_name.begins_with("cosmos-3-edge"):
		return "Cosmos3-Edge"
	elif engine_name.begins_with("eb-jepa"):
		return "EB-JEPA"
	return "Local-Edge"


func get_status_text() -> String:
	var prefix := "WS-" if ws_connected else "Local-"
	var risk := float(last_cmd.get("hazard_risk", 0.0))
	var alert := " !Esquive" if risk > 0.35 else ""
	return "%s%s%s" % [prefix, _short_engine_label(), alert]


func get_hud_badge(show_traj: bool = false) -> String:
	var base := get_status_text()
	if show_traj:
		return base + "+Traj"
	return base


func step_agent(
	delta: float,
	agent: Node3D,
	target: Node3D,
	target_action: String = "guard",
	mode: String = "duel",
	obstacles: Array = [],
	hazards: Array = [],
	laser_z: float = 9999.0
) -> Dictionary:
	_phase_clock += delta
	_poll_websocket(delta)

	if not enabled or not is_instance_valid(agent) or not is_instance_valid(target):
		return last_cmd

	_send_accum += delta
	if _send_accum >= 0.08:
		_send_accum = 0.0
		if ws_connected and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
			var payload := {
				"agent_id": agent.name,
				"mode": mode,
				"pos": [agent.global_position.x, agent.global_position.y, agent.global_position.z],
				"target": [target.global_position.x, target.global_position.y, target.global_position.z],
				"target_action": target_action,
				"obstacles": obstacles,
				"hazards": hazards,
				"bounds": [26.0, 20.0],
				"max_speed": 6.0,
			}
			if absf(laser_z) < 500.0:
				payload["laser_z"] = laser_z
			_ws.send_text(JSON.stringify(payload))
		else:
			last_cmd = _compute_local_edge_plan(agent.global_position, target.global_position, target_action, mode, hazards, laser_z)
			_update_trajectory_viz(last_cmd.get("predicted_trajectory", []), float(last_cmd.get("hazard_risk", 0.0)))

	return last_cmd


func _poll_websocket(delta: float) -> void:
	_ws.poll()
	var st := _ws.get_ready_state()
	if st == WebSocketPeer.STATE_OPEN:
		if not ws_connected:
			ws_connected = true
			engine_name = "cosmos-3-edge-physics"
			backend_family = "cosmos3_edge"
			status_changed.emit(true, engine_name)
		if not _health_requested:
			_health_requested = true
			_ws.send_text(JSON.stringify({"cmd": "health"}))
		while _ws.get_available_packet_count() > 0:
			var txt := _ws.get_packet().get_string_from_utf8()
			var parsed: Variant = JSON.parse_string(txt)
			if typeof(parsed) == TYPE_DICTIONARY and bool(parsed.get("ok", false)):
				if parsed.has("available_backends"):
					available_backends = parsed.get("available_backends", available_backends)
				if parsed.has("engine"):
					engine_name = str(parsed.get("engine", engine_name))
				if parsed.has("backend_family"):
					backend_family = str(parsed.get("backend_family", backend_family))
				if parsed.has("predicted_trajectory"):
					last_cmd = parsed
					_update_trajectory_viz(last_cmd.get("predicted_trajectory", []), float(last_cmd.get("hazard_risk", 0.0)))
	elif st == WebSocketPeer.STATE_CLOSED:
		if ws_connected:
			ws_connected = false
			engine_name = "gdscript-edge-fallback"
			backend_family = "cosmos3_edge"
			status_changed.emit(false, engine_name)
		_reconnect_timer += delta
		if _reconnect_timer >= 4.0:
			_reconnect_timer = 0.0
			_try_connect()


func _compute_local_edge_plan(
	apos: Vector3,
	tpos: Vector3,
	target_action: String,
	mode: String,
	hazards: Array,
	laser_z: float
) -> Dictionary:
	# Même planificateur physique 3D que `cosmos_edge_planner.py` en pur GDScript (repli 0 dépendance)
	var dx := tpos.x - apos.x
	var dz := tpos.z - apos.z
	var dist := sqrt(dx * dx + dz * dz)
	var ang_to := atan2(dx, dz)
	var ideal_dist := 2.6 if (mode == "companion" or mode == "escape_coop") else (2.4 if sin(_phase_clock * 0.7) > -0.15 else 3.6)
	var max_spd := 6.0
	var flank_sign := 1.0 if sin(_phase_clock * 0.35) >= 0.0 else -1.0

	var haz_risk := 0.0
	var nearest_h := Vector3.ZERO
	var has_h := false
	for h in hazards:
		if typeof(h) == TYPE_ARRAY and h.size() >= 6:
			var hp := Vector3(float(h[0]), float(h[1]), float(h[2]))
			var hv := Vector3(float(h[3]), float(h[4]), float(h[5]))
			var hr := float(h[6]) if h.size() >= 7 else 0.85
			has_h = true
			nearest_h = hp
			for step in range(1, 7):
				var ts := float(step) * 0.20
				var px := hp.x + hv.x * ts
				var py := maxf(0.4, hp.y + hv.y * ts - 4.905 * ts * ts)
				var pz := hp.z + hv.z * ts
				var dh := Vector3(px - apos.x, py - (apos.y + 0.9), pz - apos.z).length()
				var th := hr + 2.15
				if dh < th:
					var rk := clampf((th - dh) / maxf(0.5, th), 0.0, 1.0)
					if Vector2(hv.x, hv.z).length() > 2.0:
						rk = minf(1.0, rk + 0.25)
					haz_risk = maxf(haz_risk, rk)

	var best_e := 1e9
	var best_v := Vector2.ZERO
	var best_jump := false
	var best_traj: Array = []

	for k in range(15):
		var cand := Vector2.ZERO
		var do_jump := false
		if k > 0 and k <= 12:
			var ang := ang_to + float(k - 1) * (TAU / 12.0)
			cand = Vector2(sin(ang) * max_spd, cos(ang) * max_spd)
		elif k == 13:
			var ang_l := ang_to + PI * 0.5
			cand = Vector2(sin(ang_l) * max_spd, cos(ang_l) * max_spd)
			do_jump = true
		elif k == 14:
			var ang_r := ang_to - PI * 0.5
			cand = Vector2(sin(ang_r) * max_spd, cos(ang_r) * max_spd)
			do_jump = true

		var cx := apos.x
		var cz := apos.z
		var traj: Array = [[cx, apos.y, cz]]
		var energy := (1.6 if haz_risk < 0.25 else -2.2) if do_jump else 0.0
		for step in range(1, 9):
			var ts := float(step) * 0.20
			var blend := 0.72 if step == 1 else 0.90
			var sv := _prev_vel.lerp(cand, blend)
			cx += sv.x * 0.20
			cz += sv.y * 0.20
			var cy := apos.y + maxf(0.0, 7.4 * ts - 4.905 * ts * ts) if do_jump else apos.y
			traj.append([cx, cy, cz])

			var d_goal := Vector2(tpos.x - cx, tpos.z - cz).length()
			energy += (0.45 if haz_risk >= 0.40 else 1.25) * pow(d_goal - ideal_dist, 2.0)
			var wall_clr := minf(26.0 - absf(cx), 20.0 - absf(cz))
			if mode == "escape_coop" and absf(laser_z) < 500.0:
				wall_clr = minf(wall_clr, absf(cz - laser_z) - 0.55)
				var crossed := (apos.z > laser_z and cz <= laser_z + 0.35) or (apos.z < laser_z and cz >= laser_z - 0.35)
				if crossed:
					energy += 260.0
			if wall_clr < 1.35:
				energy += 34.0 * pow(1.35 - wall_clr, 2.0)
			for h in hazards:
				if typeof(h) == TYPE_ARRAY and h.size() >= 6:
					var hp := Vector3(float(h[0]), float(h[1]), float(h[2]))
					var hv := Vector3(float(h[3]), float(h[4]), float(h[5]))
					var hr := float(h[6]) if h.size() >= 7 else 0.85
					var px := hp.x + hv.x * ts
					var py := maxf(0.4, hp.y + hv.y * ts - 4.905 * ts * ts)
					var pz := hp.z + hv.z * ts
					var dh := Vector3(px - cx, py - (cy + 0.9), pz - cz).length()
					if dh < hr + 1.25:
						energy += 120.0 * pow((hr + 1.25) - dh, 2.0)
			if mode == "duel" and haz_risk < 0.35 and d_goal > 1.8 and d_goal < 4.5:
				var tang := Vector2(cos(ang_to) * flank_sign, -sin(ang_to) * flank_sign)
				energy -= 0.45 * cand.dot(tang) / max_spd
		energy += 0.10 * cand.distance_squared_to(_prev_vel)
		if energy < best_e:
			best_e = energy
			best_v = cand
			best_jump = do_jump
			best_traj = traj

	_prev_vel = best_v
	var act := "guard"
	var ik_mode := "none"
	var ik_tgt := [tpos.x, tpos.y + 1.3, tpos.z]
	if haz_risk >= 0.40:
		act = "jump_flip" if best_jump else "dodge_back"
		if has_h:
			ik_mode = "parry"
			ik_tgt = [nearest_h.x, nearest_h.y, nearest_h.z]
	elif mode == "companion" or mode == "escape_coop":
		act = "run" if best_v.length() > 1.0 else "idle"
	elif target_action in ["slash_diag_120", "spin_attack", "slash_1", "slash_2"] and dist < 3.6:
		act = "block"
		ik_mode = "parry"
	elif dist < 2.65 and int(_phase_clock * 2.0) % 5 == 0:
		act = "slash_diag_120"
		ik_mode = "strike"
	elif best_v.length() > 1.2:
		act = "run"

	return {
		"ok": true,
		"engine": "gdscript-edge-fallback",
		"backend_family": "cosmos3_edge",
		"vx": best_v.x,
		"vy": 7.4 if best_jump else 0.0,
		"vz": best_v.y,
		"jump": best_jump,
		"action": act,
		"ik_mode": ik_mode,
		"ik_target": ik_tgt,
		"predicted_trajectory": best_traj,
		"hazard_risk": haz_risk,
		"physics_confidence": clampf(0.96 - 0.12 * haz_risk, 0.55, 0.99),
		"energy": best_e,
		"latency_ms": 0.35,
	}


func _update_trajectory_viz(traj: Array, hazard_risk: float = 0.0) -> void:
	if not _viz_root:
		return
	_viz_root.visible = debug_trajectories
	if not debug_trajectories:
		return

	var use_warn := hazard_risk > 0.35
	var pts: Array[Vector3] = []
	for p in traj:
		if typeof(p) == TYPE_ARRAY and p.size() >= 3:
			pts.append(Vector3(float(p[0]), float(p[1]) + 0.35, float(p[2])))

	for i in range(_viz_nodes.size()):
		if i < pts.size():
			_viz_nodes[i].visible = true
			_viz_nodes[i].global_position = pts[i]
			_viz_nodes[i].material_override = _viz_warn_mats[i] if use_warn else _viz_safe_mats[i]
		else:
			_viz_nodes[i].visible = false

	for i in range(_viz_segs.size()):
		if i + 1 < pts.size():
			var p0 := pts[i]
			var p1 := pts[i + 1]
			var d := p0.distance_to(p1)
			if d > 0.05:
				_viz_segs[i].visible = true
				_viz_segs[i].material_override = _viz_warn_mats[i] if use_warn else _viz_safe_mats[i]
				_viz_segs[i].global_position = (p0 + p1) * 0.5
				var dir := (p1 - p0).normalized()
				var up_ref := Vector3.FORWARD if absf(dir.dot(Vector3.UP)) > 0.98 else Vector3.UP
				_viz_segs[i].global_basis = Basis.looking_at(dir, up_ref) * Basis(Vector3.RIGHT, deg_to_rad(90.0))
				_viz_segs[i].scale = Vector3(1.0, d, 1.0)
			else:
				_viz_segs[i].visible = false
		else:
			_viz_segs[i].visible = false
