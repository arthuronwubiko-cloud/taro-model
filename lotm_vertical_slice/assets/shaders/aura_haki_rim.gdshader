shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform vec4 base_obsidian_color : source_color = vec4(0.0706, 0.0784, 0.1020, 1.0);
uniform vec4 rim_color : source_color = vec4(0.620, 0.400, 0.980, 1.0);
uniform vec4 vein_color : source_color = vec4(0.784, 0.608, 0.235, 1.0);
uniform vec4 observation_color : source_color = vec4(0.240, 0.880, 0.980, 1.0);
uniform vec4 observation_secondary_color : source_color = vec4(0.620, 0.400, 0.980, 1.0);

uniform float armament_strength : hint_range(0.0, 2.0) = 1.0;
uniform float observation_strength : hint_range(0.0, 2.0) = 0.0;
uniform float aura_stage : hint_range(0.0, 5.0) = 0.0;
uniform float sequence_rank : hint_range(0.0, 10.0) = 10.0;
uniform float mastery_ratio : hint_range(0.0, 1.0) = 0.0;
uniform float rim_power : hint_range(1.0, 6.0) = 2.6;
uniform float emission_energy : hint_range(0.0, 4.0) = 1.65;
uniform float pulse_speed : hint_range(0.0, 8.0) = 2.6;

varying vec3 v_local_pos;

void vertex() {
	v_local_pos = VERTEX;
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	float ndotv = clamp(dot(n, v), 0.0, 1.0);

	float stage_norm = clamp(aura_stage / 5.0, 0.0, 1.0);
	float seq_factor = clamp((10.0 - sequence_rank) / 10.0, 0.0, 1.0);
	float evo_factor = max(seq_factor, clamp(mastery_ratio, 0.0, 1.0));
	float arm_w = clamp(armament_strength, 0.0, 2.0);
	float obs_w = clamp(observation_strength, 0.0, 2.0);

	float eff_rim_pow = max(rim_power - stage_norm * 0.45 - evo_factor * 0.35, 1.1);
	float fresnel = pow(max(1.0 - ndotv, 0.0001), eff_rim_pow);

	// UV-seam-free 3D procedural lightning veins driven by stage & sequence rank.
	float t_anim = TIME * max(pulse_speed, 0.0);
	float ridge_a = abs(sin(v_local_pos.y * 28.0 + sin(v_local_pos.x * 22.0 + t_anim * 1.9) * 1.6 + cos(v_local_pos.z * 19.0 - t_anim * 1.3) * 1.2));
	float ridge_b = abs(cos(v_local_pos.x * 31.0 - cos(v_local_pos.z * 25.0 + t_anim * 2.3) * 1.5 + sin(v_local_pos.y * 17.0) * 1.1));
	float vein_raw = clamp(1.0 - min(ridge_a, ridge_b), 0.0, 1.0);
	float vein_exp = mix(11.0, 6.2, clamp(stage_norm * 0.65 + evo_factor * 0.35, 0.0, 1.0));
	float vein_mask = pow(max(vein_raw, 0.0001), vein_exp);

	float arc_wave = 0.5 + 0.5 * sin(v_local_pos.y * 14.0 - t_anim * 3.4 + v_local_pos.x * 8.0);
	float vein_pulse = 0.78 + 0.22 * sin(t_anim * 2.1 + v_local_pos.y * 4.0);

	// Preserve non-zero albedo floor (#12141A) while keeping metallic obsidian contrast crisp.
	vec3 obsidian_base = max(base_obsidian_color.rgb, vec3(0.006));
	vec3 obs_tint = mix(observation_color.rgb, observation_secondary_color.rgb, 0.5 + 0.5 * sin(t_anim * 1.7 + v_local_pos.y * 6.0));
	float arm_blend = clamp(arm_w, 0.0, 1.0);

	ALBEDO = mix(obs_tint * 0.35 + obsidian_base * 0.65, obsidian_base, arm_blend);
	METALLIC = mix(0.35, mix(0.84, 0.95, stage_norm), arm_blend);
	ROUGHNESS = mix(0.38, mix(0.28, 0.16, stage_norm), arm_blend);
	SPECULAR = 0.68;

	vec3 arm_rim = rim_color.rgb * fresnel * (0.65 + stage_norm * 0.65 + evo_factor * 0.45);
	vec3 active_vein_col = mix(rim_color.rgb, vein_color.rgb, clamp(stage_norm * 0.75 + evo_factor * 0.5, 0.0, 1.0));
	vec3 arm_veins = active_vein_col * vein_mask * (0.90 + stage_norm * 1.10 + evo_factor * 0.80) * (0.75 + 0.45 * arc_wave);
	vec3 arm_emissive = (arm_rim + arm_veins) * emission_energy * arm_w * vein_pulse;

	float obs_pulse = 0.68 + 0.32 * sin(t_anim * 2.4 + v_local_pos.y * 5.5);
	float obs_fresnel = pow(max(1.0 - ndotv, 0.0001), 2.1);
	vec3 obs_emissive = obs_tint * (obs_fresnel * 1.15 + vein_mask * 0.45) * emission_energy * obs_w * obs_pulse;

	EMISSION = arm_emissive + obs_emissive;
}
