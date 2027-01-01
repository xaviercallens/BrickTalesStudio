class_name LDrawMeshLoader
extends RefCounted

## Chargeur rapide de maillages .obj compilés depuis LDraw (CC BY 4.0) avec
## attribution automatique du shader plastique ABS verni par groupe de couleur LDraw.

const BrickMat := preload("res://scripts/brick_materials.gd")

static var _mesh_cache: Dictionary = {}

# Palette officielle LDraw (sRGB) pour les impressions et sous-couleurs
const LDRAW_PALETTE := {
	0: Color("#171A21"),   # Noir brillant (yeux, sourcils, bouche)
	1: Color("#124FA8"),   # Bleu
	2: Color("#237841"),   # Vert
	4: Color("#C91A1A"),   # Rouge
	7: Color("#9BA19D"),   # Gris clair
	14: Color("#F6CE3B"),  # Jaune minifig classique
	15: Color("#F5F7FA"),  # Blanc brillant
	19: Color("#E4CD9E"),  # Sable / Tan
	25: Color("#FE8A18"),  # Orange
	28: Color("#958A73"),  # Tan foncé
	70: Color("#582A12"),  # Brun foncé
	71: Color("#A0A5A9"),  # Gris bleu clair
	72: Color("#6C6E68"),  # Gris bleu foncé
	80: Color("#A5A9B4"),  # Argent métallique
	86: Color("#7C503A"),  # Brun sourcils/cils
	297: Color("#AA7F2E"), # Or perlé
	383: Color("#D4DCE6"), # Chrome argent
	484: Color("#A95500"), # Orange foncé badge
}


static func load_ldraw_obj(res_path: String) -> Dictionary:
	## Retourne {"mesh": ArrayMesh, "surface_colors": Array[int]} (mis en cache).
	if _mesh_cache.has(res_path):
		return _mesh_cache[res_path]

	var abs_path := ProjectSettings.globalize_path(res_path)
	if not FileAccess.file_exists(abs_path):
		push_error("LDrawMeshLoader: fichier introuvable : %s" % res_path)
		return {"mesh": ArrayMesh.new(), "surface_colors": []}

	var f := FileAccess.open(abs_path, FileAccess.READ)
	var verts: PackedVector3Array = PackedVector3Array()
	var norms: PackedVector3Array = PackedVector3Array()

	var current_col: int = 16
	var groups: Dictionary = {} # col_id -> {"v": PackedVector3Array, "n": PackedVector3Array}

	while not f.eof_reached():
		var line := f.get_line().strip_edges()
		if line.is_empty() or line.begins_with("#"):
			continue
		if line.begins_with("v "):
			var p := line.split(" ", false)
			if p.size() >= 4:
				verts.append(Vector3(float(p[1]), float(p[2]), float(p[3])))
		elif line.begins_with("vn "):
			var p := line.split(" ", false)
			if p.size() >= 4:
				norms.append(Vector3(float(p[1]), float(p[2]), float(p[3])))
		elif line.begins_with("usemtl "):
			var mname := line.substr(7).strip_edges()
			if mname.begins_with("ldraw_col_"):
				current_col = int(mname.substr(10))
			else:
				current_col = 16
		elif line.begins_with("f "):
			var parts := line.split(" ", false)
			if parts.size() >= 4:
				if not groups.has(current_col):
					groups[current_col] = {"v": PackedVector3Array(), "n": PackedVector3Array()}
				var gv: PackedVector3Array = groups[current_col]["v"]
				var gn: PackedVector3Array = groups[current_col]["n"]
				for k in [1, 2, 3]:
					var tok := parts[k].split("/")
					var vi := int(tok[0]) - 1
					var ni := int(tok[2]) - 1 if tok.size() >= 3 and not tok[2].is_empty() else -1
					gv.append(verts[vi])
					gn.append(norms[ni] if ni >= 0 and ni < norms.size() else Vector3.UP)
				groups[current_col]["v"] = gv
				groups[current_col]["n"] = gn

	var mesh := ArrayMesh.new()
	var surface_colors: Array[int] = []
	var sorted_cols := groups.keys()
	sorted_cols.sort()

	for col_id in sorted_cols:
		var gv: PackedVector3Array = groups[col_id]["v"]
		var gn: PackedVector3Array = groups[col_id]["n"]
		if gv.is_empty():
			continue
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = gv
		arrays[Mesh.ARRAY_NORMAL] = gn
		mesh.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		surface_colors.append(int(col_id))

	var entry := {"mesh": mesh, "surface_colors": surface_colors}
	_mesh_cache[res_path] = entry
	return entry


static func create_mesh_instance(
	res_path: String,
	main_color: Color,
	metallic: float = 0.03,
	roughness: float = 0.13,
	emission_energy: float = 0.0
) -> MeshInstance3D:
	var data := load_ldraw_obj(res_path)
	var mi := MeshInstance3D.new()
	mi.mesh = data["mesh"]
	var cols: Array = data["surface_colors"]
	for i in range(cols.size()):
		var cid: int = int(cols[i])
		var col: Color = main_color if cid == 16 else Color(LDRAW_PALETTE.get(cid, main_color))
		var met := 0.85 if cid == 383 else (metallic if cid == 16 else 0.03)
		var rgh := roughness if cid == 16 else 0.11
		var emi := emission_energy if cid == 16 else 0.0
		mi.set_surface_override_material(i, BrickMat.abs_plastic(col, met, rgh, emi))
	return mi
