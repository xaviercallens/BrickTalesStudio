class_name BrickCharacter
extends CharacterBody3D

## Personnage articulé en vraies pièces physiques LDraw (CC BY 4.0)
## - Transitions fluides C1 via Cross-Fade Smoothstep + Dynamique du 2e ordre (SecondOrderSpring)
## - Coup laser diagonal 120° rentrant (Haut-Droite -> Bas-Gauche) avec traînée plasma progressive
## - Sabre LED polycarbonate translucide + Pouvoir de la Force (aura + rayon télékinétique)

const BrickMat := preload("res://scripts/brick_materials.gd")
const LDrawLoader := preload("res://artifacts/ldraw_mesh_loader.gd")
const Actions := preload("res://artifacts/actions/action_library.gd")
const SpringDyn := preload("res://artifacts/actions/spring_dynamics.gd")
const BLADE_SHADER := preload("res://shaders/lego_lightsaber_blade.gdshader")
const SLASH_ARC_SHADER := preload("res://shaders/saber_slash_arc.gdshader")

@export var char_id: String = "hero"
@export var display_name: String = "Héros"
@export var archetype: String = "knight" # knight | captain | droid
@export var primary_color: Color = Color("#1252C4")
@export var accent_color: Color = Color("#F5C724")
@export var saber_color: Color = Color("#1498FF")

var legs_color: Color = Color("#18325E")
var head_style: String = ""
var torso_style: String = ""
var hat_style: String = ""
var hat_color: Color = Color("#4E2D15")
var weapon_type: String = ""
var cape_color_hex: String = ""
var character_cfg: Dictionary = {}

var body_root: Node3D
var torso_pivot: Node3D
var head_pivot: Node3D
var left_leg_pivot: Node3D
var right_leg_pivot: Node3D
var left_arm_mount: Node3D
var right_arm_mount: Node3D
var left_arm_pivot: Node3D
var right_arm_pivot: Node3D
var left_hand_pivot: Node3D
var right_hand_pivot: Node3D
var cape_pivot: Node3D
var cape_skeleton: Skeleton3D
var cape_spring_sim: SpringBoneSimulator3D
var dome_pivot: Node3D

# État IK adaptatif (parade sabre, ciblage Force & placage des pieds sur marches)
var ik_mode: String = "none" # "none" | "parry" | "force" | "strike"
var ik_world_target: Vector3 = Vector3.ZERO
var _ik_blend: float = 0.0
var _foot_ik_l: float = 0.0
var _foot_ik_r: float = 0.0
var _jolt_recoil_vel: Vector3 = Vector3.ZERO

var blade_pivot: Node3D
var blade_mesh: MeshInstance3D
var blade_tip_marker: Marker3D
var saber_light: OmniLight3D
var slash_arc_mesh: MeshInstance3D
var slash_arc_mat: ShaderMaterial

var force_hand_marker: Marker3D
var force_hand_light: OmniLight3D
var force_beam_mesh: MeshInstance3D
var force_target_node: Node3D = null

var saber_ignited: bool = false
var blade_extend: float = 0.0
var slash_alpha: float = 0.0

# État de transition fluide (Cross-Fade entre action sortante et entrante)
var current_action: String = "idle"
var prev_action: String = "idle"
var anim_time: float = 0.0
var prev_anim_time: float = 0.0
var transition_t: float = 1.0
var transition_duration: float = 0.22

# Ressorts-amortisseurs du 2e ordre par articulation (inertie & fluidité naturelle)
var _sp_body_y: SpringDyn
var _sp_torso: SpringDyn
var _sp_head: SpringDyn
var _sp_legs: SpringDyn
var _sp_larm: SpringDyn
var _sp_rarm: SpringDyn
var _sp_rhand: SpringDyn
var _sp_cape: SpringDyn


func setup(cfg: Dictionary) -> void:
	character_cfg = cfg.duplicate(true)
	char_id = str(cfg.get("id", char_id))
	display_name = str(cfg.get("name", display_name))
	archetype = str(cfg.get("archetype", archetype))
	primary_color = Color(str(cfg.get("primary_color", "#1252C4")))
	accent_color = Color(str(cfg.get("accent_color", "#F5C724")))
	saber_color = Color(str(cfg.get("saber_color", "#1498FF")))
	if cfg.has("legs_color"):
		legs_color = Color(str(cfg.get("legs_color")))
	else:
		legs_color = Color("#161922") if archetype == "captain" else Color("#18325E")
	head_style = str(cfg.get("head_style", "zara" if archetype == "captain" else "leo"))
	torso_style = str(cfg.get("torso_style", "zara" if archetype == "captain" else "leo"))
	hat_style = str(cfg.get("hat", "helmet_visor" if archetype == "captain" else "hair_leo"))
	hat_color = Color(str(cfg.get("hat_color", "#14171F" if archetype == "captain" else "#4E2D15")))
	if cfg.has("weapon"):
		weapon_type = str(cfg.get("weapon", "none"))
	else:
		weapon_type = "saber" if saber_color.get_luminance() > 0.04 else "none"
	if cfg.has("cape_color"):
		cape_color_hex = str(cfg.get("cape_color", ""))
	else:
		cape_color_hex = "#A81420" if archetype == "captain" else ""
	_init_springs()
	_rebuild_mesh()


func _ready() -> void:
	if _sp_torso == null:
		_init_springs()
	if body_root == null:
		_rebuild_mesh()


func _init_springs() -> void:
	# Amortissement quasi-critique (zeta 0.90-0.95) : transitions très fines sans micro-rebonds ni saccades
	_sp_body_y = SpringDyn.new(5.4, 0.94, 0.20, Vector3.ZERO)
	_sp_torso  = SpringDyn.new(5.0, 0.92, 0.28, Vector3.ZERO)
	_sp_head   = SpringDyn.new(5.4, 0.94, 0.18, Vector3.ZERO)
	_sp_legs   = SpringDyn.new(5.8, 0.92, 0.22, Vector3.ZERO)
	_sp_larm   = SpringDyn.new(5.2, 0.90, 0.28, Vector3(0.08, 0.0, -0.08))
	_sp_rarm   = SpringDyn.new(6.2, 0.88, 0.42, Vector3(0.18, 0.0, 0.08))
	_sp_rhand  = SpringDyn.new(6.8, 0.86, 0.45, Vector3.ZERO)
	_sp_cape   = SpringDyn.new(3.0, 0.72, 0.16, Vector3(-0.18, 0.0, 0.0))


func _rebuild_mesh() -> void:
	for c in get_children():
		c.queue_free()

	var col := CollisionShape3D.new()
	var cap := CapsuleShape3D.new()
	cap.radius = 0.42
	cap.height = 1.96 if archetype != "droid" else 1.45
	col.shape = cap
	col.position = Vector3(0.0, cap.height * 0.5, 0.0)
	add_child(col)

	collision_layer = 2
	collision_mask = 1

	body_root = Node3D.new()
	body_root.name = "BodyRoot"
	add_child(body_root)

	if archetype == "droid":
		_build_ldraw_droid()
	else:
		_build_ldraw_minifig()


func _build_slash_arc_120_mesh() -> ArrayMesh:
	# Ruban incurvé de 120° exacts (de +60° droite à -60° gauche devant le héros, rentrant vers le centre)
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var segs := 24
	var r_inner := 0.58
	var r_outer := 2.05
	var start_ang := deg_to_rad(60.0)   # Droite (+X, -Z)
	var end_ang := deg_to_rad(-60.0)    # Gauche (-X, -Z) => arc total exact 120° !

	for i in range(segs):
		var u0 := float(i) / float(segs)
		var u1 := float(i + 1) / float(segs)
		var a0 := lerpf(start_ang, end_ang, u0)
		var a1 := lerpf(start_ang, end_ang, u1)

		var p00 := Vector3(sin(a0) * r_inner, 0.0, -cos(a0) * r_inner)
		var p01 := Vector3(sin(a0) * r_outer, 0.0, -cos(a0) * r_outer)
		var p10 := Vector3(sin(a1) * r_inner, 0.0, -cos(a1) * r_inner)
		var p11 := Vector3(sin(a1) * r_outer, 0.0, -cos(a1) * r_outer)

		st.set_uv(Vector2(u0, 0.0)); st.add_vertex(p00)
		st.set_uv(Vector2(u0, 1.0)); st.add_vertex(p01)
		st.set_uv(Vector2(u1, 1.0)); st.add_vertex(p11)

		st.set_uv(Vector2(u0, 0.0)); st.add_vertex(p00)
		st.set_uv(Vector2(u1, 1.0)); st.add_vertex(p11)
		st.set_uv(Vector2(u1, 0.0)); st.add_vertex(p10)

	return st.commit()


func _build_ldraw_minifig() -> void:
	var leg_color := legs_color
	var hip_color := leg_color.darkened(0.15)
	var head_yellow := Color("#F7CA24")
	var hand_color := Color("#14171F") if archetype == "captain" else head_yellow
	if head_style == "cube":
		head_yellow = Color("#F2C298")
		hand_color = head_yellow

	var hips := LDrawLoader.create_mesh_instance("res://artifacts/meshes/minifig_hips.obj", hip_color, 0.04, 0.12)
	hips.position = Vector3(0.0, 0.80, 0.0)
	body_root.add_child(hips)

	# Bouchon interne d'étanchéité taille/bassin : évite de voir le dessous creux du torse lors des torsions !
	var waist_plug := MeshInstance3D.new()
	var waist_box := BoxMesh.new()
	waist_box.size = Vector3(0.56, 0.16, 0.28)
	waist_plug.mesh = waist_box
	waist_plug.material_override = BrickMat.abs_plastic(hip_color, 0.04, 0.14)
	waist_plug.position = Vector3(0.0, 0.78, 0.0)
	body_root.add_child(waist_plug)

	right_leg_pivot = Node3D.new()
	right_leg_pivot.position = Vector3(0.20, 0.56, 0.0)
	body_root.add_child(right_leg_pivot)
	right_leg_pivot.add_child(LDrawLoader.create_mesh_instance("res://artifacts/meshes/minifig_leg_right.obj", leg_color, 0.03, 0.12))
	_add_foot_sole_seal(right_leg_pivot, leg_color)

	left_leg_pivot = Node3D.new()
	left_leg_pivot.position = Vector3(-0.20, 0.56, 0.0)
	body_root.add_child(left_leg_pivot)
	left_leg_pivot.add_child(LDrawLoader.create_mesh_instance("res://artifacts/meshes/minifig_leg_left.obj", leg_color, 0.03, 0.12))
	_add_foot_sole_seal(left_leg_pivot, leg_color)

	torso_pivot = Node3D.new()
	torso_pivot.position = Vector3(0.0, 0.80, 0.0)
	body_root.add_child(torso_pivot)

	var torso_map := {
		"leo": "res://artifacts/meshes/minifig_torso_leo.obj",
		"zara": "res://artifacts/meshes/minifig_torso_zara.obj",
		"pirate": "res://artifacts/meshes/minifig_torso_pirate.obj",
		"eng": "res://artifacts/meshes/minifig_torso_eng.obj",
		"hero": "res://artifacts/meshes/minifig_torso_hero.obj",
		"knight": "res://artifacts/meshes/minifig_torso_knight.obj",
		"plain": "res://artifacts/meshes/minifig_torso_plain.obj",
	}
	var torso_path: String = str(torso_map.get(torso_style, "res://artifacts/meshes/minifig_torso_leo.obj"))
	torso_pivot.add_child(LDrawLoader.create_mesh_instance(torso_path, primary_color, 0.04, 0.11))

	# Arc laser diagonal 120° ancré sur body_root pour garder un plan de coupe propre dans l'espace du personnage
	slash_arc_mesh = MeshInstance3D.new()
	slash_arc_mesh.mesh = _build_slash_arc_120_mesh()
	slash_arc_mat = ShaderMaterial.new()
	slash_arc_mat.shader = SLASH_ARC_SHADER
	var arc_col := saber_color if saber_color.get_luminance() > 0.04 else accent_color
	slash_arc_mat.set_shader_parameter("arc_color", arc_col)
	slash_arc_mat.set_shader_parameter("arc_alpha", 0.0)
	slash_arc_mat.set_shader_parameter("arc_progress", 0.0)
	slash_arc_mat.set_shader_parameter("arc_tail_length", 0.65)
	slash_arc_mat.set_shader_parameter("arc_energy", 4.8)
	slash_arc_mesh.material_override = slash_arc_mat
	slash_arc_mesh.position = Vector3(0.08, 1.28, -0.18)
	slash_arc_mesh.visible = false
	body_root.add_child(slash_arc_mesh)

	head_pivot = Node3D.new()
	head_pivot.position = Vector3(0.0, 0.66, 0.0)
	torso_pivot.add_child(head_pivot)

	var head_map := {
		"leo": "res://artifacts/meshes/minifig_head_leo.obj",
		"zara": "res://artifacts/meshes/minifig_head_zara.obj",
		"smile": "res://artifacts/meshes/minifig_head_smile.obj",
		"shades": "res://artifacts/meshes/minifig_head_shades.obj",
		"cube": "res://artifacts/meshes/minifig_head_cube.obj",
	}
	var head_path: String = str(head_map.get(head_style, "res://artifacts/meshes/minifig_head_leo.obj"))
	var head_mi := LDrawLoader.create_mesh_instance(head_path, head_yellow, 0.02, 0.11)
	if head_style == "cube":
		head_mi.position = Vector3(0.0, 0.18, 0.0)
		# Yeux cubiques façon briques sur la tête cuboïde LDraw 19729.dat
		for ex in [-0.11, 0.11]:
			var eye_b := MeshInstance3D.new()
			var eb := BoxMesh.new()
			eb.size = Vector3(0.09, 0.07, 0.03)
			eye_b.mesh = eb
			eye_b.material_override = BrickMat.abs_plastic(Color("#1A2234"), 0.02, 0.15)
			eye_b.position = Vector3(ex, 0.34, -0.305)
			head_pivot.add_child(eye_b)
	head_pivot.add_child(head_mi)

	# Coiffures, casques & chapeaux officiels LDraw (13 styles pour les 6 univers !)
	match hat_style:
		"helmet_visor":
			head_pivot.add_child(LDrawLoader.create_mesh_instance("res://artifacts/meshes/minifig_helmet.obj", hat_color, 0.18, 0.09))
			head_pivot.add_child(LDrawLoader.create_mesh_instance("res://artifacts/meshes/minifig_visor.obj", accent_color, 0.22, 0.05, 0.45))
		"helmet":
			head_pivot.add_child(LDrawLoader.create_mesh_instance("res://artifacts/meshes/minifig_helmet.obj", hat_color, 0.18, 0.09))
		"pirate":
			head_pivot.add_child(LDrawLoader.create_mesh_instance("res://artifacts/meshes/hat_pirate.obj", hat_color, 0.04, 0.15))
		"hardhat":
			head_pivot.add_child(LDrawLoader.create_mesh_instance("res://artifacts/meshes/hat_hardhat.obj", hat_color, 0.05, 0.11))
		"wizard":
			head_pivot.add_child(LDrawLoader.create_mesh_instance("res://artifacts/meshes/hat_wizard.obj", hat_color, 0.03, 0.16))
		"chef":
			head_pivot.add_child(LDrawLoader.create_mesh_instance("res://artifacts/meshes/hat_chef.obj", hat_color, 0.02, 0.18))
		"police":
			head_pivot.add_child(LDrawLoader.create_mesh_instance("res://artifacts/meshes/hat_police.obj", hat_color, 0.06, 0.12))
		"crown":
			head_pivot.add_child(LDrawLoader.create_mesh_instance("res://artifacts/meshes/hat_crown.obj", hat_color, 0.55, 0.10))
		"knight_helm":
			head_pivot.add_child(LDrawLoader.create_mesh_instance("res://artifacts/meshes/hat_knight.obj", hat_color, 0.45, 0.12))
		"hair_male":
			head_pivot.add_child(LDrawLoader.create_mesh_instance("res://artifacts/meshes/hair_male.obj", hat_color, 0.02, 0.16))
		"hair_female":
			head_pivot.add_child(LDrawLoader.create_mesh_instance("res://artifacts/meshes/hair_female.obj", hat_color, 0.02, 0.16))
		"hair_leo":
			head_pivot.add_child(LDrawLoader.create_mesh_instance("res://artifacts/meshes/minifig_hair_leo.obj", hat_color, 0.02, 0.16))
		_:
			pass

	if not cape_color_hex.is_empty():
		_build_springbone_cape(Color(cape_color_hex))

	# Bras Gauche + Main + Pouvoir de la Force / Bouclier
	left_arm_mount = Node3D.new()
	left_arm_mount.position = Vector3(-0.311, 0.460, 0.0)
	left_arm_mount.rotation_degrees = Vector3(0.0, 0.0, -9.782)
	torso_pivot.add_child(left_arm_mount)

	left_arm_pivot = Node3D.new()
	left_arm_mount.add_child(left_arm_pivot)
	left_arm_pivot.add_child(LDrawLoader.create_mesh_instance("res://artifacts/meshes/minifig_arm_left.obj", primary_color, 0.04, 0.12))

	left_hand_pivot = Node3D.new()
	left_hand_pivot.position = Vector3(-0.100, -0.378, -0.198)
	left_hand_pivot.rotation_degrees = Vector3(-45.0, 0.0, 0.0)
	left_arm_pivot.add_child(left_hand_pivot)
	left_hand_pivot.add_child(LDrawLoader.create_mesh_instance("res://artifacts/meshes/minifig_hand.obj", hand_color, 0.02, 0.11))

	if weapon_type == "shield":
		var sh := LDrawLoader.create_mesh_instance("res://artifacts/meshes/tool_shield.obj", accent_color, 0.25, 0.12)
		sh.position = Vector3(0.0, 0.10, -0.22)
		sh.rotation_degrees = Vector3(45.0, 180.0, 0.0)
		left_hand_pivot.add_child(sh)

	force_hand_marker = Marker3D.new()
	force_hand_marker.position = Vector3(0.0, 0.0, -0.22)
	left_hand_pivot.add_child(force_hand_marker)

	var beam_col := saber_color if saber_color.get_luminance() > 0.04 else accent_color
	force_hand_light = OmniLight3D.new()
	force_hand_light.light_color = beam_col
	force_hand_light.light_energy = 0.0
	force_hand_light.omni_range = 3.2
	force_hand_marker.add_child(force_hand_light)

	force_beam_mesh = MeshInstance3D.new()
	var beam_cyl := CylinderMesh.new()
	beam_cyl.top_radius = 0.045
	beam_cyl.bottom_radius = 0.085
	beam_cyl.height = 1.0
	beam_cyl.radial_segments = 12
	force_beam_mesh.mesh = beam_cyl
	force_beam_mesh.material_override = BrickMat.plasma_glow(beam_col, 4.8)
	force_beam_mesh.visible = false
	add_child(force_beam_mesh)

	# Bras Droit + Main + Arme / Outil thématique LDraw (Sabre LED, Sabre pirate, Pioche, Clé, Épée, Guitare)
	right_arm_mount = Node3D.new()
	right_arm_mount.position = Vector3(0.311, 0.460, 0.0)
	right_arm_mount.rotation_degrees = Vector3(0.0, 0.0, 9.782)
	torso_pivot.add_child(right_arm_mount)

	right_arm_pivot = Node3D.new()
	right_arm_mount.add_child(right_arm_pivot)
	right_arm_pivot.add_child(LDrawLoader.create_mesh_instance("res://artifacts/meshes/minifig_arm_right.obj", primary_color, 0.04, 0.12))

	right_hand_pivot = Node3D.new()
	right_hand_pivot.position = Vector3(0.100, -0.378, -0.198)
	right_hand_pivot.rotation_degrees = Vector3(-45.0, 0.0, 0.0)
	right_arm_pivot.add_child(right_hand_pivot)
	right_hand_pivot.add_child(LDrawLoader.create_mesh_instance("res://artifacts/meshes/minifig_hand.obj", hand_color, 0.02, 0.11))

	var grip := Node3D.new()
	grip.position = Vector3(0.0, 0.016, -0.198)
	right_hand_pivot.add_child(grip)

	if weapon_type == "saber" and saber_color.get_luminance() > 0.04:
		var hilt := LDrawLoader.create_mesh_instance("res://artifacts/meshes/lightsaber_hilt.obj", Color("#D8E0EA"), 0.92, 0.11)
		hilt.rotation_degrees = Vector3(180.0, 0.0, 0.0)
		grip.add_child(hilt)

		blade_pivot = Node3D.new()
		blade_pivot.position = Vector3(0.0, 0.36, 0.0)
		blade_pivot.scale = Vector3(1.0, 0.001, 1.0)
		grip.add_child(blade_pivot)

		var blade_data := LDrawLoader.load_ldraw_obj("res://artifacts/meshes/lightsaber_blade.obj")
		blade_mesh = MeshInstance3D.new()
		blade_mesh.mesh = blade_data["mesh"]
		var blade_mat := ShaderMaterial.new()
		blade_mat.shader = BLADE_SHADER
		blade_mat.set_shader_parameter("blade_color", saber_color)
		blade_mat.set_shader_parameter("core_energy", 2.0)
		blade_mat.set_shader_parameter("rim_energy", 3.4)
		blade_mat.set_shader_parameter("blade_height", 1.60)
		blade_mesh.material_override = blade_mat
		blade_mesh.visible = false
		blade_pivot.add_child(blade_mesh)

		blade_tip_marker = Marker3D.new()
		blade_tip_marker.position = Vector3(0.0, 1.20, 0.0)
		blade_pivot.add_child(blade_tip_marker)

		saber_light = OmniLight3D.new()
		saber_light.light_color = saber_color
		saber_light.light_energy = 0.0
		saber_light.omni_range = 5.4
		saber_light.omni_attenuation = 1.35
		saber_light.position = Vector3(0.0, 0.90, 0.0)
		blade_pivot.add_child(saber_light)
	elif weapon_type == "cutlass":
		var cut := LDrawLoader.create_mesh_instance("res://artifacts/meshes/tool_cutlass.obj", Color("#D8E2EC"), 0.85, 0.14)
		grip.add_child(cut)
	elif weapon_type == "wrench":
		var wr := LDrawLoader.create_mesh_instance("res://artifacts/meshes/tool_wrench.obj", Color("#B8C4D4"), 0.80, 0.16)
		wr.position = Vector3(0.0, 0.20, 0.0)
		grip.add_child(wr)
	elif weapon_type == "pickaxe":
		var pk := LDrawLoader.create_mesh_instance("res://artifacts/meshes/tool_pickaxe.obj", Color("#38BDF8"), 0.35, 0.14)
		pk.position = Vector3(0.0, 0.25, 0.0)
		grip.add_child(pk)
	elif weapon_type == "sword":
		var sw := LDrawLoader.create_mesh_instance("res://artifacts/meshes/tool_sword.obj", Color("#DDE6F0"), 0.88, 0.12)
		grip.add_child(sw)
	elif weapon_type == "guitar":
		var gt := LDrawLoader.create_mesh_instance("res://artifacts/meshes/tool_guitar.obj", accent_color, 0.12, 0.10)
		gt.position = Vector3(0.0, 0.10, -0.05)
		gt.rotation_degrees = Vector3(0.0, 90.0, -25.0)
		grip.add_child(gt)


func _build_springbone_cape(cape_col: Color) -> void:
	# Vrai Skeleton3D + SpringBoneSimulator3D natif Godot 4.7 (cape articulée 3 segments à inertie réelle !)
	cape_pivot = Node3D.new()
	cape_pivot.name = "CapePivot"
	cape_pivot.position = Vector3(0.0, 0.65, 0.21)
	torso_pivot.add_child(cape_pivot)

	cape_skeleton = Skeleton3D.new()
	cape_skeleton.name = "CapeSkeleton"
	cape_pivot.add_child(cape_skeleton)

	var b_root := cape_skeleton.add_bone("cape_root")
	cape_skeleton.set_bone_rest(b_root, Transform3D(Basis.IDENTITY, Vector3(0.0, 0.0, 0.0)))
	var b_mid := cape_skeleton.add_bone("cape_mid")
	cape_skeleton.set_bone_parent(b_mid, b_root)
	cape_skeleton.set_bone_rest(b_mid, Transform3D(Basis.IDENTITY, Vector3(0.0, -0.34, 0.03)))
	var b_tip := cape_skeleton.add_bone("cape_tip")
	cape_skeleton.set_bone_parent(b_tip, b_mid)
	cape_skeleton.set_bone_rest(b_tip, Transform3D(Basis.IDENTITY, Vector3(0.0, -0.36, 0.04)))
	cape_skeleton.reset_bone_poses()

	cape_spring_sim = SpringBoneSimulator3D.new()
	cape_spring_sim.name = "CapeSpringSim"
	cape_spring_sim.set_setting_count(1)
	cape_spring_sim.set_root_bone_name(0, "cape_root")
	cape_spring_sim.set_end_bone_name(0, "cape_tip")
	cape_spring_sim.set_extend_end_bone(0, true)
	cape_spring_sim.set_end_bone_length(0, 0.34)
	cape_spring_sim.set_stiffness(0, 0.58)
	cape_spring_sim.set_drag(0, 0.34)
	cape_spring_sim.set_gravity(0, 0.42)
	cape_spring_sim.set_gravity_direction(0, Vector3(0.0, -1.0, 0.22))
	cape_skeleton.add_child(cape_spring_sim)

	var seg_specs := [
		{"bone": "cape_root", "size": Vector3(0.70, 0.36, 0.028), "off": Vector3(0.0, -0.17, 0.02)},
		{"bone": "cape_mid", "size": Vector3(0.76, 0.38, 0.026), "off": Vector3(0.0, -0.18, 0.02)},
		{"bone": "cape_tip", "size": Vector3(0.84, 0.38, 0.024), "off": Vector3(0.0, -0.18, 0.02)},
	]
	for sp in seg_specs:
		var att := BoneAttachment3D.new()
		att.bone_name = str(sp["bone"])
		cape_skeleton.add_child(att)
		var panel := MeshInstance3D.new()
		var pbox := BoxMesh.new()
		pbox.size = sp["size"]
		panel.mesh = pbox
		panel.material_override = BrickMat.abs_plastic(cape_col, 0.01, 0.40, 0.0, 0.18)
		panel.position = sp["off"]
		att.add_child(panel)


func _add_foot_sole_seal(leg_pivot: Node3D, col: Color) -> void:
	# Ferme proprement le dessous creux du pied LDraw pour les plans en contre-plongée et sauts
	var sole := MeshInstance3D.new()
	var sbox := BoxMesh.new()
	sbox.size = Vector3(0.27, 0.04, 0.34)
	sole.mesh = sbox
	sole.material_override = BrickMat.abs_plastic(col, 0.03, 0.15)
	sole.position = Vector3(0.0, -0.53, -0.04)
	leg_pivot.add_child(sole)


func _build_ldraw_droid() -> void:
	var body := LDrawLoader.create_mesh_instance("res://artifacts/meshes/droid_body.obj", Color("#F4F7FC"), 0.04, 0.11)
	body.position = Vector3(0.0, 0.14, 0.0)
	body_root.add_child(body)

	var panel := MeshInstance3D.new()
	var pb := BoxMesh.new()
	pb.size = Vector3(0.32, 0.44, 0.06)
	panel.mesh = pb
	panel.material_override = BrickMat.abs_plastic(accent_color, 0.10, 0.12)
	panel.position = Vector3(0.0, 0.62, -0.39)
	body_root.add_child(panel)

	var leg_l := LDrawLoader.create_mesh_instance("res://artifacts/meshes/droid_leg.obj", Color("#F4F7FC"), 0.04, 0.11)
	leg_l.position = Vector3(-0.46, 0.0, 0.0)
	leg_l.rotation_degrees = Vector3(0.0, -90.0, 0.0)
	body_root.add_child(leg_l)

	var leg_r := LDrawLoader.create_mesh_instance("res://artifacts/meshes/droid_leg.obj", Color("#F4F7FC"), 0.04, 0.11)
	leg_r.position = Vector3(0.46, 0.0, 0.0)
	leg_r.rotation_degrees = Vector3(0.0, 90.0, 0.0)
	body_root.add_child(leg_r)

	dome_pivot = Node3D.new()
	dome_pivot.position = Vector3(0.0, 1.06, 0.0)
	body_root.add_child(dome_pivot)
	dome_pivot.add_child(LDrawLoader.create_mesh_instance("res://artifacts/meshes/droid_dome.obj", accent_color, 0.18, 0.10))

	var eye := MeshInstance3D.new()
	var sp := SphereMesh.new()
	sp.radius = 0.075
	sp.height = 0.15
	eye.mesh = sp
	eye.material_override = BrickMat.plasma_glow(Color("#FF2438"), 5.5)
	eye.position = Vector3(0.0, 0.22, -0.37)
	dome_pivot.add_child(eye)


func set_saber_ignited(ignited: bool) -> void:
	saber_ignited = ignited


func set_action(action_name: String, force_restart: bool = false) -> void:
	if current_action != action_name or force_restart:
		prev_action = current_action
		prev_anim_time = anim_time
		current_action = action_name
		anim_time = 0.0
		transition_duration = Actions.get_transition_duration(action_name)
		transition_t = 0.0


func set_force_target(target: Node3D) -> void:
	force_target_node = target


func set_ik_target(world_pos: Vector3, mode: String = "parry") -> void:
	ik_world_target = world_pos
	ik_mode = mode


func clear_ik_target() -> void:
	ik_mode = "none"


func apply_jolt_impulse(impulse: Vector3) -> void:
	# Réaction physique hybride sur choc Force / sabre : transmet l'élan au torse & à la cape SpringBone
	_jolt_recoil_vel += impulse
	velocity += Vector3(impulse.x * 2.2, maxf(0.0, impulse.y * 1.4), impulse.z * 2.2)
	if cape_spring_sim:
		var dir := Vector3(impulse.x, -1.0, maxf(0.2, impulse.z)).normalized()
		cape_spring_sim.set_gravity_direction(0, dir)


func get_blade_tip_global_position() -> Vector3:
	if blade_tip_marker and is_inside_tree():
		return blade_tip_marker.global_position
	return global_position + Vector3(0.0, 1.3, 0.0)


func update_animation(delta: float) -> void:
	anim_time += delta
	prev_anim_time += delta
	if transition_t < 1.0:
		transition_t = minf(1.0, transition_t + delta / maxf(0.04, transition_duration))

	if blade_pivot:
		var target_ext := 1.0 if saber_ignited else 0.0
		blade_extend = lerpf(blade_extend, target_ext, clampf(delta * 12.0, 0.0, 1.0))
		blade_pivot.scale = Vector3(1.0, maxf(0.001, blade_extend), 1.0)
		if blade_mesh:
			blade_mesh.visible = blade_extend > 0.03
		if saber_light:
			saber_light.light_energy = blade_extend * (2.6 + sin(anim_time * 28.0) * 0.22)

	if archetype == "droid":
		_animate_droid(delta)
		return

	# 1. Cross-fade fluide entre l'action sortante et la nouvelle action
	var cur_pose: Dictionary = Actions.evaluate_minifig_pose(current_action, anim_time)
	var target_pose: Dictionary = cur_pose
	if transition_t < 1.0:
		var prev_pose: Dictionary = Actions.evaluate_minifig_pose(prev_action, prev_anim_time)
		target_pose = Actions.blend_poses(prev_pose, cur_pose, transition_t)

	# 2. Dynamique physique du 2e ordre sur chaque articulation (inertie + amortissement naturel)
	var smoothed_y := _sp_body_y.step_float(delta, float(target_pose["body_y"]))
	# Empêche les pieds de passer sous le pont lors d'un salto ou d'une transition rapide
	var flip_lift := absf(sin(body_root.rotation.x)) * 0.55 if current_action == "jump_flip" else 0.0
	body_root.position.y = maxf(0.0, smoothed_y + flip_lift)

	if current_action == "spin_attack" or current_action == "jump_flip":
		var rk_act := clampf(delta * 16.0, 0.0, 1.0)
		body_root.rotation = Vector3(
			lerp_angle(body_root.rotation.x, target_pose["body_rot"].x, rk_act),
			lerp_angle(body_root.rotation.y, target_pose["body_rot"].y, rk_act),
			lerp_angle(body_root.rotation.z, target_pose["body_rot"].z, rk_act)
		)
	else:
		# Déroulement fluide par plus court chemin angulaire (zéro saut d'angle après un salto/spin !)
		var rk := clampf(delta * 9.5, 0.0, 1.0)
		body_root.rotation = Vector3(
			lerp_angle(body_root.rotation.x, target_pose["body_rot"].x, rk),
			lerp_angle(body_root.rotation.y, target_pose["body_rot"].y, rk),
			lerp_angle(body_root.rotation.z, target_pose["body_rot"].z, rk)
		)

	torso_pivot.rotation = _sp_torso.step(delta, target_pose["torso_rot"])
	head_pivot.rotation = _sp_head.step(delta, target_pose["head_rot"])

	if _jolt_recoil_vel.length() > 0.02:
		torso_pivot.rotation.x += clampf(-_jolt_recoil_vel.z * 0.18, -0.45, 0.45)
		torso_pivot.rotation.z += clampf(_jolt_recoil_vel.x * 0.15, -0.35, 0.35)
		_jolt_recoil_vel = _jolt_recoil_vel.lerp(Vector3.ZERO, clampf(delta * 7.5, 0.0, 1.0))

	var leg_vec := _sp_legs.step(delta, Vector3(float(target_pose["l_leg_x"]), float(target_pose["r_leg_x"]), 0.0))
	_update_foot_ground_ik(delta)
	left_leg_pivot.rotation.x = leg_vec.x + _foot_ik_l
	right_leg_pivot.rotation.x = leg_vec.y + _foot_ik_r

	left_arm_pivot.rotation = _sp_larm.step(delta, target_pose["l_arm_rot"])
	right_arm_pivot.rotation = _sp_rarm.step(delta, target_pose["r_arm_rot"])
	_apply_adaptive_arm_ik(delta)

	if right_hand_pivot:
		var base_hand := Vector3(deg_to_rad(-45.0), 0.0, 0.0)
		var hand_off := _sp_rhand.step(delta, target_pose["r_hand_rot"])
		right_hand_pivot.rotation = base_hand + hand_off

	if cape_pivot:
		var spd_drag := clampf(Vector2(velocity.x, velocity.z).length() * 0.06, 0.0, 0.55)
		cape_pivot.rotation.x = _sp_cape.step_float(delta, float(target_pose["cape_x"]) - spd_drag)
		if cape_spring_sim:
			var g_z := clampf(0.22 + spd_drag * 1.1, 0.18, 0.95)
			cape_spring_sim.set_gravity_direction(0, Vector3(0.0, -1.0, g_z).normalized())

	# 3. Traînée laser progressive de 120° exactement synchronisée avec la lame !
	if slash_arc_mesh and slash_arc_mat:
		var target_alpha := float(target_pose["slash_alpha"]) if saber_ignited else 0.0
		slash_alpha = lerpf(slash_alpha, target_alpha, clampf(delta * 18.0, 0.0, 1.0))
		slash_arc_mesh.visible = slash_alpha > 0.04
		slash_arc_mat.set_shader_parameter("arc_alpha", slash_alpha)
		slash_arc_mat.set_shader_parameter("arc_progress", float(target_pose["slash_progress"]))
		slash_arc_mesh.rotation_degrees = target_pose["slash_plane_rot"]

	_update_force_beam(delta)


func _update_foot_ground_ik(delta: float) -> void:
	# Placage dynamique des pieds sur marches et reliefs en briques (raycast Jolt par pied)
	if not is_inside_tree() or not is_on_floor():
		_foot_ik_l = lerpf(_foot_ik_l, 0.0, clampf(delta * 10.0, 0.0, 1.0))
		_foot_ik_r = lerpf(_foot_ik_r, 0.0, clampf(delta * 10.0, 0.0, 1.0))
		return
	var space := get_world_3d().direct_space_state
	if space == null:
		return
	var y_l := _raycast_foot_height(space, left_leg_pivot.global_position)
	var y_r := _raycast_foot_height(space, right_leg_pivot.global_position)
	var diff := clampf(y_l - y_r, -0.35, 0.35)
	_foot_ik_l = lerpf(_foot_ik_l, diff * 0.95, clampf(delta * 12.0, 0.0, 1.0))
	_foot_ik_r = lerpf(_foot_ik_r, -diff * 0.95, clampf(delta * 12.0, 0.0, 1.0))


func _raycast_foot_height(space: PhysicsDirectSpaceState3D, foot_origin: Vector3) -> float:
	var q := PhysicsRayQueryParameters3D.create(
		foot_origin + Vector3(0.0, 0.35, 0.0),
		foot_origin + Vector3(0.0, -0.85, 0.0),
		1
	)
	var hit := space.intersect_ray(q)
	if hit.is_empty():
		return global_position.y
	return float(hit["position"].y)


func _apply_adaptive_arm_ik(delta: float) -> void:
	# Cinématique inverse adaptative : parade sabre (bras droit) & visée télékinétique (bras gauche)
	var active_target := Vector3.ZERO
	var active_mode := ik_mode
	if is_instance_valid(force_target_node) and force_target_node.visible:
		active_mode = "force"
		active_target = force_target_node.global_position + Vector3(0.0, 0.4, 0.0)
	elif ik_mode != "none":
		active_target = ik_world_target

	var goal_blend := 1.0 if active_mode != "none" else 0.0
	_ik_blend = lerpf(_ik_blend, goal_blend, clampf(delta * 10.0, 0.0, 1.0))
	if _ik_blend < 0.02 or not is_inside_tree():
		return

	var local_t := torso_pivot.to_local(active_target)
	var pitch := clampf(atan2(local_t.y - 0.46, maxf(0.25, -local_t.z)), -1.1, 1.25)
	var yaw := clampf(atan2(local_t.x, maxf(0.25, -local_t.z)), -0.95, 0.95)

	if active_mode == "force":
		var desired_l := Vector3(1.15 + pitch * 0.55, yaw * 0.45, -0.18)
		left_arm_pivot.rotation = left_arm_pivot.rotation.lerp(desired_l, _ik_blend * 0.72)
	elif active_mode == "parry":
		var desired_r := Vector3(1.35 + pitch * 0.45, -0.35 + yaw * 0.35, -0.42)
		right_arm_pivot.rotation = right_arm_pivot.rotation.lerp(desired_r, _ik_blend * 0.78)
		head_pivot.rotation.y = lerpf(head_pivot.rotation.y, clampf(-yaw * 0.5, -0.5, 0.5), _ik_blend * 0.6)


func _update_force_beam(delta: float) -> void:
	var channeling := (current_action == "force_lift" or current_action == "force_throw") or is_instance_valid(force_target_node)
	if force_hand_light:
		force_hand_light.light_energy = lerpf(force_hand_light.light_energy, 3.2 if channeling else 0.0, clampf(delta * 12.0, 0.0, 1.0))

	if force_beam_mesh and force_hand_marker and is_instance_valid(force_target_node) and force_target_node.visible:
		var p0 := force_hand_marker.global_position
		var p1 := force_target_node.global_position + Vector3(0.0, 0.42, 0.0)
		var dist := p0.distance_to(p1)
		if dist > 0.15:
			force_beam_mesh.visible = true
			force_beam_mesh.global_position = (p0 + p1) * 0.5
			var dir := (p1 - p0).normalized()
			var up_ref := Vector3.FORWARD if absf(dir.dot(Vector3.UP)) > 0.98 else Vector3.UP
			force_beam_mesh.global_basis = Basis.looking_at(dir, up_ref) * Basis(Vector3.RIGHT, deg_to_rad(90.0))
			force_beam_mesh.scale = Vector3(1.0 + sin(anim_time * 24.0) * 0.18, dist, 1.0 + sin(anim_time * 24.0) * 0.18)
		else:
			force_beam_mesh.visible = false
	elif force_beam_mesh:
		force_beam_mesh.visible = false


func _animate_droid(delta: float) -> void:
	var hop := 0.0
	if current_action == "droid_spin" or current_action == "cheer":
		hop = absf(sin(anim_time * 8.0)) * 0.25
		if dome_pivot:
			dome_pivot.rotation.y += delta * 6.0
	elif current_action == "talk_bounce":
		hop = absf(sin(anim_time * 5.5)) * 0.12
		if dome_pivot:
			dome_pivot.rotation.y = sin(anim_time * 3.5) * 0.7
	else:
		if dome_pivot:
			dome_pivot.rotation.y = sin(anim_time * 1.6) * 0.45

	body_root.position.y = lerpf(body_root.position.y, hop, clampf(delta * 12.0, 0.0, 1.0))
