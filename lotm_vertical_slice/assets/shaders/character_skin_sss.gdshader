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

varying vec3 v_char_pos;
varying vec3 v_local_normal;

float hash31(vec3 p) {
	p = fract(p * 0.1031);
	p += dot(p, p.yzx + 33.33);
	return fract((p.x + p.y) * p.z);
}

float noise3d(vec3 p) {
	vec3 i = floor(p);
	vec3 f = fract(p);
	vec3 u = f * f * (3.0 - 2.0 * f);
	float n000 = hash31(i + vec3(0.0, 0.0, 0.0));
	float n100 = hash31(i + vec3(1.0, 0.0, 0.0));
	float n010 = hash31(i + vec3(0.0, 1.0, 0.0));
	float n110 = hash31(i + vec3(1.0, 1.0, 0.0));
	float n001 = hash31(i + vec3(0.0, 0.0, 1.0));
	float n101 = hash31(i + vec3(1.0, 0.0, 1.0));
	float n011 = hash31(i + vec3(0.0, 1.0, 1.0));
	float n111 = hash31(i + vec3(1.0, 1.0, 1.0));
	float nx00 = mix(n000, n100, u.x);
	float nx10 = mix(n010, n110, u.x);
	float nx01 = mix(n001, n101, u.x);
	float nx11 = mix(n011, n111, u.x);
	float nxy0 = mix(nx00, nx10, u.y);
	float nxy1 = mix(nx01, nx11, u.y);
	return mix(nxy0, nxy1, u.z);
}

void vertex() {
	// Strictly local/object-space rest coordinates so pores, roughness, and veins never swim.
	v_char_pos = VERTEX;
	v_local_normal = NORMAL;
}

void fragment() {
	// Smooth organic 3D noise for micro-pores and subtle melanin variation.
	float pore_coarse = noise3d(v_char_pos * 52.0);
	float pore_fine = noise3d(v_char_pos * 116.0 + vec3(13.7, 7.1, 19.3));
	float pore_n = pore_coarse * 0.62 + pore_fine * 0.38;
	float micro = (pore_n - 0.5) * 0.036;

	// Geometric cavity AO proxy from local normal and view grazing.
	vec3 ln = normalize(v_local_normal);
	float ndotv = clamp(dot(normalize(NORMAL), normalize(VIEW)), 0.0, 1.0);
	float cavity_ao = mix(0.84, 1.0, smoothstep(-0.40, 0.45, ln.y) * 0.65 + 0.35 * clamp(ndotv + 0.25, 0.0, 1.0));

	// #12141A floor (ALBEDO_FLOOR) is enforced in both GDScript and shader so dark melanin shades stay distinct.
	vec3 base_col = max(albedo_color.rgb * (1.0 + micro) * cavity_ao, vec3(0.0706, 0.0784, 0.1020));

	// T-zone vs cheek roughness modulation: subtle sebum sheen along nasal bridge/brow/chin center-line (-Z forward).
	float t_zone_mask = smoothstep(0.42, 0.90, -ln.z) * smoothstep(0.085, 0.0, abs(v_char_pos.x));
	float cheek_mask = smoothstep(0.03, 0.095, abs(v_char_pos.x)) * smoothstep(0.15, 0.75, -ln.z);
	float mod_rough = roughness - t_zone_mask * 0.075 + cheek_mask * 0.040 + (pore_n - 0.5) * 0.045;

	ALBEDO = base_col;
	ROUGHNESS = clamp(mod_rough, 0.38, 0.70);
	METALLIC = 0.0;
	SPECULAR = 0.44;
	AO = cavity_ao;

	float fresnel = pow(max(1.0 - ndotv, 0.0001), rim_power);

	vec3 rune_emissive = vec3(0.0);
	if (sequence_glow_strength > 0.001) {
		vec3 warp = vec3(
			noise3d(v_char_pos * 10.0 + vec3(1.7, 9.2, 3.1)),
			noise3d(v_char_pos * 10.0 + vec3(8.3, 2.8, 5.4)),
			noise3d(v_char_pos * 10.0 + vec3(4.1, 6.5, 7.9))
		);
		float vein_field = abs(noise3d(v_char_pos * 16.0 + warp * 1.85) - 0.5) * 2.0;
		float vein_net = pow(max(1.0 - vein_field, 0.0001), 7.5);
		float pulse = 0.78 + 0.22 * sin(TIME * 2.6 + warp.y * 6.2831);
		rune_emissive = sequence_glow_color.rgb * (vein_net * 1.35 + fresnel * 0.45) * sequence_glow_strength * pulse;
	}

	EMISSION = rune_emissive;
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
	float terminator = pow(max(clamp(1.0 - abs(ndotl - 0.10), 0.0, 1.0), 0.0001), 2.4) * 0.35;
	float scatter_zone = max(wrap_diff - diff, 0.0) + terminator;
	float shadow_wrap = mix(ATTENUATION, 1.0, 0.24 * clamp(sss_strength, 0.0, 1.0));

	// Scale warm scatter tint gently so deep melanin keeps rich umber warmth without chalkiness.
	vec3 scatter_tint = mix(vec3(1.0), sss_tint.rgb * 2.35, clamp(sss_strength * 1.15, 0.0, 1.0));
	DIFFUSE_LIGHT += (vec3(diff * ATTENUATION) + scatter_tint * (scatter_zone * sss_strength * 0.85 * shadow_wrap)) * LIGHT_COLOR;

	// Dual-lobe stylized skin specular + attenuated directional rim separation.
	float ndoth = max(dot(n, h), 0.0);
	float ndotv_l = max(dot(n, v), 0.0);
	float rough_main = clamp(ROUGHNESS, 0.35, 0.85);
	float rough_micro = clamp(rough_main * 0.55, 0.20, 0.45);
	float exp_main = mix(18.0, 64.0, 1.0 - rough_main);
	float exp_micro = mix(48.0, 140.0, 1.0 - rough_micro);
	float spec_main = pow(max(ndoth, 0.0001), exp_main) * (0.14 * (1.0 - rough_main * 0.5));
	float spec_micro = pow(max(ndoth, 0.0001), exp_micro) * 0.10;
	float fresnel_spec = pow(max(1.0 - ndotv_l, 0.0001), 4.0) * 0.20;
	float rim_light = pow(max(1.0 - ndotv_l, 0.0001), rim_power) * clamp(ndotl * 0.5 + 0.5, 0.0, 1.0);

	SPECULAR_LIGHT += LIGHT_COLOR * (ATTENUATION * (spec_main + spec_micro + fresnel_spec * diff) * (SPECULAR_AMOUNT * 0.5) + rim_tint.rgb * rim_light * rim_strength * 0.16 * (0.35 + 0.65 * ATTENUATION));
}
