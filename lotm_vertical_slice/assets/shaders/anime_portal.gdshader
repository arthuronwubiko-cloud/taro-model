shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled, unshaded;

// Stylized anime waygate / arcane portal shader with swirling rune rings
// and controlled HDR energy so portals never blow out to solid white.

uniform vec4 outer_color : source_color = vec4(0.24, 0.52, 0.96, 1.0);
uniform vec4 inner_color : source_color = vec4(0.62, 0.40, 0.98, 1.0);
uniform vec4 core_color : source_color = vec4(0.88, 0.95, 1.0, 1.0);
uniform float glow_energy : hint_range(0.4, 2.0) = 1.25;
uniform float swirl_speed : hint_range(0.1, 4.0) = 1.15;
uniform float opacity : hint_range(0.2, 1.0) = 0.94;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r = length(p);
	float theta = atan(p.y, p.x);

	float t = TIME * swirl_speed;
	float spiral_a = 0.5 + 0.5 * sin(theta * 5.0 - r * 11.0 + t * 2.4);
	float spiral_b = 0.5 + 0.5 * cos(theta * 3.0 + r * 8.0 - t * 1.7);
	float rings = smoothstep(0.35, 0.85, sin(r * 18.0 - t * 3.2) * 0.5 + 0.5);

	float edge_fade = 1.0 - smoothstep(0.76, 0.99, r);
	float rim_ring = smoothstep(0.58, 0.74, r) * (1.0 - smoothstep(0.78, 0.95, r));
	float core_mask = 1.0 - smoothstep(0.08, 0.42, r);

	float pattern = clamp(spiral_a * 0.55 + spiral_b * 0.45, 0.0, 1.0);
	float cel_pattern = smoothstep(0.32, 0.52, pattern);

	vec3 col = mix(outer_color.rgb, inner_color.rgb, cel_pattern);
	col = mix(col, core_color.rgb, clamp(core_mask * 0.72 + rim_ring * 0.55 + rings * 0.22, 0.0, 0.78));

	ALBEDO = col * min(glow_energy, 1.32);
	ALPHA = clamp((edge_fade * 0.88 + rim_ring * 0.75) * opacity, 0.0, 1.0);
}
