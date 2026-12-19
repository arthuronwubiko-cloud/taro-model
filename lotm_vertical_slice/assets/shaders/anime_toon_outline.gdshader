shader_type spatial;
render_mode cull_front, unshaded, depth_draw_opaque;

// Distance-compensated inverted-hull anime outline shader.
// Works identically in Forward+ and GL Compatibility, and supports Skeleton3D skinning
// because Godot applies bone transforms to VERTEX and NORMAL before vertex() runs.

uniform vec4 outline_color : source_color = vec4(0.11, 0.09, 0.13, 1.0);
uniform float outline_width : hint_range(0.0, 0.08) = 0.009;
uniform float distance_scale : hint_range(0.0, 1.0) = 0.45;
uniform float fade_start : hint_range(5.0, 150.0) = 28.0;
uniform float fade_end : hint_range(10.0, 200.0) = 52.0;
uniform float corner_smooth_bias : hint_range(0.0, 0.5) = 0.0;
uniform float z_offset : hint_range(0.0, 0.02) = 0.0015;

varying float v_fade;

void vertex() {
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 cam_pos = INV_VIEW_MATRIX[3].xyz;
	float cam_dist = length(cam_pos - world_pos);

	float fade = 1.0 - smoothstep(fade_start, max(fade_end, fade_start + 1.0), cam_dist);
	v_fade = fade;

	if (outline_width > 0.0001 && fade > 0.01) {
		float sx = length(MODEL_MATRIX[0].xyz);
		float sy = length(MODEL_MATRIX[1].xyz);
		float sz = length(MODEL_MATRIX[2].xyz);
		float avg_scale = clamp((sx + sy + sz) / 3.0, 0.05, 25.0);

		float dist_comp = mix(1.0, clamp(cam_dist * 0.24, 0.55, 2.6), distance_scale);
		float eff_width = (outline_width * dist_comp * fade) / avg_scale;

		vec3 n = NORMAL;
		float n_len = length(n);
		n = n_len > 0.0001 ? (n / n_len) : vec3(0.0, 1.0, 0.0);

		if (corner_smooth_bias > 0.001) {
			float v_len = length(VERTEX);
			if (v_len > 0.0001) {
				n = normalize(mix(n, VERTEX / v_len, corner_smooth_bias));
			}
		}

		VERTEX += n * eff_width;
		// Subtle view-space Z bias away from camera prevents self-intersection on thin hair/cloth.
		if (z_offset > 0.0001) {
			vec3 view_dir = normalize(cam_pos - world_pos);
			vec3 local_view = normalize((inverse(MODEL_MATRIX) * vec4(view_dir, 0.0)).xyz);
			VERTEX -= local_view * (z_offset / avg_scale);
		}
	}
}

void fragment() {
	ALBEDO = outline_color.rgb;
}
