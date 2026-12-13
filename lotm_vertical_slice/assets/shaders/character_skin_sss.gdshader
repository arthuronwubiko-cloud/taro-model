shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform vec4 albedo_color : source_color = vec4(0.38, 0.24, 0.16, 1.0);
uniform float roughness : hint_range(0.35, 0.85) = 0.54;
uniform float sss_strength : hint_range(0.0, 1.0) = 0.20;
uniform vec4 sss_tint : source_color = vec4(0.545, 0.149, 0.208, 1.0);
uniform float rim_strength : hint_range(0.0, 1.5) = 0.36;
uniform float rim_power : hint_range(1.0, 8.0) = 3.2;
uniform vec4 rim_tint : source_color = vec4(0.92, 0.76, 0.58, 1.0);
uniform float sequence_glow_strength : hint_range(0.0, 3.0) = 0.0;
uniform vec4 sequence_glow_color : source_color = vec4(0.62, 0.40, 0.98, 1.0);

varying vec3 v_local_pos;
varying vec3 v_local_normal;

void vertex() {
	v_local_pos = VERTEX;
	v_local_normal = NORMAL;
}

void fragment() {
	// Subtle 3D procedural melanin/pore micro-variation (UV-seam-free across Sphere/Box/ArrayMesh).
	float micro_a = sin(v_local_pos.x * 48.0 + cos(v_local_pos.y * 41.0) * 1.3);
	float micro_b = cos(v_local_pos.z * 44.0 - sin(v_local_pos.y * 37.0) * 1.1);
	float micro = (micro_a * micro_b) * 0.018;

	vec3 base_col = albedo_color.rgb * (1.0 + micro);
	// Preserve hue across all 14 melanin tones while honoring #12141A luminance floor.
	float luma = dot(base_col, vec3(0.2126, 0.7152, 0.0722));
	if (luma > 0.0001 && luma < 0.078) {
		base_col *= (0.078 / luma);
		luma = 0.078;
	} else if (luma <= 0.0001) {
		base_col = vec3(0.0706, 0.0784, 0.1020);
		luma = 0.078;
	}

	ALBEDO = base_col;
	ROUGHNESS = clamp(roughness, 0.42, 0.64);
	METALLIC = 0.0;
	SPECULAR = 0.44;

	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float fresnel = pow(1.0 - ndotv, rim_power);
	vec3 rim_emissive = rim_tint.rgb * fresnel * rim_strength * 0.16 * (0.45 + 0.55 * clamp(luma, 0.0, 1.0));

	vec3 rune_emissive = vec3(0.0);
	if (sequence_glow_strength > 0.001) {
		float vein_a = abs(sin(v_local_pos.x * 26.0 + sin(v_local_pos.y * 19.0) * 1.4));
		float vein_b = abs(cos(v_local_pos.y * 22.0 + sin(v_local_pos.z * 24.0) * 1.2));
		float vein_net = pow(clamp(1.0 - min(vein_a, vein_b), 0.0, 1.0), 8.0);
		float pulse = 0.78 + 0.22 * sin(TIME * 2.8 + v_local_pos.y * 5.0);
		rune_emissive = sequence_glow_color.rgb * (vein_net * 1.35 + fresnel * 0.45) * sequence_glow_strength * pulse;
	}

	EMISSION = rim_emissive + rune_emissive;
}

void light() {
	vec3 n = normalize(NORMAL);
	vec3 l = normalize(LIGHT);
	vec3 v = normalize(VIEW);
	vec3 h = normalize(l + v);

	float ndotl = dot(n, l);
	float diff = max(ndotl, 0.0);

	// Warm hemoglobin wrap-lighting SSS across shadow terminator (GL Compatibility & Forward+ safe).
	float wrap_width = mix(0.20, 0.58, clamp(sss_strength, 0.0, 1.0));
	float wrap_diff = clamp((ndotl + wrap_width) / (1.0 + wrap_width), 0.0, 1.0);
	float terminator = pow(clamp(1.0 - abs(ndotl - 0.10), 0.0, 1.0), 2.4) * 0.35;
	float scatter_zone = max(wrap_diff - diff, 0.0) + terminator;
	float shadow_wrap = mix(ATTENUATION, 1.0, 0.24 * clamp(sss_strength, 0.0, 1.0));

	// Scale warm scatter tint gently so deep melanin keeps rich umber warmth without chalkiness.
	vec3 scatter_tint = mix(vec3(1.0), sss_tint.rgb * 2.35, clamp(sss_strength * 1.15, 0.0, 1.0));
	DIFFUSE_LIGHT += (vec3(diff * ATTENUATION) + scatter_tint * (scatter_zone * sss_strength * 0.85 * shadow_wrap)) * LIGHT_COLOR;

	// Dual-lobe stylized skin specular + directional rim separation.
	float ndoth = max(dot(n, h), 0.0);
	float rough_main = clamp(ROUGHNESS, 0.35, 0.85);
	float rough_micro = clamp(rough_main * 0.55, 0.20, 0.45);
	float exp_main = mix(18.0, 64.0, 1.0 - rough_main);
	float exp_micro = mix(48.0, 140.0, 1.0 - rough_micro);
	float spec_main = pow(ndoth, exp_main) * (0.14 * (1.0 - rough_main * 0.5));
	float spec_micro = pow(ndoth, exp_micro) * 0.10;
	float fresnel_spec = pow(1.0 - max(dot(n, v), 0.0), 4.0) * 0.20;
	float rim_light = pow(1.0 - max(dot(n, v), 0.0), rim_power) * clamp(ndotl * 0.5 + 0.5, 0.0, 1.0);

	SPECULAR_LIGHT += LIGHT_COLOR * (ATTENUATION * (spec_main + spec_micro + fresnel_spec * diff) * SPECULAR + rim_tint.rgb * rim_light * rim_strength * 0.16);
}
