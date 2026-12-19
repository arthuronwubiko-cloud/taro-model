shader_type spatial;
render_mode blend_mix, depth_draw_opaque, cull_disabled;

// Alpha-cutout variant of anime_toon.gdshader for foliage cards, hair cards, and fences.

uniform vec4 albedo_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform sampler2D albedo_tex : source_color, filter_linear_mipmap, repeat_enable;
uniform float use_albedo_tex : hint_range(0.0, 1.0) = 1.0;
uniform float alpha_scissor_threshold : hint_range(0.05, 0.95) = 0.45;

uniform float roughness : hint_range(0.04, 1.0) = 0.65;
uniform float shadow_threshold : hint_range(-0.6, 0.6) = 0.02;
uniform float midtone_threshold : hint_range(-0.3, 0.9) = 0.40;
uniform float shadow_softness : hint_range(0.01, 0.35) = 0.07;
uniform vec4 shadow_tint : source_color = vec4(0.46, 0.60, 0.68, 1.0);
uniform vec4 midtone_tint : source_color = vec4(0.84, 0.88, 0.92, 1.0);
uniform float shadow_brightness : hint_range(0.02, 0.9) = 0.09;
uniform float midtone_brightness : hint_range(0.05, 1.0) = 0.28;
uniform float lit_brightness : hint_range(0.2, 1.2) = 0.48;
uniform float rim_strength : hint_range(0.0, 2.0) = 0.38;
uniform float rim_threshold : hint_range(0.1, 0.95) = 0.62;
uniform float rim_softness : hint_range(0.01, 0.45) = 0.14;
uniform vec4 rim_color : source_color = vec4(0.92, 1.0, 0.84, 1.0);
uniform float hair_specular_strength : hint_range(0.0, 2.0) = 0.0;
uniform float hair_specular_width : hint_range(0.02, 0.45) = 0.14;
uniform vec4 hair_specular_color : source_color = vec4(1.0, 0.96, 0.92, 1.0);
uniform float foliage_translucency : hint_range(0.0, 1.5) = 0.45;
uniform float wind_sway_strength : hint_range(0.0, 0.25) = 0.0;
uniform vec2 uv_scale = vec2(1.0, 1.0);
uniform vec2 uv_offset = vec2(0.0, 0.0);

varying vec2 v_uv;
varying vec3 v_local_pos;
varying vec3 v_view_up;

void vertex() {
	v_uv = UV * uv_scale + uv_offset;
	v_local_pos = VERTEX;
	v_view_up = normalize((MODELVIEW_MATRIX * vec4(0.0, 1.0, 0.0, 0.0)).xyz);
	if (wind_sway_strength > 0.001) {
		vec3 world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
		float h_mask = clamp(VERTEX.y * 0.35, 0.0, 1.0);
		float phase = TIME * 2.1 + world_pos.x * 0.75 + world_pos.z * 0.65;
		VERTEX.x += sin(phase) * wind_sway_strength * h_mask;
		VERTEX.z += cos(phase * 0.85) * wind_sway_strength * 0.7 * h_mask;
	}
}

void fragment() {
	vec4 tex_col = use_albedo_tex > 0.5 ? texture(albedo_tex, v_uv) : vec4(1.0);
	vec3 floor_srgb = vec3(0.0706, 0.0784, 0.1020);
	vec3 floor_lin = vec3(0.00605, 0.00699, 0.01033);
	vec3 albedo_floor = OUTPUT_IS_SRGB ? floor_srgb : floor_lin;
	ALBEDO = max(albedo_color.rgb * tex_col.rgb, albedo_floor);
	ALPHA = albedo_color.a * tex_col.a;
	ALPHA_SCISSOR_THRESHOLD = alpha_scissor_threshold;
	ROUGHNESS = roughness;
	METALLIC = 0.0;
	SPECULAR = 0.25;
}

void light() {
	const float INV_PI = 0.31830989;
	vec3 n = normalize(NORMAL);
	vec3 l = normalize(LIGHT);
	vec3 v = normalize(VIEW);
	vec3 h = normalize(l + v);
	float ndotl = dot(n, l);
	float ndotv = clamp(dot(n, v), 0.0, 1.0);

	float atten_band = smoothstep(0.14, 0.58, ATTENUATION);
	float lit_metric = min(ndotl, mix(ndotl, ATTENUATION * 2.0 - 1.0, 0.52));
	float soft = max(shadow_softness, 0.015);
	float band1 = smoothstep(shadow_threshold - soft, shadow_threshold + soft, lit_metric) * mix(1.0, atten_band, 0.85);
	float band2 = smoothstep(midtone_threshold - soft * 1.4, midtone_threshold + soft * 1.4, lit_metric) * band1;

	vec3 ramp = mix(shadow_tint.rgb * shadow_brightness, midtone_tint.rgb * midtone_brightness, band1);
	ramp = mix(ramp, vec3(lit_brightness), band2);
	if (foliage_translucency > 0.001) {
		float back = pow(clamp(dot(v, -l), 0.0, 1.0), 2.5);
		ramp += vec3(0.45, 0.65, 0.20) * back * foliage_translucency * (0.35 + 0.45 * ATTENUATION);
	}
	DIFFUSE_LIGHT += ramp * LIGHT_COLOR * INV_PI;

	vec3 spec_acc = vec3(0.0);
	if (rim_strength > 0.001) {
		float rim_mask = smoothstep(rim_threshold - rim_softness, rim_threshold + rim_softness, 1.0 - ndotv);
		spec_acc += rim_color.rgb * rim_mask * rim_strength * 0.7;
	}
	if (hair_specular_strength > 0.001) {
		float strand_wave = sin(v_uv.x * 26.0 + v_local_pos.x * 18.0) * 0.16;
		vec3 hair_dir = normalize(v_view_up - n * dot(n, v_view_up) + vec3(0.0001, 0.0001, 0.0001));
		vec3 shifted_b = normalize(hair_dir + n * (strand_wave - 0.10));
		float bdot_h = dot(shifted_b, h);
		float sin_th = sqrt(max(1.0 - bdot_h * bdot_h, 0.0001));
		float ring_main = smoothstep(1.0 - hair_specular_width, 1.0 - hair_specular_width * 0.35, sin_th);
		spec_acc += hair_specular_color.rgb * ring_main * 0.55 * hair_specular_strength;
	}
	SPECULAR_LIGHT += spec_acc * LIGHT_COLOR * INV_PI;
}
