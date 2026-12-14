shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_back, specular_schlick_ggx;

uniform sampler2D detail_albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D detail_normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D detail_orm_tex : filter_linear_mipmap, repeat_enable;

uniform sampler2D cliff_albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D cliff_normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D cliff_orm_tex : filter_linear_mipmap, repeat_enable;

uniform sampler2D snow_albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D snow_normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;
uniform sampler2D snow_orm_tex : filter_linear_mipmap, repeat_enable;

uniform sampler2D macro_noise_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D macro_normal_tex : hint_normal, filter_linear_mipmap, repeat_enable;

uniform vec4 biome_albedo : source_color = vec4(0.32, 0.52, 0.24, 1.0);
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

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying vec4 v_vert_color;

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
}

void fragment() {
	vec3 wn = normalize(v_world_normal);

	// Dual-octave rotated & stochastic UV tiling breakup to eliminate 7m repetition
	vec2 uv_a = v_world_pos.xz * detail_uv_scale;
	vec2 uv_b = rotate_uv(v_world_pos.xz, 0.7986, 0.6018) * (detail_uv_scale * 0.63) + vec2(0.37, 0.71);
	float breakup = smoothstep(0.22, 0.78, value_noise(v_world_pos.xz * 0.065));

	vec3 det_alb_a = texture(detail_albedo_tex, uv_a).rgb;
	vec3 det_alb_b = texture(detail_albedo_tex, uv_b).rgb;
	vec3 det_alb = mix(det_alb_a, det_alb_b, breakup);

	vec3 det_nrm_a = texture(detail_normal_tex, uv_a).rgb;
	vec3 det_nrm_b = texture(detail_normal_tex, uv_b).rgb;
	vec3 det_nrm = mix(det_nrm_a, det_nrm_b, breakup);

	vec3 det_orm_a = texture(detail_orm_tex, uv_a).rgb;
	vec3 det_orm_b = texture(detail_orm_tex, uv_b).rgb;
	vec3 det_orm = mix(det_orm_a, det_orm_b, breakup);

	// Macro noise modulation across 30m+ expanses
	vec2 macro_uv = v_world_pos.xz * 0.032;
	vec3 macro_alb = texture(macro_noise_tex, macro_uv).rgb;
	vec3 macro_nrm = texture(macro_normal_tex, macro_uv).rgb;
	float macro_var = value_noise(v_world_pos.xz * 0.025);

	// Cross-chunk smooth vertex color blending combined with biome detail
	vec3 base_tint = mix(biome_albedo.rgb, v_vert_color.rgb, 0.78);
	vec3 ground_col = base_tint * mix(vec3(0.84), det_alb * 1.18, 0.72) * mix(vec3(0.88), macro_alb * 1.14, 0.55);
	ground_col *= mix(0.92, 1.08, macro_var);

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

	vec2 snow_uv = v_world_pos.xz * snow_uv_scale;
	vec3 snow_alb = texture(snow_albedo_tex, snow_uv).rgb * vec3(0.92, 0.96, 1.00);
	vec3 snow_nrm = texture(snow_normal_tex, snow_uv).rgb;
	vec3 snow_orm = texture(snow_orm_tex, snow_uv).rgb;

	surf_alb = mix(surf_alb, snow_alb, snow_mask * 0.90);
	surf_nrm = mix(surf_nrm, snow_nrm, snow_mask * 0.85);
	surf_orm = mix(surf_orm, snow_orm, snow_mask * 0.85);

	// Weather wetness & storm darkening
	float flat_puddle = smoothstep(0.90, 0.99, clamp(wn.y, 0.0, 1.0)) * weather_wetness;
	float wet_darken = mix(1.0, 0.74, weather_wetness * (1.0 - snow_mask * 0.7));
	float storm_atten = mix(1.0, 0.68, clamp(storm_darkening, 0.0, 0.8));
	surf_alb *= wet_darken * storm_atten;

	float eff_rough = clamp(base_roughness * mix(0.85, 1.15, surf_orm.g), 0.08, 1.0);
	eff_rough = mix(eff_rough, min(eff_rough, 0.22), weather_wetness);
	eff_rough = mix(eff_rough, 0.10, flat_puddle * 0.55);
	eff_rough = mix(eff_rough, 0.48, snow_mask * 0.85);

	float eff_spec = mix(base_specular, 0.86, weather_wetness);
	eff_spec = mix(eff_spec, 0.56, snow_mask * 0.75);

	float eff_metal = mix(base_metallic * clamp(surf_orm.b * 1.4, 0.0, 1.0), 0.02, snow_mask * 0.9);

	ALBEDO = max(surf_alb, albedo_floor);
	ROUGHNESS = clamp(eff_rough, 0.06, 1.0);
	METALLIC = clamp(eff_metal, 0.0, 1.0);
	SPECULAR = clamp(eff_spec, 0.0, 1.0);
	AO = clamp(mix(0.68, 1.0, surf_orm.r), 0.0, 1.0);
	AO_LIGHT_AFFECT = 0.28;
	NORMAL_MAP = surf_nrm;
	NORMAL_MAP_DEPTH = mix(normal_strength, normal_strength * 0.85, weather_wetness) * (1.0 - flat_puddle * 0.5);
}
