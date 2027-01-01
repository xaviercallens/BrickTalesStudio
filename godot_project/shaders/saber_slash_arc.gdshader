shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

// Traînée plasma lumineuse en arc de cercle lors des coups de sabre laser
uniform vec4 arc_color : source_color = vec4(0.10, 0.62, 1.0, 1.0);
uniform float arc_alpha : hint_range(0.0, 1.0) = 0.0;
uniform float arc_energy : hint_range(0.5, 8.0) = 3.2;

void fragment() {
	// UV.x : le long de l'arc (0 = traîne arrière, 1 = bord d'attaque de la lame)
	// UV.y : rayon intérieur -> extérieur
	float trail_fade = smoothstep(0.0, 0.85, UV.x) * (1.0 - smoothstep(0.92, 1.0, UV.x));
	float radial_fade = smoothstep(0.0, 0.25, UV.y) * (1.0 - smoothstep(0.85, 1.0, UV.y));
	float hot_edge = smoothstep(0.68, 0.95, UV.x);
	vec3 col = mix(arc_color.rgb, vec3(1.0, 1.0, 1.0), hot_edge * 0.72);
	ALBEDO = col * arc_energy;
	ALPHA = clamp(trail_fade * radial_fade * arc_alpha, 0.0, 1.0);
}
