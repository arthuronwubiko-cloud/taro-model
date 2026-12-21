shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform sampler2D detail_albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D detail_normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D detail_orm_tex : filter_linear_mipmap, repeat_enable;

uniform sampler2D sand_albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D sand_normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D sand_orm_tex : filter_linear_mipmap, repeat_enable;

uniform sampler2D cliff_albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D cliff_normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D cliff_orm_tex : filter_linear_mipmap, repeat_enable;

uniform sampler2D snow_albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D snow_normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D snow_orm_tex : filter_linear_mipmap, repeat_enable;

uniform sampler2D macro_noise_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D macro_normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;

uniform vec4 biome_albedo : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float base_roughness : hint_range(0.05, 1.0) = 0.76;
uniform float base_metallic : hint_range(0.0, 1.0) = 0.0;
uniform float base_specular : hint_range(0.0, 1.0) = 0.48;
uniform float normal_strength : hint_range(0.0, 2.0) = 0.45;
uniform float detail_uv_scale : hint_range(0.02, 1.0) = 0.16;
uniform float cliff_uv_scale : hint_range(0.02, 1.0) = 0.14;
uniform float snow_uv_scale : hint_range(0.02, 1.0) = 0.15;

uniform float weather_wetness : hint_range(0.0, 1.0) = 0.0;
uniform float weather_snow_cover : hint_range(0.0, 1.0) = 0.0;
uniform float storm_darkening : hint_range(0.0, 0.8) = 0.0;
uniform vec3 albedo_floor = vec3(0.0706, 0.0784, 0.1020);
uniform float toon_strength : hint_range(0.0, 1.0) = 0.85;
uniform vec4 toon_shadow_tint : source_color = vec4(0.46, 0.54, 0.76, 1.0);
uniform vec4 toon_midtone_tint : source_color = vec4(0.84, 0.88, 0.94, 1.0);

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying vec4 v_vert_color;
varying vec4 v_biome_weights;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash21(i);
	float b = hash21(i + vec2(1.0, 0.0));
	float c = hash21(i + vec2(0.0, 1.0));
	float d = hash21(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

vec2 rotate_uv(vec2 uv, float cos_a, float sin_a) {
	return vec2(uv.x * cos_a - uv.y * sin_a, uv.x * sin_a + uv.y * cos_a);
}

vec3 sample_triplanar_color(sampler2D tex, vec3 wpos, vec3 wnorm, float scale) {
	vec3 w = pow(max(abs(wnorm), vec3(0.0001)), vec3(4.0));
	w /= (w.x + w.y + w.z + 0.0001);
	vec3 cx = texture(tex, wpos.zy * scale).rgb;
	vec3 cy = texture(tex, wpos.xz * scale).rgb;
	vec3 cz = texture(tex, wpos.xy * scale).rgb;
	return cx * w.x + cy * w.y + cz * w.z;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
	v_vert_color = COLOR;
	v_biome_weights = CUSTOM0;
}

void fragment() {
	vec3 wn = normalize(v_world_normal);

	vec4 bw = max(v_biome_weights, vec4(0.0));
	float bw_sum = bw.r + bw.g + bw.b + bw.a;
	bw = (bw_sum > 0.001) ? (bw / bw_sum) : vec4(1.0, 0.0, 0.0, 0.0);

	// Dual-octave rotated & stochastic UV tiling breakup to eliminate 7m repetition
	float cam_dist = length(v_world_pos - CAMERA_POSITION_WORLD);
	float detail_fade = 1.0 - smoothstep(55.0, 210.0, cam_dist);
	float micro_grain_fade = 1.0 - smoothstep(14.0, 48.0, cam_dist);

	vec2 uv_a = v_world_pos.xz * detail_uv_scale;
	vec2 uv_b = rotate_uv(v_world_pos.xz, 0.7986, 0.6018) * (detail_uv_scale * 0.63) + vec2(0.37, 0.71);
	float breakup = smoothstep(0.20, 0.80, value_noise(v_world_pos.xz * 0.065));

	vec3 grass_alb_hi = mix(texture(detail_albedo_tex, uv_a).rgb, texture(detail_albedo_tex, uv_b).rgb, breakup);
	vec3 grass_alb_lo = texture(detail_albedo_tex, v_world_pos.xz * (detail_uv_scale * 0.13)).rgb;
	vec3 grass_alb = mix(grass_alb_lo, grass_alb_hi, detail_fade);
	vec3 grass_nrm = mix(vec3(0.5, 0.5, 1.0), mix(texture(detail_normal_tex, uv_a).rgb, texture(detail_normal_tex, uv_b).rgb, breakup), detail_fade);
	vec3 grass_orm = mix(texture(detail_orm_tex, uv_a).rgb, texture(detail_orm_tex, uv_b).rgb, breakup);

	// Anti-aliased 3-scale stochastic sand blending + aerial distance fade eliminates sand-stripe moire!
	vec2 sand_uv_a = rotate_uv(v_world_pos.xz, 0.8829, -0.4695) * (detail_uv_scale * 0.72);
	vec2 sand_uv_b = rotate_uv(v_world_pos.xz, 0.4226, 0.9063) * (detail_uv_scale * 0.41) + vec2(0.53, 0.19);
	vec2 sand_uv_macro = rotate_uv(v_world_pos.xz, -0.6018, 0.7986) * (detail_uv_scale * 0.085) + vec2(0.17, 0.63);
	float sand_detail_fade = 1.0 - smoothstep(36.0, 135.0, cam_dist);
	float sand_stoch = smoothstep(0.18, 0.82, value_noise(rotate_uv(v_world_pos.xz, 0.65, -0.76) * 0.085));
	vec3 sand_alb_near = mix(texture(sand_albedo_tex, sand_uv_a).rgb, texture(sand_albedo_tex, sand_uv_b).rgb, sand_stoch);
	vec3 sand_alb_macro = mix(texture(sand_albedo_tex, sand_uv_macro).rgb, vec3(0.76, 0.67, 0.52), 0.38);
	vec3 sand_alb = mix(sand_alb_macro, sand_alb_near, sand_detail_fade);
	vec3 sand_nrm_raw = mix(texture(sand_normal_tex, sand_uv_a).rgb, texture(sand_normal_tex, sand_uv_b).rgb, sand_stoch);
	vec3 sand_nrm = mix(vec3(0.5, 0.5, 1.0), sand_nrm_raw, sand_detail_fade * 0.52);
	vec3 sand_orm = mix(vec3(0.92, 0.78, 0.0), mix(texture(sand_orm_tex, sand_uv_a).rgb, texture(sand_orm_tex, sand_uv_b).rgb, sand_stoch), sand_detail_fade);

	vec3 stone_alb_hi = mix(texture(cliff_albedo_tex, uv_a).rgb, texture(cliff_albedo_tex, uv_b).rgb, breakup);
	vec3 stone_alb = mix(texture(cliff_albedo_tex, v_world_pos.xz * (cliff_uv_scale * 0.17)).rgb, stone_alb_hi, detail_fade);
	vec3 stone_nrm = mix(vec3(0.5, 0.5, 1.0), mix(texture(cliff_normal_tex, uv_a).rgb, texture(cliff_normal_tex, uv_b).rgb, breakup), detail_fade);
	vec3 stone_orm = mix(texture(cliff_orm_tex, uv_a).rgb, texture(cliff_orm_tex, uv_b).rgb, breakup);

	vec2 snow_uv = v_world_pos.xz * snow_uv_scale;
	vec3 snow_alb = texture(snow_albedo_tex, snow_uv).rgb * vec3(0.78, 0.83, 0.88);
	vec3 snow_nrm = mix(vec3(0.5, 0.5, 1.0), texture(snow_normal_tex, snow_uv).rgb, detail_fade);
	vec3 snow_orm = texture(snow_orm_tex, snow_uv).rgb;

	vec3 det_alb = grass_alb * bw.r + sand_alb * bw.g + stone_alb * bw.b + snow_alb * bw.a;
	vec3 det_nrm = normalize((grass_nrm * bw.r + sand_nrm * bw.g + stone_nrm * bw.b + snow_nrm * bw.a) * 2.0 - 1.0) * 0.5 + 0.5;
	vec3 det_orm = grass_orm * bw.r + sand_orm * bw.g + stone_orm * bw.b + snow_orm * bw.a;

	// Macro noise modulation + close-range HD micro-detail grain (eliminates flat plastic look up close)
	vec2 macro_uv = v_world_pos.xz * 0.032;
	vec3 macro_alb = texture(macro_noise_tex, macro_uv).rgb;
	vec3 macro_nrm = texture(macro_normal_tex, macro_uv).rgb;
	float macro_var = value_noise(v_world_pos.xz * 0.025);
	float micro_grain = (value_noise(rotate_uv(v_world_pos.xz, 0.819, 0.574) * 3.4) - 0.5) * micro_grain_fade;

	// Continuous cross-chunk vertex color blending combined with biome detail
	vec3 base_tint = v_vert_color.rgb * biome_albedo.rgb;
	vec3 non_snow_col = base_tint * mix(vec3(0.84), det_alb * 1.18, 0.72) * mix(vec3(0.88), macro_alb * 1.14, 0.55);
	non_snow_col *= mix(0.92, 1.08, macro_var) * (1.0 + micro_grain * 0.075);
	vec3 frost_tinted = snow_alb * mix(vec3(0.92), base_tint * 1.12, 0.25) * mix(0.94, 1.04, macro_var);
	vec3 ground_col = mix(non_snow_col, frost_tinted, bw.a);

	// World-space triplanar cliff rock projection on steep slopes (WORLD_NORMAL.y < 0.78)
	vec3 cliff_alb = sample_triplanar_color(cliff_albedo_tex, v_world_pos, wn, cliff_uv_scale);
	vec3 cliff_nrm = sample_triplanar_color(cliff_normal_tex, v_world_pos, wn, cliff_uv_scale);
	vec3 cliff_orm = sample_triplanar_color(cliff_orm_tex, v_world_pos, wn, cliff_uv_scale);

	float ground_h = det_alb.g * 0.65 + det_orm.r * 0.35;
	float cliff_h = cliff_alb.g * 0.65 + cliff_orm.r * 0.35;
	float slope_raw = smoothstep(0.78, 0.46, clamp(wn.y, 0.0, 1.0));
	float slope_height_bias = clamp(slope_raw + (cliff_h - ground_h) * 0.28 * slope_raw, 0.0, 1.0);
	float cliff_mask = smoothstep(0.08, 0.85, slope_height_bias);

	vec3 surf_alb = mix(ground_col, cliff_alb * mix(vec3(0.72), v_vert_color.rgb, 0.45), cliff_mask);
	vec3 surf_nrm = mix(mix(det_nrm, macro_nrm, 0.24), cliff_nrm, cliff_mask);
	vec3 surf_orm = mix(det_orm, cliff_orm, cliff_mask);

	// Altitude & weather snow accumulation with height-based crevice blending
	float alt_snow = smoothstep(23.0, 32.0, v_world_pos.y);
	float raw_snow = clamp(max(weather_snow_cover, alt_snow * 0.88), 0.0, 1.0);
	float snow_up = smoothstep(0.45, 0.82, clamp(wn.y, 0.0, 1.0));
	float snow_mask = smoothstep(0.18, 0.76, raw_snow * snow_up + (1.0 - ground_h) * raw_snow * 0.22);

	surf_alb = mix(surf_alb, snow_alb, snow_mask * 0.90);
	surf_nrm = mix(surf_nrm, snow_nrm, snow_mask * 0.85);
	surf_orm = mix(surf_orm, snow_orm, snow_mask * 0.85);

	// Weather wetness & storm darkening
	float flat_puddle = smoothstep(0.90, 0.99, clamp(wn.y, 0.0, 1.0)) * weather_wetness;
	float wet_darken = mix(1.0, 0.74, weather_wetness * (1.0 - max(snow_mask, bw.a) * 0.7));
	float storm_atten = mix(1.0, 0.68, clamp(storm_darkening, 0.0, 0.8));
	surf_alb *= wet_darken * storm_atten;

	float biome_rough = 0.77 * bw.r + 0.78 * bw.g + 0.75 * bw.b + 0.52 * bw.a;
	float eff_base_rough = mix(base_roughness, biome_rough, 0.85);
	float eff_rough = clamp(eff_base_rough * mix(0.85, 1.15, surf_orm.g) - micro_grain * 0.08, 0.08, 1.0);
	eff_rough = mix(eff_rough, min(eff_rough, 0.22), weather_wetness);
	eff_rough = mix(eff_rough, 0.10, flat_puddle * 0.55);
	eff_rough = mix(eff_rough, 0.48, max(snow_mask, bw.a * 0.5) * 0.85);

	float eff_spec = mix(base_specular, 0.86, weather_wetness);
	eff_spec = mix(eff_spec, 0.56, max(snow_mask, bw.a) * 0.75);

	float eff_metal = mix(base_metallic * clamp(surf_orm.b * 1.4, 0.0, 1.0), 0.02, max(snow_mask, bw.a) * 0.9);

	float dist_norm_fade = mix(1.0, 0.12, smoothstep(75.0, 380.0, cam_dist));
	ALBEDO = max(surf_alb, albedo_floor);
	ROUGHNESS = clamp(eff_rough, 0.06, 1.0);
	METALLIC = clamp(eff_metal, 0.0, 1.0);
	SPECULAR = clamp(eff_spec, 0.0, 1.0);
	AO = clamp(mix(0.68, 1.0, surf_orm.r), 0.0, 1.0);
	AO_LIGHT_AFFECT = 0.30;
	NORMAL_MAP = surf_nrm;
	NORMAL_MAP_DEPTH = mix(normal_strength * 1.12, normal_strength * 0.85, weather_wetness) * (1.0 - flat_puddle * 0.5) * dist_norm_fade;
}

void light() {
	const float INV_PI = 0.31830989;
	vec3 n = normalize(NORMAL);
	vec3 l = normalize(LIGHT);
	vec3 v = normalize(VIEW);
	vec3 h = normalize(l + v);

	float ndotl = dot(n, l);
	float pbr_diff = max(ndotl, 0.0) * ATTENUATION;

	float atten_band = smoothstep(0.12, 0.56, ATTENUATION);
	float lit_metric = min(ndotl, mix(ndotl, ATTENUATION * 2.0 - 1.0, 0.54));
	float band1 = smoothstep(-0.06, 0.14, lit_metric) * mix(1.0, atten_band, 0.85);
	float band2 = smoothstep(0.30, 0.58, lit_metric) * band1;

	// Rich cool indigo-slate shadows paired with warm sunlit key light for painterly anime depth
	vec3 shadow_col = mix(toon_shadow_tint.rgb, vec3(0.36, 0.45, 0.74), 0.35) * 0.11;
	vec3 mid_col = toon_midtone_tint.rgb * 0.31;
	vec3 lit_col = vec3(0.50, 0.49, 0.465);
	vec3 cel_col = mix(shadow_col, mid_col, band1);
	cel_col = mix(cel_col, lit_col, band2);

	DIFFUSE_LIGHT += mix(vec3(pbr_diff), cel_col, toon_strength) * LIGHT_COLOR * INV_PI;

	if (ROUGHNESS < 0.55) {
		float ndoth = max(dot(n, h), 0.0);
		float cel_spec = smoothstep(0.86, 0.93, ndoth) * atten_band;
		SPECULAR_LIGHT += vec3(cel_spec * (1.0 - ROUGHNESS) * 0.22) * LIGHT_COLOR * INV_PI;
	}
}
