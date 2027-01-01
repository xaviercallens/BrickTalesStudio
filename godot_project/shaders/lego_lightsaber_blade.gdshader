shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, unshaded;

// Shader Sabre Laser LED Polycarbonate (calibré sur les photos Light My Bricks) :
// - Corps de lame intensément SATURÉ dans la couleur du sabre (rouge profond, bleu électrique, vert émeraude, violet)
// - Fin filet incandescent blanc uniquement au cœur exact (pow 7.5), à la LED de base et à la pointe
// - Micro-bulles internes typiques du polycarbonate translucide LEGO

uniform vec4 blade_color : source_color = vec4(0.06, 0.45, 1.0, 1.0);
uniform float core_energy : hint_range(0.5, 8.0) = 2.1;
uniform float rim_energy : hint_range(0.5, 8.0) = 3.4;
uniform float blade_height : hint_range(0.5, 3.0) = 1.60;

varying vec3 v_local_pos;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

void vertex() {
	v_local_pos = VERTEX;
}

void fragment() {
	float ndotv = clamp(abs(dot(normalize(NORMAL), normalize(VIEW))), 0.0, 1.0);
	float y_norm = clamp(v_local_pos.y / max(blade_height, 0.01), 0.0, 1.0);

	// Fin cœur incandescent + large corps de lame richement coloré (sans blanchir tout le sabre !)
	float thin_core = pow(ndotv, 7.5);
	float body_sat = 0.65 + 0.55 * pow(1.0 - ndotv, 1.2);

	// Micro-bulles internes du plastique translucide
	float bubble = step(0.86, hash31(floor(v_local_pos * 28.0 + vec3(0.0, TIME * 0.3, 0.0))));

	// LED plus vive à l'émetteur (base) et à l'extrémité
	float emitter_flare = exp(-y_norm * 7.5) * 0.95;
	float tip_flare = smoothstep(0.90, 1.0, y_norm) * 0.70;
	float pulse = 0.95 + 0.05 * sin(TIME * 24.0 + y_norm * 8.0);

	vec3 hot_center = mix(blade_color.rgb, vec3(1.0, 1.0, 1.0), 0.72);
	vec3 col = blade_color.rgb * (rim_energy * body_sat)
		+ hot_center * (core_energy * (thin_core * 0.65 + emitter_flare + tip_flare + bubble * 0.28));

	ALBEDO = col * pulse;
}
