extends Node3D

## BrickTales Genie World Studio (v3.0.0) — Mondes LEGO Génératifs & Éditables !
## Architecture hybride Neuro-Symbolique 3D :
## - Compositeur Sémantique style **Hy-World 3** : crée n'importe quel monde LEGO 3D depuis un
##   prompt vocal/texte, puis édite-le en direct (*« ajoute un volcan »*, *« mets la nuit »*...).
## - Import `.GLB` depuis **HY-World 2.0 / 3** (`assets/custom_glb/`) via `OasisBrickFoundry`
##   avec collisions Jolt Physics + shader ABS verni.
## - Export en 1 clic (`S`) d'un **Pack Image-to-World Seed** propre (`1280×720` LingBot-World 2.0
##   / Reactor & `864×480` Matrix-Game 4.0) !
## - Exploration immédiate en 3D avec Léo & Zara (ZQSD / Manette USB / Double-saut / Sabre).

const BrickMat := preload("res://scripts/brick_materials.gd")
const BrickCharScript := preload("res://scripts/brick_character.gd")
const LDrawLoader := preload("res://artifacts/ldraw_mesh_loader.gd")
const OasisFoundryScript := preload("res://scripts/oasis_brick_foundry.gd")
const MicCmdScript := preload("res://scripts/mic_command_controller.gd")

const SERVER_BASE := "http://127.0.0.1:8745"

@onready var camera: Camera3D = $MainCamera
@onready var world_env: WorldEnvironment = $WorldEnvironment

var world_root: Node3D
var foundry: OasisFoundryScript
var mic_controller: MicCmdScript
var gen_http: HTTPRequest
var edit_http: HTTPRequest
var seed_http: HTTPRequest

var current_world: Dictionary = {}
var animated_props: Array[Node3D] = []
var hero: BrickCharScript
var partner: BrickCharScript

var jumps_left: int = 2
var jump_held: bool = false
var attack_timer: float = 0.0
var flip_timer: float = 0.0
var cam_yaw: float = 0.0
var glb_import_idx: int = 0

# UI
var hud_layer: CanvasLayer
var prompt_input: LineEdit
var mic_btn: Button
var status_label: Label
var world_info_label: Label


func _ready() -> void:
	world_root = Node3D.new()
	world_root.name = "GeneratedWorldRoot"
	add_child(world_root)

	foundry = OasisFoundryScript.new()
	foundry.name = "OasisBrickFoundry"
	foundry.asset_loaded.connect(func(aname: String, _n: Node3D) -> void:
		_set_status("Maillage HY-World .GLB importé avec collisions Jolt + ABS : " + aname, Color("#86EFAC"))
	)
	foundry.asset_failed.connect(func(_a: String, r: String) -> void:
		_set_status("Import .GLB : " + r, Color("#FDBA74"))
	)
	add_child(foundry)

	mic_controller = MicCmdScript.new()
	mic_controller.listening_changed.connect(func(l: bool) -> void:
		mic_btn.text = "STOP (V)" if l else "Micro (V)"
	)
	mic_controller.command_received.connect(func(d: Dictionary) -> void:
		var t := str(d.get("transcript", "")).strip_edges()
		if not t.is_empty():
			prompt_input.text = t
			_request_generate_world(t)
	)
	add_child(mic_controller)

	gen_http = HTTPRequest.new()
	gen_http.timeout = 20.0
	gen_http.request_completed.connect(_on_world_response)
	add_child(gen_http)

	edit_http = HTTPRequest.new()
	edit_http.timeout = 20.0
	edit_http.request_completed.connect(_on_world_response)
	add_child(edit_http)

	seed_http = HTTPRequest.new()
	seed_http.timeout = 20.0
	seed_http.request_completed.connect(_on_seed_exported)
	add_child(seed_http)

	_build_ui()
	_spawn_explorers()
	_build_world_from_dict(_make_default_world())

	if "--snap-genie" in OS.get_cmdline_user_args():
		call_deferred("_capture_genie_qa_snap")


func _make_style(bg: Color, border: Color, bw: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = border
	sb.border_width_left = bw
	sb.border_width_right = bw
	sb.border_width_top = bw
	sb.border_width_bottom = bw
	sb.corner_radius_top_left = 10
	sb.corner_radius_top_right = 10
	sb.corner_radius_bottom_left = 10
	sb.corner_radius_bottom_right = 10
	sb.content_margin_left = 10
	sb.content_margin_right = 10
	sb.content_margin_top = 6
	sb.content_margin_bottom = 6
	return sb


func _build_ui() -> void:
	hud_layer = CanvasLayer.new()
	add_child(hud_layer)

	var top := PanelContainer.new()
	top.anchor_left = 0.015
	top.anchor_right = 0.985
	top.offset_top = 10
	top.offset_bottom = 104
	top.add_theme_stylebox_override("panel", _make_style(Color(0.05, 0.09, 0.16, 0.92), Color("#00F0FF"), 2))
	hud_layer.add_child(top)

	var tv := VBoxContainer.new()
	tv.add_theme_constant_override("separation", 6)
	top.add_child(tv)

	var row1 := HBoxContainer.new()
	row1.add_theme_constant_override("separation", 8)
	tv.add_child(row1)

	var title := Label.new()
	title.text = "GENIE WORLD v3"
	title.add_theme_font_size_override("font_size", 18)
	title.modulate = Color("#00F0FF")
	row1.add_child(title)

	mic_btn = Button.new()
	mic_btn.text = "Micro (V)"
	mic_btn.add_theme_stylebox_override("normal", _make_style(Color("#0284C7"), Color("#7DD3FC"), 2))
	mic_btn.pressed.connect(func() -> void: mic_controller.toggle_listening())
	row1.add_child(mic_btn)

	prompt_input = LineEdit.new()
	prompt_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	prompt_input.placeholder_text = "Invente ou édite un monde (ex: Cité sous-marine avec volcan doré et pont arc-en-ciel !)"
	prompt_input.text_submitted.connect(func(t: String) -> void: _request_generate_world(t))
	row1.add_child(prompt_input)

	var gen_btn := Button.new()
	gen_btn.text = "Créer Monde"
	gen_btn.add_theme_stylebox_override("normal", _make_style(Color("#7C3AED"), Color("#C4B5FD"), 2))
	gen_btn.pressed.connect(func() -> void: _request_generate_world(prompt_input.text))
	row1.add_child(gen_btn)

	var edit_btn := Button.new()
	edit_btn.text = "+ Éditer (Hy-World)"
	edit_btn.add_theme_stylebox_override("normal", _make_style(Color("#0F766E"), Color("#5EEAD4"), 2))
	edit_btn.pressed.connect(func() -> void: _request_edit_world(prompt_input.text))
	row1.add_child(edit_btn)

	var glb_btn := Button.new()
	glb_btn.text = "Import .GLB"
	glb_btn.pressed.connect(_import_hy_world_glb)
	row1.add_child(glb_btn)

	var seed_btn := Button.new()
	seed_btn.text = "Seed LingBot (S)"
	seed_btn.add_theme_stylebox_override("normal", _make_style(Color("#B45309"), Color("#FDE047"), 2))
	seed_btn.pressed.connect(_export_seed_pack)
	row1.add_child(seed_btn)

	var gal_btn := Button.new()
	gal_btn.text = "Galerie"
	gal_btn.pressed.connect(func() -> void: get_tree().change_scene_to_file("res://scenes/StudioGallery.tscn"))
	row1.add_child(gal_btn)

	status_label = Label.new()
	status_label.text = "Architecture Hybride v3.0 : Compositeur 3D Persistant (Hy-World 3) + Export Seed LingBot-World 2.0 / Matrix-Game 4.0 (S) !"
	status_label.add_theme_font_size_override("font_size", 14)
	status_label.modulate = Color("#BAE6FD")
	status_label.clip_text = true
	tv.add_child(status_label)

	# Bandeau bas info monde + commandes
	var bot := PanelContainer.new()
	bot.anchor_left = 0.015
	bot.anchor_right = 0.985
	bot.anchor_top = 1.0
	bot.anchor_bottom = 1.0
	bot.offset_top = -56
	bot.offset_bottom = -10
	bot.add_theme_stylebox_override("panel", _make_style(Color(0.05, 0.08, 0.14, 0.88), Color("#38BDF8"), 2))
	hud_layer.add_child(bot)

	world_info_label = Label.new()
	world_info_label.add_theme_font_size_override("font_size", 14)
	world_info_label.modulate = Color("#FDE047")
	world_info_label.clip_text = true
	bot.add_child(world_info_label)


func _set_status(txt: String, col: Color = Color("#BAE6FD")) -> void:
	if status_label:
		status_label.text = txt
		status_label.modulate = col


func _spawn_explorers() -> void:
	hero = BrickCharScript.new()
	hero.name = "GenieHero"
	hero.setup({
		"id": "leo", "name": "Léo le Chevalier", "archetype": "knight",
		"primary_color": "#1252C4", "accent_color": "#F5C724", "saber_color": "#1498FF",
	})
	hero.set_saber_ignited(true)
	hero.position = Vector3(-1.4, 0.25, 4.2)
	add_child(hero)

	partner = BrickCharScript.new()
	partner.name = "GeniePartner"
	partner.setup({
		"id": "zara", "name": "Capitaine Zara", "archetype": "captain",
		"primary_color": "#D92638", "accent_color": "#FFD43B", "saber_color": "#FF2A4B",
		"cape_color": "#B91C1C",
	})
	partner.set_saber_ignited(true)
	partner.position = Vector3(1.8, 0.25, 4.4)
	add_child(partner)


func _make_default_world() -> Dictionary:
	return {
		"ok": true,
		"slug": "cite_sous_marine_volcan_genie",
		"title": "Cité Sous-Marine de Corail, Volcan Doré & Pont Arc-en-Ciel",
		"prompt": "Une cité sous-marine de corail avec un volcan doré, un pont arc-en-ciel et un château de cristal",
		"biome_id": "sous_marin",
		"biome_label": "Cité Sous-Marine de Corail",
		"sky_top": "#072B52",
		"sky_horizon": "#1FA6B8",
		"floor_color": "#1A6B8A",
		"accent_color": "#00F5D4",
		"trim_color": "#FF6B9D",
		"objects": [
			{"id": "obj_1", "type": "volcano", "pos": [0.0, 0.0, -14.5], "scale": 1.15, "color": "#FF6A00", "accent": "#FFD43B"},
			{"id": "obj_2", "type": "castle_tower", "pos": [-12.0, 0.0, -9.5], "scale": 1.0, "color": "#E2E8F0", "accent": "#00F5D4"},
			{"id": "obj_3", "type": "giant_mushroom", "pos": [12.0, 0.0, -9.5], "scale": 1.1, "color": "#FF6B9D", "accent": "#00F5D4"},
			{"id": "obj_4", "type": "rainbow_bridge", "pos": [0.0, 0.0, -5.8], "scale": 1.0, "color": "#38BDF8", "accent": "#FDE047"},
			{"id": "obj_5", "type": "crystal_portal", "pos": [-7.2, 0.0, -13.5], "scale": 1.0, "color": "#00F5D4", "accent": "#FF6B9D"},
			{"id": "obj_6", "type": "rocket_ship", "pos": [8.5, 0.0, -14.0], "scale": 1.0, "color": "#F8FAFC", "accent": "#38BDF8"},
		],
	}


func _build_world_from_dict(w: Dictionary) -> void:
	current_world = w.duplicate(true)
	for c in world_root.get_children():
		c.queue_free()
	animated_props.clear()

	# Ciel & Ambiance
	var env := Environment.new()
	var sky := Sky.new()
	var sm := ProceduralSkyMaterial.new()
	sm.sky_top_color = Color(str(w.get("sky_top", "#072B52")))
	sm.sky_horizon_color = Color(str(w.get("sky_horizon", "#1FA6B8")))
	sm.ground_bottom_color = Color(str(w.get("floor_color", "#1A6B8A"))).darkened(0.35)
	sm.ground_horizon_color = Color(str(w.get("sky_horizon", "#1FA6B8"))).darkened(0.1)
	sky.sky_material = sm
	env.background_mode = Environment.BG_SKY
	env.sky = sky
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(str(w.get("sky_horizon", "#9AD8F0")))
	env.ambient_light_energy = 0.72
	env.reflected_light_source = Environment.REFLECTION_SOURCE_DISABLED
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.glow_enabled = true
	env.glow_hdr_threshold = 1.8
	env.glow_intensity = 0.55
	world_env.environment = env

	var floor_col := Color(str(w.get("floor_color", "#1A6B8A")))
	var accent_col := Color(str(w.get("accent_color", "#00F5D4")))

	# Grande plaque de base LEGO 72x64m + tenons GPU MultiMesh
	_add_wbox(Vector3(0.0, -0.25, 0.0), Vector3(72.0, 0.5, 64.0), floor_col, 0.06, 0.14, 0.0, true)
	_add_wbox(Vector3(0.0, 0.05, 0.0), Vector3(22.0, 0.18, 16.0), floor_col.lightened(0.14), 0.08, 0.12, 0.0, true)
	for sx in [-11.2, 11.2]:
		_add_wbox(Vector3(sx, 0.14, 0.0), Vector3(0.32, 0.08, 16.4), accent_col, 0.0, 0.06, 3.0, false)
	_add_wstuds(Vector3(0.0, 0.04, 0.0), 26, 22, 2.4, floor_col.lightened(0.08))

	# Construction de chaque structure du Graphe Sémantique
	var objs: Array = w.get("objects", [])
	for obj in objs:
		var p_arr: Array = obj.get("pos", [0.0, 0.0, -10.0])
		var pos := Vector3(float(p_arr[0]), float(p_arr[1]), float(p_arr[2]))
		var scl := float(obj.get("scale", 1.0))
		var col := Color(str(obj.get("color", "#38BDF8")))
		var acc := Color(str(obj.get("accent", "#FFD43B")))
		_spawn_structure(str(obj.get("type", "crystal_portal")), pos, scl, col, acc)

	world_info_label.text = "%s | Biome: %s | %d structures 3D | ZQSD: Explorer | Espace x2: Saut | F: Sabre | S: Exporter Seed LingBot/Matrix-Game" % [
		str(w.get("title", "Monde Génie")),
		str(w.get("biome_label", "")),
		objs.size(),
	]


func _add_wbox(pos: Vector3, sz: Vector3, col: Color, met: float = 0.06, rgh: float = 0.14, em: float = 0.0, with_col: bool = true) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new()
	b.size = sz
	mi.mesh = b
	mi.material_override = BrickMat.abs_plastic(col, met, rgh, em)
	mi.position = pos
	world_root.add_child(mi)
	if with_col:
		var sb := StaticBody3D.new()
		sb.collision_layer = 1
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new()
		bs.size = sz
		cs.shape = bs
		sb.add_child(cs)
		mi.add_child(sb)
	return mi


func _add_wstuds(origin: Vector3, nx: int, nz: int, step: float, col: Color) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.instance_count = nx * nz
	var cyl := CylinderMesh.new()
	cyl.top_radius = step * 0.25
	cyl.bottom_radius = step * 0.25
	cyl.height = step * 0.10
	mm.mesh = cyl
	var sx := -((nx - 1) * step) * 0.5
	var sz := -((nz - 1) * step) * 0.5
	var idx := 0
	for ix in range(nx):
		for iz in range(nz):
			mm.set_instance_transform(idx, Transform3D(Basis.IDENTITY, origin + Vector3(sx + ix * step, 0.0, sz + iz * step)))
			idx += 1
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.material_override = BrickMat.abs_plastic(col, 0.06, 0.14)
	world_root.add_child(mmi)


func _spawn_structure(stype: String, pos: Vector3, scl: float, col: Color, acc: Color) -> void:
	match stype:
		"volcano":
			for tier in range(5):
				var w := (8.5 - tier * 1.35) * scl
				_add_wbox(pos + Vector3(0.0, (0.7 + tier * 1.3) * scl, 0.0), Vector3(w, 1.3 * scl, w), Color("#3D2B2E").lerp(Color("#6B2D26"), float(tier) / 5.0))
			var lava := _add_wbox(pos + Vector3(0.0, 6.8 * scl, 0.0), Vector3(2.4 * scl, 0.6 * scl, 2.4 * scl), col, 0.0, 0.06, 5.0, false)
			var cryst := LDrawLoader.create_mesh_instance("res://artifacts/meshes/crystal.obj", acc, 0.2, 0.08, 4.2)
			cryst.position = pos + Vector3(0.0, 7.6 * scl, 0.0)
			cryst.scale = Vector3.ONE * 2.2 * scl
			world_root.add_child(cryst)
			animated_props.append(cryst)
			animated_props.append(lava)
		"castle_tower":
			_add_wbox(pos + Vector3(0.0, 4.5 * scl, 0.0), Vector3(4.8 * scl, 9.0 * scl, 4.8 * scl), col, 0.08, 0.18)
			for cx in [-1.8, 0.0, 1.8]:
				for cz in [-1.8, 1.8]:
					_add_wbox(pos + Vector3(cx * scl, 9.6 * scl, cz * scl), Vector3(1.1 * scl, 1.2 * scl, 1.1 * scl), col.darkened(0.08), 0.08, 0.18, 0.0, false)
			_add_wbox(pos + Vector3(0.0, 10.6 * scl, 0.0), Vector3(1.6 * scl, 2.2 * scl, 0.25 * scl), acc, 0.0, 0.1, 2.0, false)
		"rainbow_bridge":
			var rcols: Array[Color] = [Color("#EF4444"), Color("#F97316"), Color("#FACC15"), Color("#22C55E"), Color("#38BDF8"), Color("#A855F7")]
			for i in range(rcols.size()):
				var ang := lerpf(-1.1, 1.1, float(i) / float(rcols.size() - 1))
				var bx := sin(ang) * 7.2 * scl
				var by := cos(ang) * 5.6 * scl
				_add_wbox(pos + Vector3(bx, by, 0.0), Vector3(2.8 * scl, 0.9 * scl, 2.6 * scl), rcols[i], 0.04, 0.10, 1.6, false)
		"giant_mushroom":
			_add_wbox(pos + Vector3(0.0, 2.6 * scl, 0.0), Vector3(1.8 * scl, 5.2 * scl, 1.8 * scl), Color("#F8FAFC"))
			_add_wbox(pos + Vector3(0.0, 5.6 * scl, 0.0), Vector3(6.2 * scl, 1.4 * scl, 6.2 * scl), col, 0.05, 0.12, 1.8)
			_add_wbox(pos + Vector3(0.0, 6.7 * scl, 0.0), Vector3(4.0 * scl, 1.0 * scl, 4.0 * scl), col.lightened(0.12), 0.05, 0.12, 2.2, false)
		"rocket_ship":
			_add_wbox(pos + Vector3(0.0, 4.2 * scl, 0.0), Vector3(2.4 * scl, 8.4 * scl, 2.4 * scl), col, 0.2, 0.12)
			_add_wbox(pos + Vector3(0.0, 9.5 * scl, 0.0), Vector3(1.4 * scl, 2.4 * scl, 1.4 * scl), acc, 0.15, 0.10, 1.8, false)
			for fx in [-1.8, 1.8]:
				_add_wbox(pos + Vector3(fx * scl, 1.6 * scl, 0.0), Vector3(1.3 * scl, 3.0 * scl, 0.5 * scl), acc)
		"gold_pyramid":
			for tier in range(5):
				var w := (8.0 - tier * 1.4) * scl
				_add_wbox(pos + Vector3(0.0, (0.65 + tier * 1.25) * scl, 0.0), Vector3(w, 1.25 * scl, w), col.darkened(tier * 0.04))
		"neon_tower":
			_add_wbox(pos + Vector3(0.0, 5.5 * scl, 0.0), Vector3(4.2 * scl, 11.0 * scl, 4.2 * scl), Color("#1E293B"), 0.22, 0.14)
			for wy in [2.5, 5.0, 7.5, 10.0]:
				_add_wbox(pos + Vector3(0.0, wy * scl, 2.15 * scl), Vector3(3.4 * scl, 0.65 * scl, 0.12), col, 0.0, 0.06, 3.4, false)
		"treasure_vault":
			_add_wbox(pos + Vector3(0.0, 1.8 * scl, 0.0), Vector3(4.4 * scl, 3.6 * scl, 3.0 * scl), Color("#8B4513"))
			_add_wbox(pos + Vector3(0.0, 2.2 * scl, 1.55 * scl), Vector3(1.2 * scl, 1.2 * scl, 0.2), col, 0.65, 0.10, 2.5, false)
		"laser_gate":
			for lx in [-3.4, 3.4]:
				_add_wbox(pos + Vector3(lx * scl, 2.2 * scl, 0.0), Vector3(0.8 * scl, 4.4 * scl, 0.8 * scl), Color("#1E293B"), 0.4, 0.16)
			for ly in [1.1, 2.1, 3.1]:
				_add_wbox(pos + Vector3(0.0, ly * scl, 0.0), Vector3(6.8 * scl, 0.14, 0.14), col, 0.0, 0.05, 4.8, false)
		_:
			var ring := MeshInstance3D.new()
			var tr := TorusMesh.new()
			tr.inner_radius = 2.6 * scl
			tr.outer_radius = 3.2 * scl
			ring.mesh = tr
			ring.material_override = BrickMat.plasma_glow(col, 4.2)
			ring.position = pos + Vector3(0.0, 3.8 * scl, 0.0)
			ring.rotation_degrees = Vector3(90.0, 0.0, 0.0)
			world_root.add_child(ring)
			animated_props.append(ring)


func _request_generate_world(prompt: String) -> void:
	prompt_input.release_focus()
	var p := prompt.strip_edges()
	if p.is_empty():
		return
	_set_status("Création du monde 3D : « %s »..." % p, Color("#FDE047"))
	var body := JSON.stringify({"prompt": p})
	var err := gen_http.request(SERVER_BASE + "/api/genie/generate", PackedStringArray(["Content-Type: application/json"]), HTTPClient.METHOD_POST, body)
	if err != OK:
		_set_status("Serveur hors-ligne : monde local affiché !", Color("#FDBA74"))


func _request_edit_world(edit_txt: String) -> void:
	prompt_input.release_focus()
	var p := edit_txt.strip_edges()
	if p.is_empty():
		p = "Ajoute un château géant !"
	_set_status("Compositeur Hy-World 3 : « %s »..." % p, Color("#5EEAD4"))
	var body := JSON.stringify({"world": current_world, "edit": p})
	var err := edit_http.request(SERVER_BASE + "/api/genie/edit", PackedStringArray(["Content-Type: application/json"]), HTTPClient.METHOD_POST, body)
	if err != OK:
		_set_status("Serveur hors-ligne : édition impossible.", Color("#FDBA74"))


func _on_world_response(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
	if result != HTTPRequest.RESULT_SUCCESS or code != 200:
		_set_status("Serveur Genie World injoignable (lance LANCER_BRICKTALES.cmd).", Color("#FDBA74"))
		return
	var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
	if typeof(parsed) != TYPE_DICTIONARY or not bool(parsed.get("ok", false)):
		_set_status("Bloqué : " + str(parsed.get("error", "Erreur")), Color("#FCA5A5"))
		return
	_build_world_from_dict(parsed)
	var summary := str(parsed.get("last_edit_summary", parsed.get("biome_label", "Monde généré !")))
	_set_status("Monde 3D mis à jour ! " + summary, Color("#86EFAC"))


func _import_hy_world_glb() -> void:
	var glbs := foundry.list_available_glbs()
	if glbs.is_empty():
		_set_status("Dépose un maillage .glb (exporté depuis HY-World 2.0) dans assets/custom_glb/ puis reclique !", Color("#FDE047"))
		return
	var chosen := glbs[glb_import_idx % glbs.size()]
	glb_import_idx += 1
	_set_status("Import asynchrone HY-World .GLB : " + chosen.get_file(), Color("#5EEAD4"))
	foundry.load_glb_threaded(chosen, true, true)


func _export_seed_pack() -> void:
	# Cache le HUD 1 image pour capturer un Seed LEGO 100 % propre pour LingBot-World 2.0 / Matrix-Game 4.0 !
	call_deferred("_do_export_seed_pack")


func _do_export_seed_pack() -> void:
	hud_layer.visible = false
	await get_tree().process_frame
	await get_tree().process_frame
	var img := get_viewport().get_texture().get_image()
	hud_layer.visible = true

	var slug := str(current_world.get("slug", "lego_genie_seed"))
	var seed_dir := ProjectSettings.globalize_path("res://").path_join("../renders/genie_seeds/" + slug)
	DirAccess.make_dir_recursive_absolute(seed_dir)
	var raw_png := seed_dir.path_join("seed_raw_capture.png")
	img.save_png(raw_png)

	var body := JSON.stringify({
		"image_path": raw_png,
		"prompt": str(current_world.get("prompt", "Monde LEGO BrickTales")),
		"slug": slug,
	})
	var err := seed_http.request(SERVER_BASE + "/api/genie/export-seed", PackedStringArray(["Content-Type: application/json"]), HTTPClient.METHOD_POST, body)
	if err != OK:
		_set_status("Seed PNG sauvegardé : " + raw_png, Color("#86EFAC"))


func _on_seed_exported(result: int, code: int, _h: PackedStringArray, body: PackedByteArray) -> void:
	if result == HTTPRequest.RESULT_SUCCESS and code == 200:
		var parsed: Variant = JSON.parse_string(body.get_string_from_utf8())
		if typeof(parsed) == TYPE_DICTIONARY and bool(parsed.get("ok", false)):
			_set_status("Pack Seed prêt (LingBot 1280x720 + Matrix-Game 864x480) : " + str(parsed.get("seed_dir", "")), Color("#86EFAC"))
			return
	_set_status("Seed raw sauvegardé dans renders/genie_seeds/ !", Color("#86EFAC"))


func _capture_genie_qa_snap() -> void:
	prompt_input.text = "Cité sous-marine de corail avec volcan doré et pont arc-en-ciel !"
	for _i in range(18):
		await get_tree().process_frame
	# Sauve aussi un vrai Seed propre sans HUD pour Reactor / LingBot-World 2.0 !
	hud_layer.visible = false
	await get_tree().process_frame
	var seed_img := get_viewport().get_texture().get_image()
	var seed_dir := ProjectSettings.globalize_path("res://").path_join("../renders/genie_seeds/demo_lego_seed")
	DirAccess.make_dir_recursive_absolute(seed_dir)
	seed_img.save_png(seed_dir.path_join("seed_raw_capture.png"))
	hud_layer.visible = true
	await get_tree().process_frame
	var ui_img := get_viewport().get_texture().get_image()
	var docs_dir := ProjectSettings.globalize_path("res://").path_join("../docs/images")
	DirAccess.make_dir_recursive_absolute(docs_dir)
	ui_img.save_jpg(docs_dir.path_join("genie_world_v3_composer.jpg"), 0.90)
	print("[GENIE-QA] Saved genie_world_v3_composer.jpg & seed_raw_capture.png!")
	get_tree().quit(0)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		if prompt_input and prompt_input.has_focus():
			if event.keycode == KEY_ESCAPE:
				prompt_input.release_focus()
			return
		match event.keycode:
			KEY_V: mic_controller.toggle_listening()
			KEY_S: _export_seed_pack()
			KEY_ESCAPE: get_tree().change_scene_to_file("res://scenes/StudioGallery.tscn")


func _process(delta: float) -> void:
	for p in animated_props:
		if is_instance_valid(p):
			p.rotation.y += delta * 0.9
	if is_instance_valid(hero): hero.update_animation(delta)
	if is_instance_valid(partner): partner.update_animation(delta)


func _physics_process(delta: float) -> void:
	if not is_instance_valid(hero):
		return
	var typing := (prompt_input != null and prompt_input.has_focus())
	var mx := 0.0 if typing else Input.get_joy_axis(0, JOY_AXIS_LEFT_X)
	var mz := 0.0 if typing else Input.get_joy_axis(0, JOY_AXIS_LEFT_Y)
	if absf(mx) < 0.18: mx = 0.0
	if absf(mz) < 0.18: mz = 0.0
	if not typing:
		if Input.is_key_pressed(KEY_A) or Input.is_key_pressed(KEY_Q) or Input.is_key_pressed(KEY_LEFT): mx -= 1.0
		if Input.is_key_pressed(KEY_D) or Input.is_key_pressed(KEY_RIGHT): mx += 1.0
		if Input.is_key_pressed(KEY_W) or Input.is_key_pressed(KEY_Z) or Input.is_key_pressed(KEY_UP): mz -= 1.0
		if Input.is_key_pressed(KEY_S) or Input.is_key_pressed(KEY_DOWN): mz += 1.0

	var mv := Vector3(mx, 0.0, mz).rotated(Vector3.UP, cam_yaw)
	if mv.length() > 1.0: mv = mv.normalized()

	hero.velocity.x = lerpf(hero.velocity.x, mv.x * 8.4, clampf(delta * 14.0, 0.0, 1.0))
	hero.velocity.z = lerpf(hero.velocity.z, mv.z * 8.4, clampf(delta * 14.0, 0.0, 1.0))
	if hero.is_on_floor(): jumps_left = 2
	var jnow := (not typing) and (Input.is_key_pressed(KEY_SPACE) or Input.is_joy_button_pressed(0, JOY_BUTTON_A))
	if jnow and not jump_held and jumps_left > 0:
		hero.velocity.y = 11.2 if jumps_left == 2 else 10.4
		if jumps_left == 1: flip_timer = 0.55
		jumps_left -= 1
	jump_held = jnow
	if not hero.is_on_floor(): hero.velocity.y -= 21.0 * delta
	hero.move_and_slide()
	hero.position.x = clampf(hero.position.x, -26.0, 26.0)
	hero.position.z = clampf(hero.position.z, -22.0, 22.0)
	if mv.length() > 0.12:
		hero.rotation.y = lerp_angle(hero.rotation.y, atan2(-mv.x, -mv.z), clampf(delta * 10.0, 0.0, 1.0))

	if (not typing) and (Input.is_key_pressed(KEY_F) or Input.is_joy_button_pressed(0, JOY_BUTTON_X)) and attack_timer <= 0.0:
		attack_timer = 0.78
		hero.set_action("slash_diag_120", true)
	attack_timer = maxf(0.0, attack_timer - delta)
	flip_timer = maxf(0.0, flip_timer - delta)
	if attack_timer <= 0.0:
		if flip_timer > 0.0: hero.set_action("jump_flip")
		elif mv.length() > 0.15: hero.set_action("run")
		else: hero.set_action("hero_super_pose")

	# Compagnon Zara suit Léo dans le monde généré !
	if is_instance_valid(partner):
		var to_h := Vector3(hero.position.x - partner.position.x, 0.0, hero.position.z - partner.position.z)
		var d := to_h.length()
		if d > 2.6:
			var dir := to_h / d
			partner.velocity.x = lerpf(partner.velocity.x, dir.x * 6.8, clampf(delta * 10.0, 0.0, 1.0))
			partner.velocity.z = lerpf(partner.velocity.z, dir.z * 6.8, clampf(delta * 10.0, 0.0, 1.0))
			partner.rotation.y = lerp_angle(partner.rotation.y, atan2(-dir.x, -dir.z), clampf(delta * 9.0, 0.0, 1.0))
			partner.set_action("run")
		else:
			partner.velocity.x = lerpf(partner.velocity.x, 0.0, clampf(delta * 10.0, 0.0, 1.0))
			partner.velocity.z = lerpf(partner.velocity.z, 0.0, clampf(delta * 10.0, 0.0, 1.0))
			partner.set_action("guard")
		if not partner.is_on_floor(): partner.velocity.y -= 21.0 * delta
		partner.move_and_slide()

	var desired := hero.position + Vector3(0.0, 4.4, 8.8).rotated(Vector3.UP, cam_yaw)
	camera.position = camera.position.lerp(desired, clampf(delta * 5.0, 0.0, 1.0))
	camera.look_at(hero.position + Vector3(0.0, 1.6, -4.0), Vector3.UP)
