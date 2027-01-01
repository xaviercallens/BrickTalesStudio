shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, diffuse_burley, specular_schlick_ggx;

// Modèle physique plastique ABS injecté (IOR ~1.54, F0 ~0.045, vernis clearcoat)
uniform vec4 albedo_color : source_color = vec4(0.16, 0.44, 0.86, 1.0);
uniform float metallic_amount : hint_range(0.0, 1.0) = 0.02;
uniform float roughness_base : hint_range(0.04, 0.65) = 0.13;
uniform float clearcoat_amount : hint_range(0.0, 1.0) = 0.92;
uniform float clearcoat_roughness : hint_range(0.02, 0.35) = 0.06;
uniform float micro_grain_strength : hint_range(0.0, 0.12) = 0.032;
uniform float rim_sheen : hint_range(0.0, 0.35) = 0.10;
uniform float sss_warmth : hint_range(0.0, 0.25) = 0.06;
uniform vec4 emission_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_energy : hint_range(0.0, 14.0) = 0.0;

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
	// Micro-imperfections réalistes du moulage ABS (très subtiles)
	float smudge = value_noise(v_world_pos * 14.0);
	float fine_grain = value_noise(v_world_pos * 56.0);
	float micro = (smudge * 0.65 + fine_grain * 0.35) - 0.5;

	float ndotv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, 4.0);

	// Subtile chaleur de translucidité ABS sur les bords rasants
	vec3 warm_rim = mix(vec3(1.0), albedo_color.rgb * 1.25, 0.55);
	vec3 plastic_col = albedo_color.rgb + warm_rim * (fresnel * rim_sheen) + albedo_color.rgb * (fresnel * sss_warmth);

	ALBEDO = clamp(plastic_col, 0.0, 1.0);
	METALLIC = metallic_amount;
	SPECULAR = 0.44;
	ROUGHNESS = clamp(roughness_base + 0.08 + micro * micro_grain_strength, 0.14, 0.58);
	CLEARCOAT = clearcoat_amount * 0.34;
	CLEARCOAT_ROUGHNESS = clamp(clearcoat_roughness + 0.14 + micro * 0.025, 0.14, 0.36);
	EMISSION = emission_color.rgb * emission_energy;
}
