shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform vec4 deep_color : source_color = vec4(0.025, 0.145, 0.285, 0.96);
uniform vec4 shallow_color : source_color = vec4(0.065, 0.310, 0.435, 0.90);
uniform vec4 foam_color : source_color = vec4(0.84, 0.92, 0.96, 1.0);
uniform vec4 sky_reflect_color : source_color = vec4(0.24, 0.46, 0.68, 1.0);

uniform float wave_time_scale : hint_range(0.0, 4.0) = 1.0;
uniform float wave_amplitude : hint_range(0.0, 2.0) = 0.38;
uniform float ripple_scale : hint_range(0.01, 0.5) = 0.065;
uniform float normal_strength : hint_range(0.0, 2.0) = 0.48;
uniform float fresnel_power : hint_range(1.0, 8.0) = 4.5;
uniform float foam_threshold : hint_range(0.0, 1.0) = 0.68;
uniform float is_river : hint_range(0.0, 1.0) = 0.0;
uniform float coast_radius_approx : hint_range(80.0, 3000.0) = 140.0;
uniform vec4 horizon_haze_color : source_color = vec4(0.26, 0.44, 0.62, 1.0);

varying vec3 v_world_pos;
varying float v_wave_crest;
varying vec4 v_vert_color;

float hash21_w(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 34.53);
	return fract(p.x * p.y);
}

float value_noise_w(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21_w(i);
	float b = hash21_w(i + vec2(1.0, 0.0));
	float c = hash21_w(i + vec2(0.0, 1.0));
	float d = hash21_w(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

vec2 rotate_uv_w(vec2 uv, float cos_a, float sin_a) {
	return vec2(uv.x * cos_a - uv.y * sin_a, uv.x * sin_a + uv.y * cos_a);
}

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

	float cam_dist = length(v_world_pos - CAMERA_POSITION_WORLD);
	// Distance attenuation eliminates sub-pixel normal & foam moire in high overview shots.
	float detail_fade = 1.0 - smoothstep(140.0, 720.0, cam_dist);
	float macro_fade = 1.0 - smoothstep(450.0, 2200.0, cam_dist);

	float t = TIME * wave_time_scale;
	vec2 flow_dir = mix(vec2(0.026, 0.015), vec2(0.025, 0.095), is_river);
	// Non-orthogonal rotated UV octaves with non-harmonic scales break grid-aligned moire.
	vec2 wp = v_world_pos.xz;
	vec2 uv1 = rotate_uv_w(wp, 0.9205, 0.3907) * ripple_scale + flow_dir * t;
	vec2 uv2 = rotate_uv_w(wp, 0.7547, -0.6561) * (ripple_scale * 1.47) - vec2(flow_dir.y, -flow_dir.x) * t * 1.13;
	vec2 uv3 = rotate_uv_w(wp, 0.3907, 0.9205) * (ripple_scale * 2.19) + vec2(-flow_dir.x, flow_dir.y) * t * 0.79;
	vec2 uv_macro = rotate_uv_w(wp, 0.8480, -0.5299) * (ripple_scale * 0.19) + flow_dir * t * 0.35;

	vec3 nrm1 = texture(normal_tex, uv1).rgb;
	vec3 nrm2 = texture(normal_tex, uv2).rgb;
	vec3 nrm3 = texture(normal_tex, uv3).rgb;
	vec3 nrm_macro = texture(normal_tex, uv_macro).rgb;
	vec3 nrm_near = mix(mix(nrm1, nrm2, 0.48), nrm3, 0.28);
	vec3 nrm_blend = normalize(mix(nrm_macro, nrm_near, detail_fade) * 2.0 - 1.0);
	vec3 nrm_map = nrm_blend * 0.5 + 0.5;

	// Tight shoreline band around island coast (never floods the whole ocean to white)
	float radial = length(wp);
	float coast_band = 1.0 - smoothstep(0.0, 52.0, abs(radial - coast_radius_approx));
	float river_bank = clamp(v_vert_color.r, 0.0, 1.0);
	float shallow_mask = mix(coast_band, river_bank * 0.65, is_river);

	vec3 water_col = mix(deep_color.rgb, shallow_color.rgb, clamp(shallow_mask * 0.78 + v_wave_crest * 0.18 * macro_fade, 0.0, 1.0));
	// Gentle broad swell modulation gives authentic deep-ocean depth without blowing out to white.
	float macro_swell = value_noise_w(wp * 0.0085 + vec2(t * 0.04, -t * 0.03));
	water_col *= mix(0.86, 1.12, macro_swell);
	// Clamp sky reflection so bright clouds/horizon never wash out the deep azure-teal ocean.
	vec3 capped_refl = min(sky_reflect_color.rgb, vec3(0.42, 0.62, 0.80));
	water_col = mix(water_col, capped_refl, clamp(fresnel * 0.34, 0.0, 0.38));

	// Rotated multi-octave value noise for subtle crest & shoreline foam accents.
	float fn1 = value_noise_w(rotate_uv_w(wp, 0.866, 0.5) * 0.14 + vec2(t * 0.28, -t * 0.19));
	float fn2 = value_noise_w(rotate_uv_w(wp, -0.5, 0.866) * 0.31 - vec2(t * 0.22, t * 0.33));
	float foam_noise = mix(fn1, fn2, 0.42);
	float crest_foam = smoothstep(max(foam_threshold, 0.65), 1.0, v_wave_crest * 0.78 + foam_noise * 0.30) * (1.0 - is_river * 0.5) * detail_fade * 0.55;
	float bank_foam = smoothstep(0.66, 0.96, river_bank + foam_noise * 0.20) * is_river * 0.55;
	float shore_ring = smoothstep(0.76, 0.98, coast_band * (0.72 + 0.32 * foam_noise)) * (1.0 - is_river) * mix(0.25, 0.75, detail_fade);
	float foam_mask = clamp(max(crest_foam, max(bank_foam, shore_ring)), 0.0, 0.72);

	vec3 final_col = mix(water_col, foam_color.rgb, foam_mask * 0.58);
	// Soft horizon haze blend for large open ocean vistas (skipped on inland rivers).
	float horizon_blend = smoothstep(1050.0, 2950.0, cam_dist) * (1.0 - is_river) * 0.34;
	final_col = mix(final_col, horizon_haze_color.rgb, horizon_blend);

	float base_alpha = mix(deep_color.a, shallow_color.a, shallow_mask);
	if (is_river > 0.5) {
		base_alpha = clamp(v_vert_color.a, 0.0, 0.88);
	}
	float final_alpha = clamp(max(base_alpha, foam_mask * 0.78), 0.0, 0.96);

	ALBEDO = max(final_col, vec3(0.025, 0.085, 0.165));
	ROUGHNESS = mix(mix(0.26, 0.16, detail_fade), 0.48, foam_mask);
	METALLIC = mix(0.08, 0.0, foam_mask);
	SPECULAR = 0.45;
	NORMAL_MAP = nrm_map;
	NORMAL_MAP_DEPTH = normal_strength * mix(0.10, 1.0, detail_fade * 0.75 + macro_fade * 0.25);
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
	vec3 water_ramp = mix(vec3(0.18, 0.28, 0.48) * 0.28, vec3(0.54, 0.72, 0.86) * 0.56, band1);
	water_ramp = mix(water_ramp, vec3(0.68, 0.82, 0.92), band2);
	DIFFUSE_LIGHT += water_ramp * LIGHT_COLOR * INV_PI;

	// Crisp subtle anime water sparkle glints (never washing out the ocean plane)
	float glint = smoothstep(0.955, 0.985, ndoth) * atten_band;
	float broad = smoothstep(0.84, 0.92, ndoth) * atten_band * 0.10;
	SPECULAR_LIGHT += vec3(glint * 0.42 + broad) * LIGHT_COLOR * INV_PI;
}
