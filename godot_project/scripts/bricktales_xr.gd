extends Node3D

## BrickTales Studio XR — Intégration VR & Réalité Mixte Meta Quest 3S (OpenXR Godot 4.7).
## Réutilise l'architecture OpenXR + Passthrough de `OpenGrimdark-XR` et les briques
## `ReadyPlayerTogether` (OasisVRAMGovernor + OasisBrickFoundry).
##
## 2 Échelles Magiques commutables en 1 clic (B/Y Quest ou T bureau) :
##  1. DIORAMA SUR TABLE (1:18 — posé à y=0.78m en Passthrough couleur Quest 3S sur la table du salon !)
##  2. IMMERSION TAILLE MINIFIG (1:1 — au cœur de la Grande Scène 72x64m avec Sabre LED en main droite !)

const BrickCharScript := preload("res://scripts/brick_character.gd")
const SceneBuilderScript := preload("res://scripts/scene_builder_10.gd")
const VoiceClientScript := preload("res://scripts/voice_client.gd")
const LDrawLoader := preload("res://artifacts/ldraw_mesh_loader.gd")
const BrickMat := preload("res://scripts/brick_materials.gd")
const VramGovScript := preload("res://scripts/oasis_vram_governor.gd")
const FoundryScript := preload("res://scripts/oasis_brick_foundry.gd")
const BLADE_SHADER := preload("res://shaders/lego_lightsaber_blade.gdshader")

enum XRMode {
	TABLETOP_DIORAMA,
	MINIFIG_IMMERSION,
}

@onready var world_env: WorldEnvironment = $WorldEnvironment
@onready var xr_origin: XROrigin3D = $XROrigin3D
@onready var left_ctrl: XRController3D = $XROrigin3D/LeftController3D
@onready var right_ctrl: XRController3D = $XROrigin3D/RightController3D
@onready var left_ray: RayCast3D = $XROrigin3D/LeftController3D/PointerRay
@onready var right_ray: RayCast3D = $XROrigin3D/RightController3D/PointerRay
@onready var desktop_cam: Camera3D = $DesktopCamera3D
@onready var world_anchor: Node3D = $WorldAnchor
@onready var banner_3d: Label3D = $FloatingBanner3D

var openxr_interface: XRInterface = null
var xr_active: bool = false
var passthrough_enabled: bool = false
var current_mode: XRMode = XRMode.TABLETOP_DIORAMA

var scene_builder: SceneBuilderScript
var voice_client: VoiceClientScript
var vram_gov: VramGovScript
var foundry: FoundryScript
var cast_root: Node3D
var table_pedestal: MeshInstance3D
var hand_saber_node: Node3D

var all_scenes: Array = []
var all_chars: Array = []
var char_by_id: Dictionary = {}
var scene_idx: int = 2 # Démarre sur Baie des Corsaires (spectaculaire en diorama !)
var active_heroes: Array[BrickCharScript] = []
var snap_turn_cooldown: float = 0.0
var desktop_yaw: float = 0.0

# HUD Bureau léger (automatiquement caché quand le casque VR est actif)
var hud_layer: CanvasLayer
var hud_status: Label
var hud_mode_btn: Button
var hud_pt_btn: Button


func _ready() -> void:
	_load_catalogs()

	vram_gov = VramGovScript.new()
	add_child(vram_gov)
	vram_gov.set_phase(VramGovScript.Phase.VR_QUEST)

	foundry = FoundryScript.new()
	add_child(foundry)

	voice_client = VoiceClientScript.new()
	add_child(voice_client)

	scene_builder = SceneBuilderScript.new()
	world_anchor.add_child(scene_builder)

	cast_root = Node3D.new()
	cast_root.name = "CastRoot"
	world_anchor.add_child(cast_root)

	_build_table_pedestal()
	_attach_vr_hand_saber()
	_build_desktop_hud()
	_init_openxr()
	_connect_vr_controllers()

	_load_scene_by_index(scene_idx)
	_apply_xr_mode(XRMode.TABLETOP_DIORAMA)

	if "--snap-xr" in OS.get_cmdline_user_args():
		call_deferred("_capture_xr_qa_snaps")


func _load_catalogs() -> void:
	var project_dir := ProjectSettings.globalize_path("res://")
	var sp := project_dir.path_join("../story_engine/catalog/scenes_10.json")
	var cp := project_dir.path_join("../story_engine/catalog/characters_100.json")
	if FileAccess.file_exists(sp):
		var ds: Variant = JSON.parse_string(FileAccess.get_file_as_string(sp))
		if typeof(ds) == TYPE_DICTIONARY:
			all_scenes = ds.get("scenes", [])
	if FileAccess.file_exists(cp):
		var dc: Variant = JSON.parse_string(FileAccess.get_file_as_string(cp))
		if typeof(dc) == TYPE_DICTIONARY:
			all_chars = dc.get("characters", [])
			for c in all_chars:
				char_by_id[str(c.get("id", ""))] = c


func _build_table_pedestal() -> void:
	# Table virtuelle discrète en mode bureau/VR opaque (masquée en Passthrough Quest 3S)
	table_pedestal = MeshInstance3D.new()
	var bx := BoxMesh.new()
	bx.size = Vector3(4.3, 0.08, 3.8)
	table_pedestal.mesh = bx
	table_pedestal.material_override = BrickMat.abs_plastic(Color("#2B3548"), 0.12, 0.35, 0.0, 0.35)
	table_pedestal.position = Vector3(0.0, 0.72, -1.15)
	add_child(table_pedestal)


func _attach_vr_hand_saber() -> void:
	# Vrai Sabre Laser LED Polycarbonate LDraw attaché à la manette droite Quest 3S !
	hand_saber_node = Node3D.new()
	hand_saber_node.position = Vector3(0.0, 0.02, -0.10)
	hand_saber_node.rotation_degrees = Vector3(-72.0, 0.0, 0.0)
	hand_saber_node.scale = Vector3.ONE * 0.42
	right_ctrl.add_child(hand_saber_node)

	var hilt := LDrawLoader.create_mesh_instance("res://artifacts/meshes/lightsaber_hilt.obj", Color("#D8E0EA"), 0.90, 0.11)
	hilt.rotation_degrees = Vector3(180.0, 0.0, 0.0)
	hand_saber_node.add_child(hilt)

	var bdata := LDrawLoader.load_ldraw_obj("res://artifacts/meshes/lightsaber_blade.obj")
	var blade := MeshInstance3D.new()
	blade.mesh = bdata["mesh"]
	blade.position = Vector3(0.0, 0.36, 0.0)
	var bmat := ShaderMaterial.new()
	bmat.shader = BLADE_SHADER
	bmat.set_shader_parameter("blade_color", Color("#1498FF"))
	bmat.set_shader_parameter("core_energy", 2.0)
	bmat.set_shader_parameter("rim_energy", 3.4)
	bmat.set_shader_parameter("blade_height", 1.60)
	blade.material_override = bmat
	hand_saber_node.add_child(blade)


func _init_openxr() -> void:
	openxr_interface = XRServer.find_interface("OpenXR")
	if openxr_interface and openxr_interface.is_initialized():
		xr_active = true
		get_viewport().use_xr = true
		desktop_cam.current = false
		if hud_layer:
			hud_layer.visible = false
		_set_passthrough(true)
		print("[BrickTales-XR] OpenXR Meta Quest 3S / PCVR initialisé !")
	else:
		xr_active = false
		get_viewport().use_xr = false
		desktop_cam.current = true
		if hud_layer:
			hud_layer.visible = true
		_set_passthrough(false)
		print("[BrickTales-XR] Aucun casque OpenXR détecté — aperçu bureau 3D Quest 3S actif.")


func _connect_vr_controllers() -> void:
	for ctrl in [left_ctrl, right_ctrl]:
		if ctrl:
			ctrl.button_pressed.connect(_on_vr_button_pressed.bind(ctrl))


func _set_passthrough(enable: bool) -> void:
	if not xr_active or openxr_interface == null:
		passthrough_enabled = enable
		get_viewport().transparent_bg = false
		_refresh_hud_text()
		return
	var modes := openxr_interface.get_supported_environment_blend_modes()
	if enable and (XRInterface.XR_ENV_BLEND_MODE_ALPHA_BLEND in modes):
		openxr_interface.environment_blend_mode = XRInterface.XR_ENV_BLEND_MODE_ALPHA_BLEND
		get_viewport().transparent_bg = true
		if world_env and world_env.environment:
			world_env.environment.background_mode = Environment.BG_COLOR
			world_env.environment.background_color = Color(0.0, 0.0, 0.0, 0.0)
		table_pedestal.visible = false
		passthrough_enabled = true
	else:
		openxr_interface.environment_blend_mode = XRInterface.XR_ENV_BLEND_MODE_OPAQUE
		get_viewport().transparent_bg = false
		table_pedestal.visible = (current_mode == XRMode.TABLETOP_DIORAMA)
		passthrough_enabled = false
	_refresh_hud_text()


func _load_scene_by_index(idx: int) -> void:
	if all_scenes.is_empty():
		return
	scene_idx = posmod(idx, all_scenes.size())
	var sc: Dictionary = all_scenes[scene_idx]
	var sid: String = str(sc.get("id", "galaxie_hangar"))
	scene_builder.build_scene(sid, world_env)

	for c in cast_root.get_children():
		c.queue_free()
	active_heroes.clear()

	var defs: Array = sc.get("default_heroes", ["leo", "zara", "brik2"])
	var xs := [-2.5, 0.0, 2.5]
	var yaws := [160.0, 180.0, 200.0]
	for i in range(mini(3, defs.size())):
		var cid: String = str(defs[i])
		if char_by_id.has(cid):
			var ch: BrickCharScript = BrickCharScript.new()
			cast_root.add_child(ch)
			var cfg: Dictionary = char_by_id[cid]
			ch.setup(cfg)
			ch.position = Vector3(xs[i], 0.25, 1.2)
			ch.rotation_degrees.y = yaws[i]
			ch.set_saber_ignited(true)
			ch.set_action(str(cfg.get("signature_action", "hero_super_pose")), true)
			active_heroes.append(ch)

	# Si en Passthrough réel sur Quest 3S, ré-applique fond transparent
	if xr_active and passthrough_enabled and world_env.environment:
		world_env.environment.background_mode = Environment.BG_COLOR
		world_env.environment.background_color = Color(0.0, 0.0, 0.0, 0.0)

	_refresh_hud_text()


func _apply_xr_mode(mode: XRMode) -> void:
	current_mode = mode
	if mode == XRMode.TABLETOP_DIORAMA:
		# Maquette LEGO vivante 1:18 posée devant toi sur la table du salon !
		world_anchor.scale = Vector3.ONE * 0.055
		world_anchor.position = Vector3(0.0, 0.78, -1.15)
		xr_origin.position = Vector3(0.0, 0.0, 0.35)
		xr_origin.rotation = Vector3.ZERO
		table_pedestal.visible = not (xr_active and passthrough_enabled)
		hand_saber_node.visible = false
		banner_3d.position = Vector3(0.0, 1.48, -1.35)
		banner_3d.pixel_size = 0.0019
		if not xr_active:
			desktop_cam.look_at_from_position(Vector3(0.0, 1.72, 0.75), Vector3(0.0, 0.92, -1.15), Vector3.UP)
			left_ctrl.position = Vector3(-0.34, 1.18, -0.15)
			right_ctrl.position = Vector3(0.34, 1.18, -0.15)
			left_ctrl.rotation_degrees = Vector3(-16.0, -14.0, 0.0)
			right_ctrl.rotation_degrees = Vector3(-16.0, 14.0, 0.0)
	else:
		# Immersion 1:1 : tu es à taille minifig DANS la Grande Scène 72x64m avec ton sabre laser !
		world_anchor.scale = Vector3.ONE
		world_anchor.position = Vector3.ZERO
		xr_origin.position = Vector3(0.0, 0.25, 6.2)
		xr_origin.rotation = Vector3.ZERO
		table_pedestal.visible = false
		hand_saber_node.visible = true
		banner_3d.position = Vector3(0.0, 4.4, -3.5)
		banner_3d.pixel_size = 0.0085
		if not xr_active:
			desktop_cam.look_at_from_position(Vector3(0.0, 2.05, 6.5), Vector3(0.0, 1.5, -2.5), Vector3.UP)
			left_ctrl.position = Vector3(-0.55, 1.45, -0.65)
			right_ctrl.position = Vector3(0.55, 1.45, -0.65)
			left_ctrl.rotation_degrees = Vector3(0.0, 0.0, 0.0)
			right_ctrl.rotation_degrees = Vector3(12.0, -10.0, 0.0)
	_refresh_hud_text()


func _build_desktop_hud() -> void:
	hud_layer = CanvasLayer.new()
	add_child(hud_layer)

	var top := PanelContainer.new()
	top.anchor_left = 0.02
	top.anchor_right = 0.98
	top.offset_top = 12
	top.offset_bottom = 78
	hud_layer.add_child(top)

	var m := MarginContainer.new()
	m.add_theme_constant_override("margin_left", 14)
	m.add_theme_constant_override("margin_right", 14)
	m.add_theme_constant_override("margin_top", 8)
	m.add_theme_constant_override("margin_bottom", 8)
	top.add_child(m)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	m.add_child(row)

	hud_status = Label.new()
	hud_status.add_theme_font_size_override("font_size", 15)
	hud_status.modulate = Color("#FFD43B")
	hud_status.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hud_status.clip_text = true
	row.add_child(hud_status)

	var prev_s := Button.new()
	prev_s.text = "◀"
	prev_s.pressed.connect(func() -> void: _load_scene_by_index(scene_idx - 1))
	row.add_child(prev_s)

	var next_s := Button.new()
	next_s.text = "▶"
	next_s.pressed.connect(func() -> void: _load_scene_by_index(scene_idx + 1))
	row.add_child(next_s)

	hud_mode_btn = Button.new()
	hud_mode_btn.text = "Immersion 1:1 (T)"
	hud_mode_btn.pressed.connect(func() -> void: _apply_xr_mode(XRMode.MINIFIG_IMMERSION if current_mode == XRMode.TABLETOP_DIORAMA else XRMode.TABLETOP_DIORAMA))
	row.add_child(hud_mode_btn)

	hud_pt_btn = Button.new()
	hud_pt_btn.text = "MR Passthrough (P)"
	hud_pt_btn.pressed.connect(func() -> void: _set_passthrough(not passthrough_enabled))
	row.add_child(hud_pt_btn)

	var back_g := Button.new()
	back_g.text = "Galerie (C)"
	back_g.pressed.connect(func() -> void: get_tree().change_scene_to_file("res://scenes/StudioGallery.tscn"))
	row.add_child(back_g)


func _refresh_hud_text() -> void:
	var sname := str(all_scenes[scene_idx].get("name", "Scène")) if not all_scenes.is_empty() else "Scène"
	var mtxt := "DIORAMA TABLE 1:18" if current_mode == XRMode.TABLETOP_DIORAMA else "IMMERSION 1:1 + SABRE"
	var xrtxt := "Quest 3S OpenXR" if xr_active else "Quest 3S (Bureau)"
	var pt := "MR Passthrough" if passthrough_enabled else "VR Complet"
	if banner_3d:
		banner_3d.text = "%s\n%s · %s" % [sname, mtxt, pt]
	if hud_status:
		hud_status.text = "%s | %s | %d/10 : %s" % [xrtxt, mtxt, scene_idx + 1, sname]
	if hud_mode_btn:
		hud_mode_btn.text = "Immersion 1:1 (T)" if current_mode == XRMode.TABLETOP_DIORAMA else "Diorama Table (T)"


func _on_vr_button_pressed(btn_name: String, _ctrl: XRController3D) -> void:
	if btn_name == "by_button":
		_apply_xr_mode(XRMode.MINIFIG_IMMERSION if current_mode == XRMode.TABLETOP_DIORAMA else XRMode.TABLETOP_DIORAMA)
	elif btn_name == "ax_button":
		_set_passthrough(not passthrough_enabled)
	elif btn_name == "trigger_click":
		_trigger_hero_action_and_voice()
	elif btn_name == "grip_click":
		_load_scene_by_index(scene_idx + 1)


func _trigger_hero_action_and_voice() -> void:
	for ch in active_heroes:
		ch.set_action("slash_diag_120" if ch.weapon_type == "saber" else "super_genial_dance", true)
	if not active_heroes.is_empty() and voice_client:
		var c0 := active_heroes[0].character_cfg
		var cid := str(c0.get("id", "leo"))
		var role := str(c0.get("voice_role", "leo"))
		var mp3 := ProjectSettings.globalize_path("res://").path_join("../renders/voices/gallery/%s.mp3" % cid)
		if not voice_client.play_audio_file(mp3, role):
			voice_client.speak_live(role, str(c0.get("catchphrase", "En avant en réalité virtuelle !")))


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		match event.keycode:
			KEY_T:
				_apply_xr_mode(XRMode.MINIFIG_IMMERSION if current_mode == XRMode.TABLETOP_DIORAMA else XRMode.TABLETOP_DIORAMA)
			KEY_P:
				_set_passthrough(not passthrough_enabled)
			KEY_LEFT:
				_load_scene_by_index(scene_idx - 1)
			KEY_RIGHT:
				_load_scene_by_index(scene_idx + 1)
			KEY_M, KEY_V, KEY_SPACE:
				_trigger_hero_action_and_voice()
			KEY_C, KEY_ESCAPE:
				get_tree().change_scene_to_file("res://scenes/StudioGallery.tscn")


func _process(delta: float) -> void:
	scene_builder.step_animation(delta)
	for ch in active_heroes:
		if is_instance_valid(ch):
			ch.update_animation(delta)

	if xr_active and current_mode == XRMode.MINIFIG_IMMERSION:
		# Locomotion confort Meta Quest 3S : Stick Gauche = marche, Stick Droit = snap turn 30°
		var stick_l := left_ctrl.get_vector2("primary")
		if stick_l.length() > 0.2:
			var fwd := -xr_origin.global_transform.basis.z
			var right := xr_origin.global_transform.basis.x
			var move := (right * stick_l.x + fwd * stick_l.y) * 5.2 * delta
			xr_origin.position.x = clampf(xr_origin.position.x + move.x, -26.0, 26.0)
			xr_origin.position.z = clampf(xr_origin.position.z + move.z, -20.0, 20.0)
		snap_turn_cooldown = maxf(0.0, snap_turn_cooldown - delta)
		var stick_r := right_ctrl.get_vector2("primary")
		if absf(stick_r.x) > 0.65 and snap_turn_cooldown <= 0.0:
			xr_origin.rotate_y(deg_to_rad(-30.0 if stick_r.x > 0.0 else 30.0))
			snap_turn_cooldown = 0.35
	elif not xr_active and current_mode == XRMode.TABLETOP_DIORAMA:
		world_anchor.rotation.y = sin(Time.get_ticks_msec() * 0.0003) * 0.18


func _capture_xr_qa_snaps() -> void:
	var out_dir := ProjectSettings.globalize_path("res://").path_join("../renders/qa_catalog")
	DirAccess.make_dir_recursive_absolute(out_dir)

	# 1. Capture Mode Diorama Maquette sur Table (Baie des Corsaires 72x64m à l'échelle 1:18 !)
	_load_scene_by_index(2)
	_apply_xr_mode(XRMode.TABLETOP_DIORAMA)
	for _i in range(12):
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out_dir.path_join("vr_quest3s_tabletop_diorama.png"))

	# 2. Capture Mode Immersion 1:1 Taille Minifig (Hangar Spatial + Sabre Laser LED en main droite !)
	_load_scene_by_index(0)
	_apply_xr_mode(XRMode.MINIFIG_IMMERSION)
	for _i in range(12):
		await get_tree().process_frame
	get_viewport().get_texture().get_image().save_png(out_dir.path_join("vr_quest3s_minifig_immersion.png"))

	print("[XR-QA] Saved Tabletop Diorama & Minifig Immersion VR snapshots!")
	get_tree().quit(0)
