shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

// Traînée plasma lumineuse progressive en arc de 120° lors du coup laser
// UV.x = 0.0 (début haut-droite) -> 1.0 (fin bas-gauche rentrant)
// UV.y = 0.0 (bord interne près de la poignée) -> 1.0 (bord externe pointe de la lame)

uniform vec4 arc_color : source_color = vec4(0.08, 0.58, 1.0, 1.0);
uniform float arc_alpha : hint_range(0.0, 1.0) = 0.0;
uniform float arc_progress : hint_range(0.0, 1.2) = 1.0;
uniform float arc_tail_length : hint_range(0.15, 1.0) = 0.62;
uniform float arc_energy : hint_range(0.5, 10.0) = 4.6;

void fragment() {
	// Masque progressif qui suit le bord d'attaque exact de la lame en mouvement !
	float head_dist = arc_progress - UV.x;
	float inside_trail = step(0.0, head_dist) * (1.0 - smoothstep(0.0, arc_tail_length, head_dist));
	float lead_edge = smoothstep(0.08, 0.0, abs(head_dist));

	float end_soft = smoothstep(0.0, 0.08, UV.x) * (1.0 - smoothstep(0.94, 1.0, UV.x));
	float radial = smoothstep(0.0, 0.22, UV.y) * (1.0 - smoothstep(0.84, 1.0, UV.y));

	vec3 hot_white = mix(arc_color.rgb, vec3(1.0, 1.0, 1.0), 0.85);
	vec3 col = mix(arc_color.rgb, hot_white, clamp(lead_edge * 0.9 + pow(UV.y, 2.0) * 0.25, 0.0, 1.0));

	float alpha = clamp((inside_trail * 0.85 + lead_edge * 0.95) * end_soft * radial * arc_alpha, 0.0, 1.0);
	ALBEDO = col * arc_energy;
	ALPHA = alpha;
}
