shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back;

// Unified Anime / Stylized Cel Shader for Characters, Creatures, Weapons & Environment.
// Designed for 100% parity between Forward+ and GL Compatibility (opengl3), with zero
// reliance on screen-space depth/normal buffers.

uniform vec4 albedo_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float use_albedo_tex : hint_range(0.0, 1.0) = 0.0;

uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform float use_normal_tex : hint_range(0.0, 1.0) = 0.0;
uniform float normal_strength : hint_range(0.0, 2.0) = 0.35;

uniform sampler2D orm_tex : filter_linear_mipmap, repeat_enable;
uniform float use_orm_tex : hint_range(0.0, 1.0) = 0.0;

uniform sampler2D emission_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float use_emission_tex : hint_range(0.0, 1.0) = 0.0;

uniform float roughness : hint_range(0.04, 1.0) = 0.55;
uniform float metallic : hint_range(0.0, 1.0) = 0.0;
uniform float specular_amount : hint_range(0.0, 1.0) = 0.45;
uniform float ao_strength : hint_range(0.0, 1.0) = 0.35;

// Cel / Toon Ramp Controls (2-3 bands + colored shadows)
uniform float shadow_threshold : hint_range(-0.6, 0.6) = 0.06;
uniform float midtone_threshold : hint_range(-0.3, 0.9) = 0.42;
uniform float shadow_softness : hint_range(0.01, 0.35) = 0.055;
uniform vec4 shadow_tint : source_color = vec4(0.56, 0.58, 0.78, 1.0);
uniform vec4 midtone_tint : source_color = vec4(0.84, 0.86, 0.94, 1.0);
uniform float shadow_brightness : hint_range(0.02, 0.9) = 0.09;
uniform float midtone_brightness : hint_range(0.05, 1.0) = 0.28;
uniform float lit_brightness : hint_range(0.2, 1.2) = 0.48;

// Warm SSS / Terminator Glow (Genshin-style coral/peach edge on skin & foliage)
uniform float terminator_warmth : hint_range(0.0, 1.0) = 0.0;
uniform vec4 terminator_color : source_color = vec4(0.96, 0.42, 0.32, 1.0);

// Stylized Rim Light
uniform float rim_strength : hint_range(0.0, 2.0) = 0.45;
uniform float rim_threshold : hint_range(0.1, 0.95) = 0.62;
uniform float rim_softness : hint_range(0.01, 0.45) = 0.12;
uniform vec4 rim_color : source_color = vec4(0.95, 0.96, 1.0, 1.0);

// Hair Angel-Ring Anisotropic Specular
uniform float hair_specular_strength : hint_range(0.0, 2.0) = 0.0;
uniform float hair_specular_width : hint_range(0.02, 0.45) = 0.14;
uniform vec4 hair_specular_color : source_color = vec4(1.0, 0.96, 0.92, 1.0);

// Stylized Metal Cel Reflection & Specular
uniform float metal_highlight_strength : hint_range(0.0, 2.0) = 0.0;
uniform float specular_cel_size : hint_range(0.02, 0.6) = 0.18;
uniform vec4 sky_reflect_tint : source_color = vec4(0.72, 0.84, 1.0, 1.0);
uniform vec4 ground_reflect_tint : source_color = vec4(0.24, 0.26, 0.34, 1.0);

// SDF-ish / Smoothed Face-Normal Shading (prevents harsh polygon nose/cheek shadows)
uniform float face_shading_strength : hint_range(0.0, 1.0) = 0.0;

// Foliage Subsurface Backlight & Optional Wind Sway
uniform float foliage_translucency : hint_range(0.0, 1.5) = 0.0;
uniform float wind_sway_strength : hint_range(0.0, 0.25) = 0.0;

// Unifying PBR Detail Dampening, Procedural Micro-Grain & Eyes/Emissive
uniform float detail_smoothing : hint_range(0.0, 1.0) = 0.28;
uniform float micro_detail_strength : hint_range(0.0, 0.5) = 0.0;
uniform float unshaded_boost : hint_range(0.0, 1.0) = 0.0;
uniform vec4 emission_color : source_color = vec4(0.0, 0.0, 0.0, 1.0);
uniform float emission_energy : hint_range(0.0, 2.5) = 0.0;

// UV Transform Support (matches StandardMaterial3D uv1_scale / offset)
uniform vec2 uv_scale = vec2(1.0, 1.0);
uniform vec2 uv_offset = vec2(0.0, 0.0);

varying vec2 v_uv;
varying vec3 v_local_pos;
varying vec3 v_world_pos;
varying vec3 v_view_up;

float hash31_toon(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float micro_noise3(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	vec3 u = f * f * (3.0 - 2.0 * f);
	float n000 = hash31_toon(i);
	float n100 = hash31_toon(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash31_toon(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash31_toon(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash31_toon(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash31_toon(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash31_toon(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash31_toon(i + vec3(1.0, 1.0, 1.0));
	return mix(mix(mix(n000, n100, u.x), mix(n010, n110, u.x), u.y),
	           mix(mix(n001, n101, u.x), mix(n011, n111, u.x), u.y), u.z);
}

void vertex() {
	v_uv = UV * uv_scale + uv_offset;
	v_local_pos = VERTEX;
	vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_pos = world_pos;
	v_view_up = normalize((MODELVIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);

	if (wind_sway_strength > 0.001) {
		float h_mask = clamp(VERTEX.y * 0.35, 0.0, 1.0);
		float phase = TIME * 2.1 + world_pos.x * 0.75 + world_pos.z * 0.65;
		VERTEX.x += sin(phase) * wind_sway_strength * h_mask;
		VERTEX.z += cos(phase * 0.85) * wind_sway_strength * 0.7 * h_mask;
	}
}

void fragment() {
	vec3 base_col = albedo_color.rgb;
	float base_alpha = albedo_color.a;
	if (use_albedo_tex > 0.5) {
		vec4 tex_col = texture(albedo_tex, v_uv);
		// Softly harmonize micro-noise without lifting darks (preserves dark hair, eyes, and melanin skin).
		float tex_lum = dot(tex_col.rgb, vec3(0.2126, 0.7152, 0.0722));
		vec3 smoothed_tex = mix(tex_col.rgb, mix(vec3(tex_lum), tex_col.rgb, 1.06), detail_smoothing * 0.35);
		base_col *= smoothed_tex;
		base_alpha *= tex_col.a;
	}

	float eff_rough = roughness;
	if (micro_detail_strength > 0.001) {
		float cam_d = length(v_world_pos - CAMERA_POSITION_WORLD);
		float m_fade = 1.0 - smoothstep(16.0, 52.0, cam_d);
		if (m_fade > 0.005) {
			float g = (micro_noise3(v_world_pos * 5.2) - 0.5) * micro_detail_strength * m_fade;
			base_col *= (1.0 + g * 0.45);
			eff_rough = clamp(eff_rough - g * 0.35, 0.05, 1.0);
		}
	}

	// Enforce #12141A albedo floor in both sRGB (gl_compatibility) and linear (Forward+)
	vec3 floor_srgb = vec3(0.0706, 0.0784, 0.1020);
	vec3 floor_lin = vec3(0.00605, 0.00699, 0.01033);
	vec3 albedo_floor = OUTPUT_IS_SRGB ? floor_srgb : floor_lin;
	base_col = max(base_col, albedo_floor);

	float eff_metal = metallic;
	float eff_ao = 1.0;
	if (use_orm_tex > 0.5) {
		vec3 orm = texture(orm_tex, v_uv).rgb;
		eff_ao = mix(1.0, orm.r, ao_strength);
		eff_rough = clamp(mix(eff_rough, orm.g, 0.75), 0.05, 1.0);
		eff_metal = clamp(mix(metallic, orm.b, 0.75), 0.0, 1.0);
	}

	if (use_normal_tex > 0.5 && normal_strength > 0.005) {
		NORMAL_MAP = texture(normal_tex, v_uv).rgb;
		NORMAL_MAP_DEPTH = normal_strength * mix(1.0, 0.55, detail_smoothing);
	}

	ALBEDO = base_col;
	ROUGHNESS = eff_rough;
	METALLIC = eff_metal;
	SPECULAR = specular_amount;
	AO = eff_ao;
	AO_LIGHT_AFFECT = 0.25;

	vec3 em = base_col * unshaded_boost;
	if (emission_energy > 0.001) {
		vec3 em_col = emission_color.rgb;
		if (use_emission_tex > 0.5) {
			em_col *= texture(emission_tex, v_uv).rgb;
		}
		// Clamp HDR energy to prevent blown-out pure white portals/lamps
		em += em_col * min(emission_energy, 1.45);
	}
	EMISSION = em;
}

void light() {
	const float INV_PI = 0.31830989;
	vec3 n = normalize(NORMAL);
	vec3 l = normalize(LIGHT);
	vec3 v = normalize(VIEW);
	vec3 h = normalize(l + v);

	// SDF-ish face/hair-card normal smoothing: softens vertical/micro creases so anime faces & hair cards read clean
	if (face_shading_strength > 0.001) {
		vec3 smooth_n = normalize(vec3(n.x, n.y * 0.32, n.z));
		n = normalize(mix(n, smooth_n, face_shading_strength));
	}

	float ndotl = dot(n, l);
	float ndotv = clamp(dot(n, v), 0.0, 1.0);

	// Soften directional cast-shadow harshness on faces while preserving full shadows elsewhere
	float eff_atten = mix(ATTENUATION, max(ATTENUATION, 0.42), face_shading_strength * 0.7);
	float atten_band = smoothstep(0.14, 0.58, eff_atten);
	float lit_metric = min(ndotl, mix(ndotl, eff_atten * 2.0 - 1.0, 0.52));

	float soft = max(shadow_softness + face_shading_strength * 0.075, 0.015);
	float band1 = smoothstep(shadow_threshold - soft, shadow_threshold + soft, lit_metric) * mix(1.0, atten_band, 0.85);
	float mid_soft = max(soft * 1.45, 0.03);
	float band2 = smoothstep(midtone_threshold - mid_soft, midtone_threshold + mid_soft, lit_metric) * band1;

	// Warm sunlit key / cool indigo-slate shadow color shift
	vec3 cool_shadow = mix(shadow_tint.rgb, vec3(0.42, 0.49, 0.78), 0.22) * shadow_brightness;
	vec3 warm_lit = vec3(1.025, 1.00, 0.965) * lit_brightness;
	vec3 ramp = mix(cool_shadow, midtone_tint.rgb * midtone_brightness, band1);
	ramp = mix(ramp, warm_lit, band2);

	// Warm terminator glow along shadow edge (skin & leaves)
	if (terminator_warmth > 0.001) {
		float term_dist = abs(lit_metric - shadow_threshold);
		float term_band = exp(-pow(max(term_dist / max(soft * 2.6, 0.09), 0.0001), 2.0)) * terminator_warmth * atten_band;
		ramp += terminator_color.rgb * term_band * 0.24;
	}

	// Foliage backlit subsurface translucency
	if (foliage_translucency > 0.001) {
		float back = pow(clamp(dot(v, -l), 0.0, 1.0), 2.5);
		ramp += vec3(0.45, 0.65, 0.20) * back * foliage_translucency * (0.35 + 0.45 * eff_atten);
	}

	DIFFUSE_LIGHT += ramp * LIGHT_COLOR * INV_PI;

	// Stylized Specular & Rim Light
	vec3 spec_acc = vec3(0.0);

	// 1. Fresnel Rim Light (masked toward lit side + crisp cel edge)
	if (rim_strength > 0.001) {
		float fresnel = 1.0 - ndotv;
		float rim_mask = smoothstep(rim_threshold - rim_softness, rim_threshold + rim_softness, fresnel);
		float sun_side = smoothstep(-0.25, 0.55, ndotl);
		vec3 rim_col = mix(ALBEDO * 0.55 + vec3(0.45), rim_color.rgb, 0.65);
		spec_acc += rim_col * rim_mask * rim_strength * 0.42 * (0.28 + 0.72 * sun_side) * (0.35 + 0.65 * eff_atten);
	}

	// 2. Hair Angel-Ring Anisotropic Highlight (albedo-modulated soft luster — never harsh white bands on dark hair cards)
	if (hair_specular_strength > 0.001) {
		float strand_wave = sin(v_uv.x * 26.0 + v_local_pos.x * 18.0) * 0.14;
		vec3 hair_dir = normalize(v_view_up - n * dot(n, v_view_up) + vec3(0.0001, 0.0001, 0.0001));
		vec3 shifted_b = normalize(hair_dir + n * (strand_wave - 0.16));
		float bdot_h = dot(shifted_b, h);
		float sin_th = sqrt(max(1.0 - bdot_h * bdot_h, 0.0001));
		float w_outer = clamp(hair_specular_width * 0.24, 0.015, 0.085);
		float ring_main = smoothstep(1.0 - w_outer * 1.35, 1.0 - w_outer * 0.22, sin_th);
		float hair_lum = clamp(dot(ALBEDO, vec3(0.2126, 0.7152, 0.0722)), 0.0, 1.0);
		vec3 tinted_sheen = mix(ALBEDO * 1.6 + vec3(0.08, 0.09, 0.14), hair_specular_color.rgb, clamp(hair_lum * 1.35, 0.14, 0.86));
		float hair_vis = smoothstep(0.08, 0.50, ndotl) * (0.25 + 0.75 * atten_band);
		spec_acc += tinted_sheen * (ring_main * 0.34) * hair_specular_strength * hair_vis;
	}

	// 3. Stylized Metal Stepped Specular & Horizon Reflection
	if (metal_highlight_strength > 0.001 || METALLIC > 0.30) {
		float m_str = max(metal_highlight_strength, METALLIC);
		float ndoth = max(dot(n, h), 0.0);
		float cel_size = clamp(specular_cel_size * 0.35, 0.015, 0.09);
		float cel_spec = smoothstep(1.0 - cel_size, 1.0 - cel_size * 0.45, ndoth) * atten_band;
		vec3 refl = reflect(-v, n);
		float sky_band = smoothstep(-0.08, 0.18, refl.y);
		float horizon_flash = exp(-pow(abs(refl.y * 5.0), 2.0)) * 0.22;
		vec3 refl_col = mix(ground_reflect_tint.rgb, sky_reflect_tint.rgb, sky_band) + sky_reflect_tint.rgb * horizon_flash;
		spec_acc += (ALBEDO * 0.65 + vec3(0.35)) * (cel_spec * 0.36 + refl_col * 0.12 * (1.0 - ROUGHNESS * 0.65)) * m_str;
	} else if (SPECULAR_AMOUNT > 0.18 && ROUGHNESS < 0.44 && hair_specular_strength <= 0.001) {
		// Subtle tight cel catchlight only on truly glossy non-metals (chitin/leather/crystal)
		float ndoth = max(dot(n, h), 0.0);
		float spec_thresh = mix(0.985, 0.945, 1.0 - ROUGHNESS);
		float cel_s = smoothstep(spec_thresh, spec_thresh + 0.018, ndoth) * atten_band;
		spec_acc += vec3(cel_s * (1.0 - ROUGHNESS) * SPECULAR_AMOUNT * 0.24);
	}

	SPECULAR_LIGHT += spec_acc * LIGHT_COLOR * INV_PI;
}
