class_name JepaNpcClient
extends Node3D

## Client WebSocket EB-JEPA pour Godot 4.7 (Étape 3b) + Repli Heuristique Pur GDScript.
## - Se connecte en asynchrone à `ws://127.0.0.1:8746` (`story_engine/jepa_bridge.py`).
## - Si le serveur Python n'est pas lancé, bascule automatiquement sur le même
##   planificateur MPC multi-trajectoires + bouclier anti-collision en GDScript pur !
## - Affiche en 3D les trajectoires latentes prédites (`set_debug_trajectory_visible(true)`).

signal status_changed(connected: bool, engine_name: String)

const WS_URL: String = "ws://127.0.0.1:8746"
const BrickMat := preload("res://scripts/brick_materials.gd")

var enabled: bool = true
var ws_connected: bool = false
var engine_name: String = "gdscript-jepa-fallback"
var debug_trajectories: bool = false

var last_cmd: Dictionary = {
	"vx": 0.0,
	"vz": 0.0,
	"action": "guard",
	"ik_mode": "none",
	"ik_target": [0.0, 1.3, 0.0],
	"predicted_trajectory": [],
	"energy": 0.0,
	"latency_ms": 0.0,
}

var _ws: WebSocketPeer = WebSocketPeer.new()
var _send_accum: float = 0.0
var _reconnect_timer: float = 0.0
var _phase_clock: float = 0.0
var _prev_vel: Vector2 = Vector2.ZERO

# Visualiseur pédagogique 3D des trajectoires prédites (6 jalons lumineux + segments)
var _viz_root: Node3D
var _viz_nodes: Array[MeshInstance3D] = []
var _viz_segs: Array[MeshInstance3D] = []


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
	seg_mesh.top_radius = 0.035
	seg_mesh.bottom_radius = 0.035
	seg_mesh.height = 1.0

	for i in range(7):
		var col := Color("#00E5FF").lerp(Color("#A855F7"), float(i) / 6.0)
		var mi := MeshInstance3D.new()
		mi.mesh = orb_mesh
		mi.material_override = BrickMat.plasma_glow(col, 4.2)
		mi.visible = false
		_viz_root.add_child(mi)
		_viz_nodes.append(mi)

		if i < 6:
			var sm := MeshInstance3D.new()
			sm.mesh = seg_mesh
			sm.material_override = BrickMat.plasma_glow(col, 3.0)
			sm.visible = false
			_viz_root.add_child(sm)
			_viz_segs.append(sm)


func _try_connect() -> void:
	_ws = WebSocketPeer.new()
	var err := _ws.connect_to_url(WS_URL)
	if err != OK:
		ws_connected = false


func set_debug_trajectory_visible(show: bool) -> void:
	debug_trajectories = show
	if _viz_root:
		_viz_root.visible = show


func get_status_text() -> String:
	var tag := "WS-JEPA" if ws_connected else "JEPA-Local"
	return "%s (%s)" % [tag, engine_name]


func step_agent(
	delta: float,
	agent: Node3D,
	target: Node3D,
	target_action: String = "guard",
	mode: String = "duel",
	obstacles: Array = []
) -> Dictionary:
	_phase_clock += delta
	_poll_websocket(delta)

	if not enabled or not is_instance_valid(agent) or not is_instance_valid(target):
		return last_cmd

	_send_accum += delta
	if _send_accum >= 0.10:
		_send_accum = 0.0
		if ws_connected and _ws.get_ready_state() == WebSocketPeer.STATE_OPEN:
			var payload := {
				"agent_id": agent.name,
				"mode": mode,
				"pos": [agent.global_position.x, agent.global_position.y, agent.global_position.z],
				"target": [target.global_position.x, target.global_position.y, target.global_position.z],
				"target_action": target_action,
				"obstacles": obstacles,
				"bounds": [26.0, 20.0],
				"max_speed": 5.6,
			}
			_ws.send_text(JSON.stringify(payload))
		else:
			last_cmd = _compute_local_jepa_plan(agent.global_position, target.global_position, target_action, mode)
			_update_trajectory_viz(last_cmd.get("predicted_trajectory", []))

	return last_cmd


func _poll_websocket(delta: float) -> void:
	_ws.poll()
	var st := _ws.get_ready_state()
	if st == WebSocketPeer.STATE_OPEN:
		if not ws_connected:
			ws_connected = true
			engine_name = "eb-jepa-ws"
			status_changed.emit(true, engine_name)
		while _ws.get_available_packet_count() > 0:
			var txt := _ws.get_packet().get_string_from_utf8()
			var parsed: Variant = JSON.parse_string(txt)
			if typeof(parsed) == TYPE_DICTIONARY and bool(parsed.get("ok", false)):
				last_cmd = parsed
				engine_name = str(parsed.get("engine", "eb-jepa-ws"))
				_update_trajectory_viz(last_cmd.get("predicted_trajectory", []))
	elif st == WebSocketPeer.STATE_CLOSED:
		if ws_connected:
			ws_connected = false
			engine_name = "gdscript-jepa-fallback"
			status_changed.emit(false, engine_name)
		_reconnect_timer += delta
		if _reconnect_timer >= 4.0:
			_reconnect_timer = 0.0
			_try_connect()


func _compute_local_jepa_plan(apos: Vector3, tpos: Vector3, target_action: String, mode: String) -> Dictionary:
	# Même planificateur MPC multi-trajectoires que `jepa_bridge.py` en pur GDScript (repli 0 dépendance)
	var dx := tpos.x - apos.x
	var dz := tpos.z - apos.z
	var dist := sqrt(dx * dx + dz * dz)
	var ang_to := atan2(dx, dz)
	var ideal_dist := 3.2 if mode == "companion" else (2.4 if sin(_phase_clock * 0.7) > -0.15 else 3.6)
	var max_spd := 5.6
	var flank_sign := 1.0 if sin(_phase_clock * 0.35) >= 0.0 else -1.0

	var best_e := 1e9
	var best_v := Vector2.ZERO
	var best_traj: Array = []

	for k in range(13):
		var cand := Vector2.ZERO
		if k > 0:
			var ang := ang_to + float(k - 1) * (TAU / 12.0)
			cand = Vector2(sin(ang) * max_spd, cos(ang) * max_spd)

		var cx := apos.x
		var cz := apos.z
		var traj: Array = [[cx, apos.y, cz]]
		var energy := 0.0
		for step in range(1, 7):
			var blend := 0.72 if step == 1 else 0.90
			var sv := _prev_vel.lerp(cand, blend)
			cx += sv.x * 0.20
			cz += sv.y * 0.20
			traj.append([cx, apos.y, cz])
			var d_goal := Vector2(tpos.x - cx, tpos.z - cz).length()
			energy += 1.35 * pow(d_goal - ideal_dist, 2.0)
			var wall_clr := minf(26.0 - absf(cx), 20.0 - absf(cz))
			if wall_clr < 1.35:
				energy += 28.0 * pow(1.35 - wall_clr, 2.0)
			if mode == "duel" and d_goal > 1.8 and d_goal < 4.5:
				var tang := Vector2(cos(ang_to) * flank_sign, -sin(ang_to) * flank_sign)
				energy -= 0.45 * cand.dot(tang) / max_spd
		energy += 0.12 * cand.distance_squared_to(_prev_vel)
		if energy < best_e:
			best_e = energy
			best_v = cand
			best_traj = traj

	_prev_vel = best_v
	var act := "guard"
	var ik_mode := "none"
	if target_action in ["slash_diag_120", "spin_attack", "slash_1", "slash_2"] and dist < 3.6:
		act = "block"
		ik_mode = "parry"
	elif dist < 2.65 and int(_phase_clock * 2.0) % 5 == 0:
		act = "slash_diag_120"
		ik_mode = "strike"
	elif best_v.length() > 1.2:
		act = "run"

	return {
		"ok": true,
		"engine": "gdscript-jepa-fallback",
		"vx": best_v.x,
		"vz": best_v.y,
		"action": act,
		"ik_mode": ik_mode,
		"ik_target": [tpos.x, tpos.y + 1.3, tpos.z],
		"predicted_trajectory": best_traj,
		"energy": best_e,
		"latency_ms": 0.3,
	}


func _update_trajectory_viz(traj: Array) -> void:
	if not _viz_root:
		return
	_viz_root.visible = debug_trajectories
	if not debug_trajectories:
		return

	var pts: Array[Vector3] = []
	for p in traj:
		if typeof(p) == TYPE_ARRAY and p.size() >= 3:
			pts.append(Vector3(float(p[0]), float(p[1]) + 0.35, float(p[2])))

	for i in range(_viz_nodes.size()):
		if i < pts.size():
			_viz_nodes[i].visible = true
			_viz_nodes[i].global_position = pts[i]
		else:
			_viz_nodes[i].visible = false

	for i in range(_viz_segs.size()):
		if i + 1 < pts.size():
			var p0 := pts[i]
			var p1 := pts[i + 1]
			var d := p0.distance_to(p1)
			if d > 0.05:
				_viz_segs[i].visible = true
				_viz_segs[i].global_position = (p0 + p1) * 0.5
				var dir := (p1 - p0).normalized()
				var up_ref := Vector3.FORWARD if absf(dir.dot(Vector3.UP)) > 0.98 else Vector3.UP
				_viz_segs[i].global_basis = Basis.looking_at(dir, up_ref) * Basis(Vector3.RIGHT, deg_to_rad(90.0))
				_viz_segs[i].scale = Vector3(1.0, d, 1.0)
			else:
				_viz_segs[i].visible = false
		else:
			_viz_segs[i].visible = false
