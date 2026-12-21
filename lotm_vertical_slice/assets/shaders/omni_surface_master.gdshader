shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, diffuse_burley, specular_schlick_ggx;

// Unified Omni-Surface Solid & Organic Master Shader (GL Compatibility & Forward+ Safe).
// Handles Terrain, Voxels, Forests, Architecture, Engines, Characters, Creatures, and Dissolve/Rune VFX
// through reusable presets in res://scripts/rendering/omni_surface_library.gd.
// Note: Dynamic state uniforms use standard `uniform` properties for broad OpenGL Compatibility support.

// --- 1. COORDINATE SPACE & HYBRID VOXEL/TEXEL CONTROLS ---
group_uniforms Space_And_Style;
// true = Seamless World Triplanar (Terrain, Voxels, Houses); false = UV + Rig-Locked Local (Characters, Animals, Foliage)
uniform bool use_world_triplanar = false;
uniform float triplanar_sharpness : hint_range(1.0, 16.0) = 6.0;
uniform float uv_or_world_scale : hint_range(0.05, 40.0) = 1.0;
// 0.0 = Smooth Photorealistic PBR; 16.0-64.0 = Crisp Voxel/Pixel-Snapped Hybrid PBR
uniform float texel_grid_density : hint_range(0.0, 128.0) = 0.0;
uniform bool use_alpha_cutout = false;
uniform float alpha_cutout_threshold : hint_range(0.01, 0.99) = 0.5;

// --- 2. CORE PBR & MICRO-DETAIL CHANNELS ---
group_uniforms Base_PBR;
uniform vec4 primary_albedo : source_color = vec4(0.45, 0.42, 0.38, 1.0);
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
// ORM+ Packing: R = Ambient Occlusion, G = Roughness Multiplier, B = Metallic (or Subsurface Thickness on Organics)
uniform sampler2D orm_tex : filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D micro_normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float micro_uv_multiplier : hint_range(1.0, 50.0) = 8.0;
uniform float normal_depth : hint_range(0.0, 3.0) = 1.0;
uniform float micro_normal_depth : hint_range(0.0, 2.0) = 0.45;
uniform float base_roughness : hint_range(0.03, 1.0) = 0.65;
uniform float metallic_base : hint_range(0.0, 1.0) = 0.0;
uniform float ao_light_affect : hint_range(0.0, 1.0) = 0.7;

// --- 3. BIOLOGICAL, FABRIC & METALLIC SPECIALIZATION ---
group_uniforms Organic_And_Optical;
uniform bool enable_countershading = false;
uniform vec4 zone_or_belly_tint : source_color = vec4(0.62, 0.50, 0.42, 1.0);
uniform vec4 subsurface_tint : source_color = vec4(0.75, 0.18, 0.08, 1.0);
uniform float subsurface_weight : hint_range(0.0, 1.0) = 0.0;
uniform float rim_fuzz_strength : hint_range(0.0, 1.0) = 0.0;
uniform float rim_fuzz_tint : hint_range(0.0, 1.0) = 0.6;
uniform float anisotropy_strength : hint_range(0.0, 1.0) = 0.0;
uniform float clearcoat_base : hint_range(0.0, 1.0) = 0.0;
uniform float clearcoat_roughness : hint_range(0.02, 1.0) = 0.08;
uniform float iridescence_strength : hint_range(0.0, 1.0) = 0.0;
uniform vec4 iridescence_tint : source_color = vec4(0.12, 0.65, 0.58, 1.0);

// --- 4. WORLD OVERLAY & MACRO ANTI-TILING (Moss, Snow, Rust, Oil, Soot) ---
group_uniforms Environmental_Overlay;
uniform sampler2D macro_noise_tex : filter_linear_mipmap, repeat_enable;
uniform float macro_noise_scale : hint_range(0.01, 4.0) = 0.15;
uniform bool enable_directional_overlay = false;
uniform vec4 overlay_color : source_color = vec4(0.18, 0.28, 0.12, 1.0);
uniform float overlay_roughness : hint_range(0.04, 1.0) = 0.88;
uniform float overlay_metallic : hint_range(0.0, 1.0) = 0.0;
uniform float overlay_up_bias : hint_range(-1.0, 1.0) = 0.42;
uniform float overlay_sharpness : hint_range(1.0, 16.0) = 5.0;

// --- 5. VERTEX LIFE (Foliage Wind Sway & Creature Idle Breathing) ---
group_uniforms Vertex_Motion;
uniform float wind_sway_strength : hint_range(0.0, 1.0) = 0.0;
uniform float wind_speed : hint_range(0.1, 8.0) = 1.8;
uniform float breathing_amplitude : hint_range(0.0, 0.08) = 0.0;
uniform float breathing_rate : hint_range(0.5, 6.0) = 2.2;

// --- 6. SUPERNATURAL VFX, HEAT & DYNAMIC STATES ---
group_uniforms Combat_VFX_And_Dynamic_State;
uniform vec4 edge_or_vein_emission : source_color = vec4(1.0, 0.38, 0.08, 1.0);
uniform float emission_hdr_energy : hint_range(0.0, 12.0) = 3.5;
uniform float dissolve_edge_width : hint_range(0.01, 0.25) = 0.06;
uniform float grime_height_limit : hint_range(0.1, 3.0) = 0.75;
uniform vec4 mud_or_grime_color : source_color = vec4(0.16, 0.13, 0.10, 1.0);

// Standard uniforms for Compatibility OpenGL safety (no per-instance array overflow on modest GPUs).
uniform float state_wetness : hint_range(0.0, 1.0) = 0.0;
uniform float state_mud_grime : hint_range(0.0, 1.0) = 0.0;
uniform float state_dissolve : hint_range(0.0, 1.0) = 0.0;
uniform float state_vein_glow : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying vec3 v_local_pos;
varying vec3 v_local_normal;

vec2 snap_coords(vec2 coords, float density) {
	return (density > 0.5) ? (floor(coords * density) + 0.5) / density : coords;
}

vec4 sample_triplanar(sampler2D tex, vec3 w_pos, vec3 weights, float scale, float snap_density) {
	vec2 uv_x = snap_coords(w_pos.zy * scale, snap_density);
	vec2 uv_y = snap_coords(w_pos.xz * scale, snap_density);
	vec2 uv_z = snap_coords(w_pos.xy * scale, snap_density);
	return texture(tex, uv_x) * weights.x + texture(tex, uv_y) * weights.y + texture(tex, uv_z) * weights.z;
}

void vertex() {
	v_local_pos = VERTEX;
	v_local_normal = normalize(NORMAL);
	vec3 w_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;

	if (wind_sway_strength > 0.001) {
		float anchor = clamp(1.0 - UV.y, 0.0, 1.0);
		float gust = sin(TIME * wind_speed + w_pos.x * 0.7 + w_pos.z * 0.5);
		float flutter = cos(TIME * wind_speed * 2.3 + w_pos.y * 1.9) * 0.35;
		VERTEX.xz += vec2(gust + flutter, gust * 0.6) * wind_sway_strength * anchor * 0.25;
	}

	if (breathing_amplitude > 0.0005) {
		float torso_mask = smoothstep(0.2, 0.9, v_local_pos.y) * (1.0 - smoothstep(1.2, 1.7, v_local_pos.y));
		VERTEX += NORMAL * (sin(TIME * breathing_rate) * 0.5 + 0.5) * breathing_amplitude * torso_mask;
	}

	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 tri_weights = pow(max(abs(v_world_normal), vec3(0.0001)), vec3(triplanar_sharpness));
	tri_weights /= max(tri_weights.x + tri_weights.y + tri_weights.z, 0.0001);

	vec2 base_uv = snap_coords(UV * uv_or_world_scale, texel_grid_density);
	vec2 macro_coords = use_world_triplanar
		? (v_world_pos.xz + v_world_pos.y * 0.35) * macro_noise_scale
		: (v_local_pos.xy + v_local_pos.z * 0.5) * macro_noise_scale;
	float macro_n = texture(macro_noise_tex, snap_coords(macro_coords, texel_grid_density)).r;

	if (state_dissolve > 0.001) {
		float dissolve_noise = mix(macro_n, texture(macro_noise_tex, macro_coords * 2.7).r, 0.45);
		if (dissolve_noise < state_dissolve) {
			discard;
		}
	}

	vec4 raw_albedo;
	vec3 raw_orm;
	vec3 base_n_map;
	vec3 micro_n_map;

	if (use_world_triplanar) {
		raw_albedo = sample_triplanar(albedo_tex, v_world_pos, tri_weights, uv_or_world_scale, texel_grid_density);
		raw_orm = sample_triplanar(orm_tex, v_world_pos, tri_weights, uv_or_world_scale, texel_grid_density).rgb;
		base_n_map = sample_triplanar(normal_tex, v_world_pos, tri_weights, uv_or_world_scale, texel_grid_density).rgb;
		micro_n_map = sample_triplanar(micro_normal_tex, v_world_pos, tri_weights, uv_or_world_scale * micro_uv_multiplier, texel_grid_density).rgb;
	} else {
		raw_albedo = texture(albedo_tex, base_uv);
		raw_orm = texture(orm_tex, base_uv).rgb;
		base_n_map = texture(normal_tex, base_uv).rgb;
		micro_n_map = texture(micro_normal_tex, snap_coords(base_uv * micro_uv_multiplier, texel_grid_density)).rgb;
	}

	if (use_alpha_cutout && raw_albedo.a < alpha_cutout_threshold) {
		discard;
	}

	vec3 albedo = raw_albedo.rgb * primary_albedo.rgb * mix(0.88, 1.12, macro_n);
	float roughness = clamp(base_roughness * mix(0.75, 1.25, raw_orm.g) * mix(0.9, 1.1, macro_n), 0.03, 1.0);
	float metallic = clamp(metallic_base * max(raw_orm.b, step(0.01, metallic_base)), 0.0, 1.0);
	float ao = raw_orm.r;

	if (enable_countershading) {
		float belly_mask = clamp(smoothstep(0.15, -0.65, v_local_normal.y), 0.0, 1.0) * 0.42;
		albedo = mix(albedo, zone_or_belly_tint.rgb, belly_mask);
	}

	if (iridescence_strength > 0.001) {
		float fresnel = pow(max(clamp(1.0 - dot(NORMAL, VIEW), 0.0, 1.0), 0.0001), 3.0);
		albedo = mix(albedo, iridescence_tint.rgb, fresnel * iridescence_strength);
		metallic = max(metallic, iridescence_strength * 0.30);
	}

	if (enable_directional_overlay) {
		vec3 ref_normal = use_world_triplanar ? v_world_normal : normalize((MODEL_MATRIX * vec4(v_local_normal, 0.0)).xyz);
		float dir_sign = overlay_up_bias >= 0.0 ? 1.0 : -1.0;
		float dir_dot = dot(ref_normal, vec3(0.0, dir_sign, 0.0));
		float raw_mask = dir_dot - abs(overlay_up_bias) + (macro_n - 0.5) * 0.55;
		float o_mask = clamp(smoothstep(0.0, 1.0 / max(overlay_sharpness, 0.001), raw_mask), 0.0, 1.0);

		albedo = mix(albedo, overlay_color.rgb * mix(0.82, 1.18, macro_n), o_mask);
		roughness = mix(roughness, overlay_roughness, o_mask);
		metallic = mix(metallic, overlay_metallic, o_mask);
	}

	if (state_mud_grime > 0.001) {
		float height_coord = use_world_triplanar ? v_world_pos.y : v_local_pos.y;
		float grime_grad = 1.0 - smoothstep(0.0, grime_height_limit, height_coord + (macro_n - 0.4) * 0.5);
		float mud_mask = clamp(grime_grad * state_mud_grime * 1.35, 0.0, 1.0);
		albedo = mix(albedo, mud_or_grime_color.rgb, mud_mask);
		roughness = mix(roughness, 0.90, mud_mask);
		metallic *= (1.0 - mud_mask);
	}

	if (state_wetness > 0.001) {
		float porosity = (1.0 - metallic) * smoothstep(0.2, 0.8, roughness);
		albedo *= mix(1.0, 0.68, state_wetness * porosity);
		roughness = mix(roughness, 0.10, state_wetness * 0.85);
	}

	vec3 n1 = base_n_map * 2.0 - 1.0;
	vec3 n2 = (micro_n_map * 2.0 - 1.0) * micro_normal_depth;
	vec3 blended_normal = normalize(vec3(n1.xy * normal_depth + n2.xy, max(n1.z, 0.001)));

	vec3 total_emission = vec3(0.0);
	if (state_dissolve > 0.001) {
		float d_val = mix(macro_n, texture(macro_noise_tex, macro_coords * 2.7).r, 0.45);
		float rim_band = 1.0 - smoothstep(state_dissolve, state_dissolve + dissolve_edge_width, d_val);
		total_emission += edge_or_vein_emission.rgb * rim_band * emission_hdr_energy;
	}
	if (state_vein_glow > 0.001) {
		float vein_mask = smoothstep(0.62, 0.88, (1.0 - ao) * 0.6 + macro_n * 0.65);
		float pulse = 0.75 + 0.25 * sin(TIME * 3.2);
		total_emission += edge_or_vein_emission.rgb * vein_mask * state_vein_glow * emission_hdr_energy * pulse;
	}

	ALBEDO = albedo;
	ROUGHNESS = roughness;
	METALLIC = metallic;
	AO = ao;
	AO_LIGHT_AFFECT = ao_light_affect;
	NORMAL_MAP = blended_normal * 0.5 + 0.5;
	NORMAL_MAP_DEPTH = 1.0;
	EMISSION = total_emission;

	BACKLIGHT = subsurface_tint.rgb * (subsurface_weight * max(raw_orm.b, 0.35));
	RIM = rim_fuzz_strength;
	RIM_TINT = rim_fuzz_tint;
	ANISOTROPY = anisotropy_strength;
	CLEARCOAT = max(clearcoat_base, state_wetness * 0.75);
	CLEARCOAT_ROUGHNESS = clearcoat_roughness;
}
