class_name BrickMaterials
extends RefCounted

const ABS_SHADER := preload("res://shaders/lego_abs_plastic.gdshader")


static func abs_plastic(
	color: Color,
	metallic: float = 0.04,
	roughness: float = 0.14,
	emission_energy: float = 0.0,
	clearcoat: float = 0.92
) -> ShaderMaterial:
	var mat := ShaderMaterial.new()
	mat.shader = ABS_SHADER
	mat.set_shader_parameter("albedo_color", color)
	mat.set_shader_parameter("metallic_amount", metallic)
	mat.set_shader_parameter("roughness_base", roughness)
	mat.set_shader_parameter("clearcoat_amount", clearcoat)
	mat.set_shader_parameter("clearcoat_roughness", 0.06)
	mat.set_shader_parameter("micro_grain_strength", 0.04)
	mat.set_shader_parameter("rim_sheen", 0.14)
	mat.set_shader_parameter("emission_color", color)
	mat.set_shader_parameter("emission_energy", emission_energy)
	return mat


static func chrome_metal(color: Color = Color("#C8D0DC")) -> ShaderMaterial:
	return abs_plastic(color, 0.88, 0.14, 0.0, 0.75)


static func plasma_glow(color: Color, energy: float = 6.5) -> ShaderMaterial:
	return abs_plastic(color, 0.0, 0.05, energy, 0.98)
