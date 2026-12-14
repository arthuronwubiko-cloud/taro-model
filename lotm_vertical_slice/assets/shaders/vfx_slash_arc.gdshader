shader_type spatial;
render_mode blend_add, depth_draw_never, cull_disabled, unshaded;

uniform vec4 core_color : source_color = vec4(0.918, 0.878, 0.800, 1.0);
uniform vec4 trail_color : source_color = vec4(0.620, 0.400, 0.980, 1.0);
uniform float hdr_glow : hint_range(0.5, 5.0) = 2.20;
uniform float sweep_progress : hint_range(0.0, 1.0) = 0.55;
uniform float dissolve_amount : hint_range(0.0, 1.0) = 0.0;
uniform float arc_thickness : hint_range(0.05, 0.85) = 0.28;
uniform float arc_angle_rad : hint_range(0.4, 6.283) = 2.45;
uniform float ring_mode : hint_range(0.0, 1.0) = 0.0;
uniform float flip_sweep : hint_range(0.0, 1.0) = 0.0;
uniform float opacity : hint_range(0.0, 1.0) = 0.88;
uniform float low_spark_mode : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float r_outer = length(p);
	vec2 safe_p = r_outer > 0.0001 ? p : vec2(0.0, 0.0001);

	float shape_alpha = 0.0;
	float core_bias = 0.0;
	float theta = atan(safe_p.x, -safe_p.y);

	if (ring_mode >= 0.5) {
		float ring_r = mix(0.22, 0.86, clamp(sweep_progress, 0.0, 1.0));
		float ring_w = max(arc_thickness * 0.45, 0.04);
		float d_ring = abs(r_outer - ring_r);
		float band = 1.0 - smoothstep(ring_w * 0.25, ring_w, d_ring);
		float radial_fade = 1.0 - smoothstep(0.86, 0.99, r_outer);
		float rays = 0.72 + 0.28 * sin(theta * 12.0 + r_outer * 18.0 - sweep_progress * 10.0);
		shape_alpha = band * radial_fade * rays;
		core_bias = pow(max(band, 0.0001), 2.2);
	} else {
		// Crescent blade/spell arc oriented toward UV.y=0 (forward -Z when QuadMesh rotates -90 deg X).
		float half_span = clamp(arc_angle_rad * 0.5, 0.35, 3.10);
		float ang_norm = clamp(theta / max(half_span, 0.0001), -1.4, 1.4);
		float ang_u = ang_norm * 0.5 + 0.5;
		if (flip_sweep >= 0.5) {
			ang_u = 1.0 - ang_u;
		}
		float span_mask = smoothstep(0.0, 0.14, ang_u) * (1.0 - smoothstep(0.86, 1.0, ang_u));
		float tip_taper = pow(max(clamp(1.0 - abs(ang_norm), 0.0, 1.0), 0.0001), 0.85);

		float r_inner = length(p - vec2(0.0, 0.22));
		float thick = clamp(arc_thickness, 0.05, 0.85) * (0.45 + 0.55 * tip_taper);
		float outer_edge = 1.0 - smoothstep(0.82, 0.96, r_outer);
		float inner_edge = smoothstep(0.76 - thick, 0.88 - thick * 0.45, r_inner);
		float crescent = outer_edge * inner_edge * span_mask;

		// Leading edge sweep across the arc length.
		float head_pos = clamp(sweep_progress, 0.0, 1.0) * 1.18;
		float trail_dist = head_pos - ang_u;
		float sweep_mask = smoothstep(-0.10, 0.04, trail_dist) * (1.0 - smoothstep(0.28, 1.05, trail_dist));
		float lead_hot = exp(-pow(max(abs(trail_dist - 0.02) * 5.0, 0.0001), 2.0));

		float streaks = 0.72 + 0.28 * sin(r_outer * 34.0 - sweep_progress * 12.0 + ang_u * 8.0);
		shape_alpha = crescent * mix(0.35, 1.0, sweep_mask) * streaks;
		core_bias = clamp(pow(max(crescent, 0.0001), 2.0) * (0.65 + 0.55 * lead_hot), 0.0, 1.0);
	}

	// Soft procedural dissolve as the arc/ring finishes.
	float dissolve = clamp(dissolve_amount, 0.0, 1.0);
	float grain = 0.5 + 0.5 * sin(safe_p.x * 26.0 + cos(safe_p.y * 23.0) * 2.1 + TIME * 7.5);
	float dissolve_mask = smoothstep(dissolve * 0.88, dissolve * 0.88 + 0.24, shape_alpha * (0.72 + 0.28 * grain));
	float life_fade = clamp(1.0 - dissolve, 0.0, 1.0);
	float final_alpha = clamp(shape_alpha * dissolve_mask * life_fade * opacity, 0.0, 1.0);

	float low_spark = clamp(low_spark_mode, 0.0, 1.0);
	float clamped_hdr = clamp(hdr_glow, 0.35, mix(4.5, 1.05, low_spark));
	float low_blend = smoothstep(0.60, 1.15, clamped_hdr) * (1.0 - 0.55 * low_spark);
	float edge_glow = mix(clamped_hdr * 0.90, 1.05, low_blend);
	float core_glow = mix(clamped_hdr, max(clamped_hdr, 1.15), low_blend);
	vec3 arc_col = mix(trail_color.rgb, core_color.rgb, core_bias);
	float glow_mult = mix(edge_glow, core_glow, core_bias);

	ALBEDO = arc_col * glow_mult;
	ALPHA = final_alpha;
}
