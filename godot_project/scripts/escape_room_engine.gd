class_name EscapeRoomEngine
extends Node3D

## Moteur d'Énigmes Escape Game 3D Coopératif pour BrickTales Studio v2.0 !
## Génère dans n'importe laquelle des 11 grandes scènes :
## - Étape 1 : 2 Dalles de pression coopératives (BLEU + OR) qui coupent la Barrière Laser Rouge !
## - Étape 2 : 3 Bornes de Code Couleur Séquence (BLEU / VERT / JAUNE) avec libellés 3D !
## - Étape 3 : Clé / Cristal / Carte-Clé flottant + Objectif Final 3D Thématique :
##     * `bomb`     : Bombe / Réacteur à désamorcer avant la fin du compte à rebours !
##     * `prisoner` : Cage Plasma enfermant BRIK-2 le Droïde à libérer !
##     * `treasure` : Grand Coffre-Fort / Trésor LEGO articulé à ouvrir !

signal step_completed(step_num: int, message: String)
signal code_feedback(ok: bool, message: String)
signal key_collected(key_name: String)
signal mission_won(message: String)
signal mission_failed(message: String)

const BrickMat := preload("res://scripts/brick_materials.gd")
const BrickCharScript := preload("res://scripts/brick_character.gd")
const LDrawLoader := preload("res://artifacts/ldraw_mesh_loader.gd")

const COLOR_MAP := {
	"BLEU": Color("#2563EB"),
	"VERT": Color("#16A34A"),
	"JAUNE": Color("#FACC15"),
}

var mission_cfg: Dictionary = {}
var step1_done: bool = false
var step2_done: bool = false
var has_key: bool = false
var mission_finished: bool = false
var mission_failed_flag: bool = false

var has_countdown: bool = false
var time_remaining: float = 180.0

var code_sequence: Array[String] = ["BLEU", "VERT", "JAUNE"]
var code_progress: int = 0

# Positions fixes propres dans l'arène centrale des 11 scènes (écartées des caisses de décor)
var plate_a_pos: Vector3 = Vector3(-3.0, 0.25, 0.5)
var plate_b_pos: Vector3 = Vector3(3.0, 0.25, 0.5)
var laser_z: float = -1.9
var key_spawn_pos: Vector3 = Vector3(6.6, 1.25, -6.6)
var objective_pos: Vector3 = Vector3(0.0, 0.25, -8.8)

# Références visuelles 3D
var plate_a_mesh: MeshInstance3D
var plate_b_mesh: MeshInstance3D
var plate_labels: Array[Label3D] = []
var plate_a_active: bool = false
var plate_b_active: bool = false

var laser_root: Node3D
var laser_blocker_body: StaticBody3D
var laser_beams: Array[MeshInstance3D] = []
var laser_label: Label3D

var code_pillars: Dictionary = {} # color_name -> {pos, orb, base, label, cooldown}
var key_node: Node3D
var key_beam: MeshInstance3D
var key_label: Label3D
var key_carrier: Node3D = null

var objective_root: Node3D
var bomb_core_mesh: MeshInstance3D
var bomb_light: OmniLight3D
var cage_bars: Array[MeshInstance3D] = []
var prisoner_droid: BrickCharScript
var chest_lid_pivot: Node3D
var victory_beacon: MeshInstance3D

var _clock: float = 0.0


func build_mission(cfg: Dictionary) -> void:
	for c in get_children():
		c.queue_free()

	mission_cfg = cfg.duplicate(true)
	step1_done = false
	step2_done = false
	has_key = false
	mission_finished = false
	mission_failed_flag = false
	key_carrier = null
	code_progress = 0
	plate_a_active = false
	plate_b_active = false
	laser_beams.clear()
	plate_labels.clear()
	code_pillars.clear()
	cage_bars.clear()
	laser_label = null
	key_label = null
	prisoner_droid = null
	bomb_core_mesh = null
	bomb_light = null
	chest_lid_pivot = null

	has_countdown = bool(cfg.get("has_countdown", false))
	time_remaining = float(cfg.get("time_limit_sec", 180.0))

	code_sequence.clear()
	for s in cfg.get("code_sequence", ["BLEU", "VERT", "JAUNE"]):
		code_sequence.append(str(s))

	_build_coop_plates()
	_build_laser_barrier()
	_build_code_pillars()
	_build_key_item()
	_build_final_objective(str(cfg.get("objective_type", "treasure")))


func _add_world_label(parent: Node3D, text: String, pos: Vector3, col: Color = Color("#FFFFFF"), px_size: float = 0.011) -> Label3D:
	var lbl := Label3D.new()
	lbl.text = text
	lbl.position = pos
	lbl.font_size = 44
	lbl.pixel_size = px_size
	lbl.modulate = col
	lbl.outline_size = 10
	lbl.outline_modulate = Color("#090D16")
	lbl.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	parent.add_child(lbl)
	return lbl


func _build_coop_plates() -> void:
	var specs := [
		{"id": "A", "pos": plate_a_pos, "col": Color("#2563EB"), "lbl": "DALLE COOP 1\n(Pose Compagnon : C)"},
		{"id": "B", "pos": plate_b_pos, "col": Color("#F59E0B"), "lbl": "DALLE COOP 2\n(Reste dessus !)"},
	]
	for sp in specs:
		var root := Node3D.new()
		root.position = sp["pos"]
		add_child(root)

		var pad := MeshInstance3D.new()
		var bx := BoxMesh.new()
		bx.size = Vector3(2.2, 0.16, 2.2)
		pad.mesh = bx
		pad.material_override = BrickMat.abs_plastic(sp["col"], 0.08, 0.14, 1.2)
		root.add_child(pad)

		var ring := MeshInstance3D.new()
		var tr := TorusMesh.new()
		tr.inner_radius = 0.85
		tr.outer_radius = 1.05
		ring.mesh = tr
		ring.material_override = BrickMat.plasma_glow(sp["col"], 2.8)
		ring.position = Vector3(0.0, 0.18, 0.0)
		root.add_child(ring)

		var plbl := _add_world_label(root, sp["lbl"], Vector3(0.0, 1.45, 0.0), sp["col"].lightened(0.35), 0.0072)
		plate_labels.append(plbl)

		if sp["id"] == "A":
			plate_a_mesh = pad
		else:
			plate_b_mesh = pad


func _build_laser_barrier() -> void:
	laser_root = Node3D.new()
	laser_root.name = "LaserBarrier"
	add_child(laser_root)

	# 2 Pylônes blindés encadrant la zone sécurisée
	for sx in [-7.6, 7.6]:
		var pyl := MeshInstance3D.new()
		var pb := BoxMesh.new()
		pb.size = Vector3(0.9, 3.6, 0.9)
		pyl.mesh = pb
		pyl.material_override = BrickMat.abs_plastic(Color("#1E293B"), 0.45, 0.16)
		pyl.position = Vector3(sx, 2.0, laser_z)
		laser_root.add_child(pyl)

	# 4 Faisceaux lasers rouges horizontaux
	for h in [0.75, 1.45, 2.15, 2.85]:
		var beam := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = 0.075
		cyl.bottom_radius = 0.075
		cyl.height = 15.0
		beam.mesh = cyl
		beam.material_override = BrickMat.plasma_glow(Color("#FF1E38"), 5.2)
		beam.position = Vector3(0.0, h, laser_z)
		beam.rotation_degrees = Vector3(0.0, 0.0, 90.0)
		laser_root.add_child(beam)
		laser_beams.append(beam)

	laser_label = _add_world_label(laser_root, "BARRIÈRE LASER — Activez les 2 Dalles Coop !", Vector3(0.0, 3.65, laser_z), Color("#FCA5A5"), 0.0075)

	# Mur physique Jolt empêchant de traverser tant que les lasers sont actifs
	laser_blocker_body = StaticBody3D.new()
	laser_blocker_body.collision_layer = 1
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new()
	bs.size = Vector3(16.0, 4.2, 0.65)
	cs.shape = bs
	cs.position = Vector3(0.0, 2.1, laser_z)
	laser_blocker_body.add_child(cs)
	laser_root.add_child(laser_blocker_body)


func _build_code_pillars() -> void:
	var specs := [
		{"name": "BLEU", "pos": Vector3(-4.4, 0.25, -4.4)},
		{"name": "VERT", "pos": Vector3(0.0, 0.25, -5.0)},
		{"name": "JAUNE", "pos": Vector3(4.4, 0.25, -4.4)},
	]
	for sp in specs:
		var cname: String = str(sp["name"])
		var col: Color = COLOR_MAP[cname]
		var root := Node3D.new()
		root.position = sp["pos"]
		add_child(root)

		var base := MeshInstance3D.new()
		var bb := BoxMesh.new()
		bb.size = Vector3(1.1, 1.45, 1.1)
		base.mesh = bb
		base.material_override = BrickMat.abs_plastic(Color("#334155"), 0.25, 0.16)
		base.position = Vector3(0.0, 0.72, 0.0)
		root.add_child(base)

		var orb := MeshInstance3D.new()
		var sph := SphereMesh.new()
		sph.radius = 0.44
		sph.height = 0.88
		orb.mesh = sph
		orb.material_override = BrickMat.plasma_glow(col, 3.4)
		orb.position = Vector3(0.0, 1.85, 0.0)
		root.add_child(orb)

		var clbl := _add_world_label(root, cname, Vector3(0.0, 2.55, 0.0), col.lightened(0.35), 0.008)
		clbl.visible = false

		code_pillars[cname] = {
			"pos": sp["pos"],
			"orb": orb,
			"base": base,
			"label": clbl,
			"cooldown": 0.0,
			"locked_ok": false,
		}


func _build_key_item() -> void:
	var kcol := Color(str(mission_cfg.get("key_color", "#FFD43B")))
	key_node = Node3D.new()
	key_node.position = key_spawn_pos
	add_child(key_node)

	var crystal := LDrawLoader.create_mesh_instance("res://artifacts/meshes/crystal.obj", kcol, 0.25, 0.08, 3.2)
	crystal.scale = Vector3.ONE * 1.45
	key_node.add_child(crystal)

	key_beam = MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.16
	cyl.bottom_radius = 0.42
	cyl.height = 6.5
	key_beam.mesh = cyl
	key_beam.material_override = BrickMat.plasma_glow(kcol, 2.2)
	key_beam.position = Vector3(0.0, 2.5, 0.0)
	key_beam.visible = false
	key_node.add_child(key_beam)

	key_label = _add_world_label(key_node, str(mission_cfg.get("key_name", "Clé Secrète")), Vector3(0.0, 1.65, 0.0), kcol.lightened(0.3), 0.0075)
	key_label.visible = false


func _build_final_objective(obj_type: String) -> void:
	objective_root = Node3D.new()
	objective_root.position = objective_pos
	add_child(objective_root)

	# Socle blindé commun
	var ped := MeshInstance3D.new()
	var pb := BoxMesh.new()
	pb.size = Vector3(3.4, 0.45, 3.4)
	ped.mesh = pb
	ped.material_override = BrickMat.abs_plastic(Color("#1E293B"), 0.35, 0.15)
	ped.position = Vector3(0.0, 0.22, 0.0)
	objective_root.add_child(ped)

	var accent := Color(str(mission_cfg.get("accent_color", "#FF2A4B")))

	if obj_type == "prisoner":
		# Cage Plasma + BRIK-2 le Droïde prisonnier à libérer !
		prisoner_droid = BrickCharScript.new()
		prisoner_droid.name = "PrisonerBRIK2"
		prisoner_droid.setup({
			"id": "brik2_prisoner",
			"name": "BRIK-2 Prisonnier",
			"archetype": "droid",
			"primary_color": "#F4F7FC",
			"accent_color": "#28C8FF",
			"saber_color": "#000000",
		})
		prisoner_droid.position = Vector3(0.0, 0.45, 0.0)
		objective_root.add_child(prisoner_droid)

		for a_idx in range(8):
			var ang := float(a_idx) * (TAU / 8.0)
			var bar := MeshInstance3D.new()
			var cyl := CylinderMesh.new()
			cyl.top_radius = 0.055
			cyl.bottom_radius = 0.055
			cyl.height = 2.6
			bar.mesh = cyl
			bar.material_override = BrickMat.plasma_glow(Color("#FF3B5C"), 4.2)
			bar.position = Vector3(cos(ang) * 1.15, 1.7, sin(ang) * 1.15)
			objective_root.add_child(bar)
			cage_bars.append(bar)

		var cap := MeshInstance3D.new()
		var cm := CylinderMesh.new()
		cm.top_radius = 1.25
		cm.bottom_radius = 1.25
		cm.height = 0.25
		cap.mesh = cm
		cap.material_override = BrickMat.abs_plastic(Color("#334155"), 0.5, 0.14)
		cap.position = Vector3(0.0, 3.05, 0.0)
		objective_root.add_child(cap)
		cage_bars.append(cap)

	elif obj_type == "bomb":
		# Coffre-Bombe / Réacteur clignotant à désamorcer avant explosion !
		var casing := MeshInstance3D.new()
		var cb := BoxMesh.new()
		cb.size = Vector3(1.8, 1.3, 1.5)
		casing.mesh = cb
		casing.material_override = BrickMat.abs_plastic(Color("#1E2430"), 0.55, 0.16)
		casing.position = Vector3(0.0, 1.1, 0.0)
		objective_root.add_child(casing)

		bomb_core_mesh = MeshInstance3D.new()
		var sp := SphereMesh.new()
		sp.radius = 0.56
		sp.height = 1.12
		bomb_core_mesh.mesh = sp
		bomb_core_mesh.material_override = BrickMat.plasma_glow(Color("#FF1E38"), 5.5)
		bomb_core_mesh.position = Vector3(0.0, 2.05, 0.0)
		objective_root.add_child(bomb_core_mesh)

		bomb_light = OmniLight3D.new()
		bomb_light.light_color = Color("#FF1E38")
		bomb_light.light_energy = 4.5
		bomb_light.omni_range = 10.0
		bomb_light.position = Vector3(0.0, 2.2, 0.0)
		objective_root.add_child(bomb_light)

	else:
		# Grand Coffre au Trésor LEGO articulé !
		var box_body := MeshInstance3D.new()
		var bb := BoxMesh.new()
		bb.size = Vector3(2.3, 1.1, 1.5)
		box_body.mesh = bb
		box_body.material_override = BrickMat.abs_plastic(Color("#8B4513"), 0.12, 0.25)
		box_body.position = Vector3(0.0, 1.0, 0.0)
		objective_root.add_child(box_body)

		var lock := MeshInstance3D.new()
		var lb := BoxMesh.new()
		lb.size = Vector3(0.42, 0.48, 0.18)
		lock.mesh = lb
		lock.material_override = BrickMat.abs_plastic(Color("#FACC15"), 0.72, 0.12, 1.5)
		lock.position = Vector3(0.0, 1.25, 0.78)
		objective_root.add_child(lock)

		chest_lid_pivot = Node3D.new()
		chest_lid_pivot.position = Vector3(0.0, 1.55, -0.72)
		objective_root.add_child(chest_lid_pivot)
		var lid := MeshInstance3D.new()
		var lid_b := BoxMesh.new()
		lid_b.size = Vector3(2.36, 0.48, 1.54)
		lid.mesh = lid_b
		lid.material_override = BrickMat.abs_plastic(Color("#A1581F"), 0.16, 0.22)
		lid.position = Vector3(0.0, 0.24, 0.72)
		chest_lid_pivot.add_child(lid)

		var gold := LDrawLoader.create_mesh_instance("res://artifacts/meshes/crystal.obj", Color("#FFD43B"), 0.5, 0.08, 4.0)
		gold.position = Vector3(0.0, 1.15, 0.0)
		gold.scale = Vector3.ONE * 1.4
		objective_root.add_child(gold)

	victory_beacon = MeshInstance3D.new()
	var vc := CylinderMesh.new()
	vc.top_radius = 0.22
	vc.bottom_radius = 0.65
	vc.height = 8.0
	victory_beacon.mesh = vc
	victory_beacon.material_override = BrickMat.plasma_glow(accent, 1.8)
	victory_beacon.position = Vector3(0.0, 4.0, 0.0)
	victory_beacon.visible = false
	objective_root.add_child(victory_beacon)

	_add_world_label(objective_root, str(mission_cfg.get("objective_name", "Objectif Final")), Vector3(0.0, 4.15, 0.0), Color("#FDE047"), 0.0085)


func step_escape(delta: float, hero1: Node3D, hero2: Node3D, interact_pressed: bool, throwables: Array = []) -> void:
	_clock += delta

	if is_instance_valid(prisoner_droid):
		prisoner_droid.update_animation(delta)
		if mission_finished:
			prisoner_droid.set_action("droid_spin")
		else:
			prisoner_droid.set_action("talk_bounce")

	if is_instance_valid(key_node):
		key_node.rotation.y += delta * 2.2
		if is_instance_valid(key_carrier):
			key_node.global_position = key_carrier.global_position + Vector3(0.0, 2.55 + sin(_clock * 4.0) * 0.14, 0.0)
		else:
			key_node.position.y = 1.25 + sin(_clock * 3.0) * 0.18

	if bomb_core_mesh and bomb_light and not mission_finished:
		var freq := 10.0 if (has_countdown and time_remaining < 35.0) else 4.2
		var pulse := 0.55 + 0.45 * sin(_clock * freq)
		bomb_light.light_energy = 2.0 + pulse * 5.0

	if mission_finished or mission_failed_flag:
		if chest_lid_pivot and mission_finished:
			chest_lid_pivot.rotation_degrees.x = lerpf(chest_lid_pivot.rotation_degrees.x, -108.0, clampf(delta * 4.0, 0.0, 1.0))
		return

	# Compte à rebours (missions explosion / urgence)
	if has_countdown:
		time_remaining = maxf(0.0, time_remaining - delta)
		if time_remaining <= 0.0:
			mission_failed_flag = true
			mission_failed.emit("BOOM DE CONFETTIS ! Le temps est écoulé — appuie sur R pour recommencer l'Escape Game !")
			return

	var actors: Array[Node3D] = []
	if is_instance_valid(hero1): actors.append(hero1)
	if is_instance_valid(hero2): actors.append(hero2)

	# ── ÉTAPE 1 : 2 Dalles de Pression Coopératives ──────────────────────────
	if not step1_done:
		plate_a_active = _is_plate_pressed(plate_a_pos, actors, throwables)
		plate_b_active = _is_plate_pressed(plate_b_pos, actors, throwables)
		if plate_a_mesh:
			plate_a_mesh.material_override = BrickMat.abs_plastic(Color("#22C55E") if plate_a_active else Color("#2563EB"), 0.08, 0.14, 2.6 if plate_a_active else 1.2)
		if plate_b_mesh:
			plate_b_mesh.material_override = BrickMat.abs_plastic(Color("#22C55E") if plate_b_active else Color("#F59E0B"), 0.08, 0.14, 2.6 if plate_b_active else 1.2)
		if plate_a_active and plate_b_active:
			_solve_step1()

	# ── ÉTAPE 2 : Code Couleur Séquence (3 Bornes derrière les lasers) ───────
	if step1_done and not step2_done:
		for cname in code_pillars.keys():
			var p: Dictionary = code_pillars[cname]
			p["cooldown"] = maxf(0.0, float(p["cooldown"]) - delta)
			if bool(p["locked_ok"]) or float(p["cooldown"]) > 0.0:
				continue
			var ppos: Vector3 = p["pos"]
			for act in actors:
				var d := Vector2(act.global_position.x - ppos.x, act.global_position.z - ppos.z).length()
				if d < 1.35 or (d < 2.2 and interact_pressed):
					_trigger_code_pillar(cname)
					break

	# ── ÉTAPE 3 : Récupérer la Clé/Cristal puis activer l'Objectif Final ─────
	if step2_done and not has_key and is_instance_valid(key_node):
		if key_beam:
			key_beam.visible = true
		for act in actors:
			var d := Vector2(act.global_position.x - key_node.global_position.x, act.global_position.z - key_node.global_position.z).length()
			if d < 1.65:
				has_key = true
				key_carrier = act
				if key_beam: key_beam.visible = false
				if victory_beacon: victory_beacon.visible = true
				key_collected.emit(str(mission_cfg.get("key_name", "Clé")))
				break

	if step2_done and has_key:
		for act in actors:
			var d := Vector2(act.global_position.x - objective_pos.x, act.global_position.z - objective_pos.z).length()
			if d < 2.45:
				_complete_mission()
				break


func _is_plate_pressed(plate_pos: Vector3, actors: Array[Node3D], throwables: Array) -> bool:
	for act in actors:
		if Vector2(act.global_position.x - plate_pos.x, act.global_position.z - plate_pos.z).length() < 1.45:
			return true
	for ft in throwables:
		if is_instance_valid(ft) and Vector2(ft.global_position.x - plate_pos.x, ft.global_position.z - plate_pos.z).length() < 1.55:
			return true
	return false


func _solve_step1() -> void:
	step1_done = true
	for b in laser_beams:
		if is_instance_valid(b):
			b.visible = false
	if is_instance_valid(laser_label):
		laser_label.visible = false
	for pl in plate_labels:
		if is_instance_valid(pl):
			pl.visible = false
	for cname in code_pillars.keys():
		var cl: Label3D = code_pillars[cname]["label"]
		if is_instance_valid(cl):
			cl.visible = true
	if is_instance_valid(laser_blocker_body):
		laser_blocker_body.collision_layer = 0
		laser_blocker_body.process_mode = Node.PROCESS_MODE_DISABLED
	step_completed.emit(1, "Barrière laser coupée ! Passez derrière et entrez le code couleur !")


func _trigger_code_pillar(cname: String) -> void:
	var expected := code_sequence[code_progress] if code_progress < code_sequence.size() else ""
	var p: Dictionary = code_pillars[cname]
	p["cooldown"] = 0.85

	if cname == expected:
		p["locked_ok"] = true
		var orb: MeshInstance3D = p["orb"]
		orb.material_override = BrickMat.plasma_glow(Color("#4ADE80"), 5.5)
		code_progress += 1
		if code_progress >= code_sequence.size():
			step2_done = true
			if key_beam: key_beam.visible = true
			if is_instance_valid(key_label): key_label.visible = true
			for k in code_pillars.keys():
				var cl: Label3D = code_pillars[k]["label"]
				if is_instance_valid(cl): cl.visible = false
			step_completed.emit(2, "Code secret validé ! Récupère la clé lumineuse !")
		else:
			code_feedback.emit(true, "Bravo ! Borne %s validée (%d/%d) — suivante : %s !" % [cname, code_progress, code_sequence.size(), code_sequence[code_progress]])
	else:
		# Mauvais ordre -> réinitialisation douce + rappel du code
		code_progress = 0
		for k in code_pillars.keys():
			var pk: Dictionary = code_pillars[k]
			pk["locked_ok"] = false
			pk["cooldown"] = 1.0
			var o: MeshInstance3D = pk["orb"]
			o.material_override = BrickMat.plasma_glow(COLOR_MAP[k], 3.4)
		code_feedback.emit(false, "Oups, mauvais ordre ! Recommence : %s" % " → ".join(code_sequence))


func _complete_mission() -> void:
	mission_finished = true
	if is_instance_valid(key_node):
		key_node.visible = false
	if victory_beacon:
		victory_beacon.material_override = BrickMat.plasma_glow(Color("#4ADE80"), 4.0)
		victory_beacon.visible = true

	var obj_type := str(mission_cfg.get("objective_type", "treasure"))
	if obj_type == "prisoner":
		for bar in cage_bars:
			if is_instance_valid(bar):
				bar.visible = false
		mission_won.emit("VICTOIRE ! BRIK-2 est libre et fait sa danse de la joie !")
	elif obj_type == "bomb":
		if bomb_core_mesh:
			bomb_core_mesh.material_override = BrickMat.plasma_glow(Color("#4ADE80"), 4.2)
		if bomb_light:
			bomb_light.light_color = Color("#4ADE80")
			bomb_light.light_energy = 4.0
		mission_won.emit("EXPLOSION ÉVITÉE ! Bombe désamorcée avec brio en équipe !")
	else:
		mission_won.emit("TRÉSOR OUVERT ! Le grand coffre en briques d'or est à vous !")
