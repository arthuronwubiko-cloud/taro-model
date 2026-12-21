shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, diffuse_burley, specular_schlick_ggx;

// Companion Unified Fluid, Glass & Energy Aura Shader (GL Compatibility & Forward+ Safe).
// Handles flowing water, molten metal/lava, stained/architectural window glass, arcane barriers,
// and energy auras without Forward+-only depth texture dependencies.

group_uniforms Fluid_Colors;
uniform vec4 shallow_color : source_color = vec4(0.14, 0.58, 0.76, 0.72);
uniform vec4 deep_color : source_color = vec4(0.05, 0.22, 0.38, 0.90);
uniform vec4 foam_or_crest_color : source_color = vec4(0.84, 0.95, 1.0, 0.92);
uniform vec4 emission_tint : source_color = vec4(1.0, 0.36, 0.06, 1.0);
uniform float emission_energy : hint_range(0.0, 10.0) = 0.0;

group_uniforms Flow_And_Waves;
uniform sampler2D normal_tex_a : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D normal_tex_b : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D noise_tex : filter_linear_mipmap, repeat_enable;
uniform float uv_scale : hint_range(0.05, 20.0) = 1.6;
uniform vec2 flow_dir_a = vec2(0.08, 0.22);
uniform vec2 flow_dir_b = vec2(-0.06, 0.14);
uniform float flow_speed : hint_range(0.0, 4.0) = 0.85;
uniform float wave_amplitude : hint_range(0.0, 0.35) = 0.03;
uniform float wave_frequency : hint_range(0.1, 8.0) = 1.8;
uniform float normal_depth : hint_range(0.0, 2.0) = 0.75;

group_uniforms Surface_Optics;
uniform float base_roughness : hint_range(0.02, 1.0) = 0.08;
uniform float metallic_base : hint_range(0.0, 1.0) = 0.0;
uniform float fresnel_power : hint_range(1.0, 8.0) = 3.5;
uniform float fresnel_boost : hint_range(0.0, 1.0) = 0.55;
uniform float foam_threshold : hint_range(0.0, 1.0) = 0.68;
uniform float base_alpha : hint_range(0.05, 1.0) = 0.78;
uniform float rim_pulse_speed : hint_range(0.0, 8.0) = 2.0;

varying vec3 v_world_pos;

void vertex() {
	vec3 w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	if (wave_amplitude > 0.0005) {
		float w1 = sin(w_pos.x * wave_frequency + TIME * flow_speed * 2.2);
		float w2 = cos(w_pos.z * wave_frequency * 1.15 + TIME * flow_speed * 1.7);
		VERTEX.y += (w1 + w2) * 0.5 * wave_amplitude;
	}
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 uv_a = UV * uv_scale + flow_dir_a * TIME * flow_speed;
	vec2 uv_b = UV * (uv_scale * 1.37) + flow_dir_b * TIME * flow_speed;

	vec3 n_a = texture(normal_tex_a, uv_a).rgb * 2.0 - 1.0;
	vec3 n_b = texture(normal_tex_b, uv_b).rgb * 2.0 - 1.0;
	vec3 combined_n = normalize(vec3((n_a.xy + n_b.xy) * 0.5 * normal_depth, max(n_a.z * n_b.z, 0.001)));

	float n_mask = mix(texture(noise_tex, uv_a * 0.85).r, texture(noise_tex, uv_b * 1.25).r, 0.5);
	float ndv = clamp(1.0 - abs(dot(NORMAL, VIEW)), 0.0, 1.0);
	float fresnel = pow(max(ndv, 0.0001), fresnel_power);

	vec3 col = mix(deep_color.rgb, shallow_color.rgb, clamp(n_mask * 0.85 + fresnel * 0.45, 0.0, 1.0));
	float crest = smoothstep(foam_threshold, min(foam_threshold + 0.18, 0.99), n_mask + fresnel * 0.22);
	col = mix(col, foam_or_crest_color.rgb, crest * foam_or_crest_color.a);

	float pulse = 1.0;
	if (rim_pulse_speed > 0.001) {
		pulse = 0.82 + 0.18 * sin(TIME * rim_pulse_speed + v_world_pos.x * 0.4 + v_world_pos.z * 0.4);
	}

	ALBEDO = col;
	ROUGHNESS = clamp(base_roughness + crest * 0.35, 0.02, 1.0);
	METALLIC = metallic_base;
	NORMAL_MAP = combined_n * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 1.0;
	ALPHA = clamp(mix(base_alpha, 1.0, fresnel * fresnel_boost + crest * 0.28), 0.05, 1.0);
	EMISSION = emission_tint.rgb * (emission_energy * pulse * (0.45 + 0.55 * max(crest, fresnel)));
}
