shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec4 albedo_color : source_color = vec4(0.16, 0.44, 0.86, 1.0);
uniform float metallic_amount : hint_range(0.0, 1.0) = 0.04;
uniform float roughness_base : hint_range(0.04, 0.6) = 0.16;
uniform float clearcoat_amount : hint_range(0.0, 1.0) = 0.88;
uniform float clearcoat_roughness : hint_range(0.02, 0.35) = 0.08;
uniform float micro_grain_strength : hint_range(0.0, 0.15) = 0.045;
uniform float rim_sheen : hint_range(0.0, 0.4) = 0.12;
uniform vec4 emission_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_energy : hint_range(0.0, 12.0) = 0.0;

varying vec3 v_world_pos;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float value_noise(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);

	float n000 = hash31(i + vec3(0.0, 0.0, 0.0));
	float n100 = hash31(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash31(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash31(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash31(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash31(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash31(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash31(i + vec3(1.0, 1.0, 1.0));

	float nx00 = mix(n000, n100, f.x);
	float nx10 = mix(n010, n110, f.x);
	float nx01 = mix(n001, n101, f.x);
	float nx11 = mix(n011, n111, f.x);

	float nxy0 = mix(nx00, nx10, f.y);
	float nxy1 = mix(nx01, nx11, f.y);
	return mix(nxy0, nxy1, f.z);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	// Micro-imperfections du plastique ABS injecté (très légères variations de rugosité)
	float smudge = value_noise(v_world_pos * 11.0);
	float fine_grain = value_noise(v_world_pos * 48.0);
	float micro = (smudge * 0.65 + fine_grain * 0.35) - 0.5;

	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	vec3 plastic_col = albedo_color.rgb + vec3(fresnel * rim_sheen);

	ALBEDO = clamp(plastic_col, 0.0, 1.0);
	METALLIC = metallic_amount;
	SPECULAR = 0.62;
	ROUGHNESS = clamp(roughness_base + micro * micro_grain_strength, 0.05, 0.55);
	CLEARCOAT = clearcoat_amount;
	CLEARCOAT_ROUGHNESS = clamp(clearcoat_roughness + micro * 0.03, 0.02, 0.30);
	EMISSION = emission_color.rgb * emission_energy;
}
