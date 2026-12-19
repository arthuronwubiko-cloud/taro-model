shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec4 deep_color : source_color = vec4(0.03, 0.16, 0.28, 0.92);
uniform vec4 shallow_color : source_color = vec4(0.09, 0.40, 0.50, 0.84);
uniform vec4 foam_color : source_color = vec4(0.88, 0.94, 0.98, 1.0);
uniform vec4 sky_reflect_color : source_color = vec4(0.52, 0.72, 0.88, 1.0);

uniform float wave_time_scale : hint_range(0.0, 4.0) = 1.0;
uniform float wave_amplitude : hint_range(0.0, 2.0) = 0.38;
uniform float ripple_scale : hint_range(0.01, 0.5) = 0.065;
uniform float normal_strength : hint_range(0.0, 2.0) = 0.42;
uniform float fresnel_power : hint_range(1.0, 8.0) = 4.0;
uniform float foam_threshold : hint_range(0.0, 1.0) = 0.42;
uniform float is_river : hint_range(0.0, 1.0) = 0.0;
uniform float coast_radius_approx : hint_range(500.0, 3000.0) = 1750.0;

varying vec3 v_world_pos;
varying float v_wave_crest;
varying vec4 v_vert_color;

vec3 gerstner_wave(vec2 pos, vec2 dir, float steepness, float wavelength, float speed, float t, inout vec3 tangent, inout vec3 binormal) {
	float k = 6.2831853 / max(wavelength, 0.1);
	float c = sqrt(9.8 / k) * speed;
	vec2 d = normalize(dir);
	float f = k * (dot(d, pos) - c * t);
	float a = steepness / k;

	float cos_f = cos(f);
	float sin_f = sin(f);

	tangent += vec3(
		-d.x * d.x * (steepness * sin_f),
		d.x * (steepness * cos_f),
		-d.x * d.y * (steepness * sin_f)
	);
	binormal += vec3(
		-d.x * d.y * (steepness * sin_f),
		d.y * (steepness * cos_f),
		-d.y * d.y * (steepness * sin_f)
	);
	return vec3(d.x * (a * cos_f), a * sin_f, d.y * (a * cos_f));
}

void vertex() {
	vec3 world_base = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_vert_color = COLOR;

	float t = TIME * wave_time_scale;
	float amp = wave_amplitude * mix(1.0, 0.14, is_river);
	vec3 tangent = vec3(1.0, 0.0, 0.0);
	vec3 binormal = vec3(0.0, 0.0, 1.0);

	// Outer 6000m ocean plane has up to 62.5m quads (Nyquist >= 125m); river strips have 2.4m quads.
	float wl1 = mix(145.0, 22.0, is_river);
	float wl2 = mix(185.0, 15.0, is_river);
	float wl3 = mix(240.0, 9.5, is_river);
	float st1 = mix(0.015, 0.14, is_river) * amp;
	float st2 = mix(0.008, 0.10, is_river) * amp;
	float st3 = mix(0.004, 0.07, is_river) * amp;

	vec3 disp = vec3(0.0);
	disp += gerstner_wave(world_base.xz, vec2(0.86, 0.50), st1, wl1, 0.95, t, tangent, binormal);
	disp += gerstner_wave(world_base.xz, vec2(-0.55, 0.83), st2, wl2, 1.15, t, tangent, binormal);
	disp += gerstner_wave(world_base.xz, vec2(0.28, -0.96), st3, wl3, 1.35, t, tangent, binormal);

	VERTEX += disp;
	NORMAL = normalize(cross(binormal, tangent));
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_wave_crest = clamp(disp.y / max(amp * 0.65, 0.05), 0.0, 1.0);
}

void fragment() {
	vec3 n = normalize(NORMAL);
	vec3 v = normalize(VIEW);
	float ndotv = clamp(dot(n, v), 0.0, 1.0);
	float fresnel = pow(max(1.0 - ndotv, 0.0001), fresnel_power);

	float t = TIME * wave_time_scale;
	vec2 flow_dir = mix(vec2(0.032, 0.018), vec2(0.025, 0.095), is_river);
	vec2 uv1 = v_world_pos.xz * ripple_scale + flow_dir * t;
	vec2 uv2 = v_world_pos.xz * (ripple_scale * 1.65) - vec2(flow_dir.y, -flow_dir.x) * t * 1.25;
	vec2 uv3 = v_world_pos.xz * (ripple_scale * 2.40) + vec2(-flow_dir.x, flow_dir.y) * t * 0.85;

	vec3 nrm1 = texture(normal_tex, uv1).rgb;
	vec3 nrm2 = texture(normal_tex, uv2).rgb;
	vec3 nrm3 = texture(normal_tex, uv3).rgb;
	vec3 nrm_blend = normalize(mix(mix(nrm1, nrm2, 0.5), nrm3, 0.30) * 2.0 - 1.0);
	vec3 nrm_map = nrm_blend * 0.5 + 0.5;

	// Approximate shoreline & shallow depth factor in GL Compatibility mode
	float radial = length(v_world_pos.xz);
	float ocean_shore = 1.0 - smoothstep(coast_radius_approx - 180.0, coast_radius_approx + 120.0, radial);
	float river_bank = clamp(v_vert_color.r, 0.0, 1.0);
	float shallow_mask = mix(ocean_shore, river_bank, is_river);

	vec3 water_col = mix(deep_color.rgb, shallow_color.rgb, clamp(shallow_mask * 0.85 + v_wave_crest * 0.25, 0.0, 1.0));
	water_col = mix(water_col, sky_reflect_color.rgb, clamp(fresnel * 0.72, 0.0, 0.82));

	// Animated shoreline & crest foam
	float foam_noise = 0.5 + 0.5 * sin(v_world_pos.x * 0.65 + t * 2.4) * cos(v_world_pos.z * 0.65 - t * 1.9);
	float crest_foam = smoothstep(foam_threshold, 1.0, v_wave_crest * 0.85 + foam_noise * 0.35) * (1.0 - is_river * 0.5);
	float bank_foam = smoothstep(0.45, 0.92, river_bank + foam_noise * 0.22) * is_river;
	float shore_ring = smoothstep(0.65, 0.98, ocean_shore * (0.65 + 0.35 * foam_noise)) * (1.0 - is_river);
	float foam_mask = clamp(max(crest_foam, max(bank_foam, shore_ring)), 0.0, 1.0);

	vec3 final_col = mix(water_col, foam_color.rgb, foam_mask * 0.82);
	float base_alpha = mix(deep_color.a, shallow_color.a, shallow_mask);
	if (is_river > 0.5) {
		base_alpha = clamp(v_vert_color.a, 0.0, 0.90);
	}
	float final_alpha = clamp(max(base_alpha, foam_mask * 0.88), 0.0, 0.96);

	ALBEDO = max(final_col, vec3(0.0706, 0.0784, 0.1020));
	ROUGHNESS = mix(0.08, 0.42, foam_mask);
	METALLIC = mix(0.14, 0.0, foam_mask);
	SPECULAR = 0.78;
	NORMAL_MAP = nrm_map;
	NORMAL_MAP_DEPTH = normal_strength;
	ALPHA = final_alpha;
}

void light() {
	const float INV_PI = 0.31830989;
	vec3 n = normalize(NORMAL);
	vec3 l = normalize(LIGHT);
	vec3 v = normalize(VIEW);
	vec3 h = normalize(l + v);

	float ndotl = dot(n, l);
	float ndoth = max(dot(n, h), 0.0);
	float atten_band = smoothstep(0.15, 0.55, ATTENUATION);

	float band1 = smoothstep(-0.08, 0.14, ndotl) * atten_band;
	float band2 = smoothstep(0.32, 0.58, ndotl) * band1;
	vec3 water_ramp = mix(vec3(0.34, 0.44, 0.68) * 0.18, vec3(0.76, 0.88, 0.96) * 0.46, band1);
	water_ramp = mix(water_ramp, vec3(0.68), band2);
	DIFFUSE_LIGHT += water_ramp * LIGHT_COLOR * INV_PI;

	// Crisp anime water sparkle glints
	float glint = smoothstep(0.92, 0.965, ndoth) * atten_band;
	float broad = smoothstep(0.76, 0.86, ndoth) * atten_band * 0.16;
	SPECULAR_LIGHT += vec3(glint * 0.65 + broad) * LIGHT_COLOR * INV_PI;
}
