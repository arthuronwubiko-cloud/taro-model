shader_type sky;

// Multi-time-of-day HDRI sky shader blending Poly Haven CC0 equirectangular skies
// (day pure sky, golden dawn/dusk, starry clear night) with storm darkening & crisp sun/moon disc.

uniform sampler2D sky_day_tex : source_color, filter_linear_mipmap;
uniform sampler2D sky_dawn_tex : source_color, filter_linear_mipmap;
uniform sampler2D sky_night_tex : source_color, filter_linear_mipmap;

uniform float daylight : hint_range(0.0, 1.0) = 0.85;
uniform float dawn_factor : hint_range(0.0, 1.0) = 0.15;
uniform float storm_blend : hint_range(0.0, 1.0) = 0.0;
uniform float lightning_flash : hint_range(0.0, 1.0) = 0.0;
uniform float exposure_day : hint_range(0.2, 2.0) = 0.78;
uniform float exposure_night : hint_range(0.2, 3.0) = 0.36;
uniform vec4 horizon_tint : source_color = vec4(0.68, 0.72, 0.78, 1.0);
uniform vec4 storm_sky_tint : source_color = vec4(0.22, 0.25, 0.32, 1.0);
uniform vec3 sun_dir = vec3(0.35, 0.72, -0.55);

vec2 dir_to_equirect(vec3 d) {
	vec3 n = normalize(d);
	float u = atan(n.z, n.x) * 0.15915494 + 0.5;
	float v = acos(clamp(n.y, -1.0, 1.0)) * 0.31830989;
	return vec2(u, v);
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	vec2 uv = dir_to_equirect(dir);

	vec3 day_col = texture(sky_day_tex, uv).rgb * exposure_day;
	vec3 dawn_col = texture(sky_dawn_tex, uv).rgb * (exposure_day * 0.95);
	// Suppress blurry brown-grey bokeh from night HDRI and shift to crisp midnight indigo
	vec3 raw_night = max(texture(sky_night_tex, uv).rgb, vec3(0.0001));
	vec3 night_col = pow(max(raw_night, vec3(0.0001)), vec3(1.55)) * exposure_night * vec3(0.45, 0.56, 0.95);
	float zenith = clamp(dir.y, 0.0, 1.0);
	vec3 midnight_grad = mix(vec3(0.04, 0.06, 0.14), vec3(0.015, 0.025, 0.075), zenith);
	night_col = mix(midnight_grad, night_col + midnight_grad * 0.6, 0.45);

	vec3 base_sky = mix(night_col, day_col, smoothstep(0.05, 0.85, daylight));
	base_sky = mix(base_sky, dawn_col, clamp(dawn_factor, 0.0, 1.0));

	// Horizon atmospheric blend + rich azure zenith depth so distant islands have painterly aerial perspective
	float zenith_boost = smoothstep(0.08, 0.72, dir.y) * daylight * (1.0 - storm_blend * 0.8);
	base_sky = mix(base_sky, base_sky * vec3(0.90, 0.97, 1.10), zenith_boost * 0.35);
	float horizon_band = pow(max(1.0 - abs(dir.y), 0.0001), 3.6);
	base_sky = mix(base_sky, horizon_tint.rgb * mix(0.28, 1.0, daylight), horizon_band * 0.30);

	// Crisp sun & moon discs with warm golden Mie aureole scattering
	vec3 sdir = normalize(sun_dir);
	float sun_dot = max(dot(dir, sdir), 0.0);
	float sun_disc = smoothstep(0.9986, 0.9994, sun_dot) * daylight * (1.0 - storm_blend * 0.85);
	float sun_halo = pow(max(sun_dot, 0.0001), 40.0) * 0.24 * daylight * (1.0 - storm_blend * 0.75);
	float sun_mie_scatter = pow(max(sun_dot, 0.0001), 8.0) * 0.085 * daylight * (1.0 - storm_blend * 0.8);
	base_sky += vec3(1.0, 0.93, 0.78) * (sun_disc * 1.42 + sun_halo) + vec3(1.0, 0.84, 0.58) * sun_mie_scatter;

	float moon_dot = max(dot(dir, -sdir), 0.0);
	float moon_disc = smoothstep(0.9990, 0.9996, moon_dot) * (1.0 - daylight) * (1.0 - storm_blend * 0.85);
	float moon_halo = pow(max(moon_dot, 0.0001), 72.0) * 0.14 * (1.0 - daylight);
	base_sky += vec3(0.76, 0.86, 1.0) * (moon_disc * 1.1 + moon_halo);

	// Weather storm darkening + lightning flash
	base_sky = mix(base_sky, storm_sky_tint.rgb * (0.45 + 0.55 * daylight), clamp(storm_blend * 0.72, 0.0, 0.85));
	base_sky += vec3(0.75, 0.85, 1.0) * (lightning_flash * 0.55);

	// Keep lower hemisphere grounded so reflections never show black void
	if (dir.y < -0.02) {
		vec3 ground_col = mix(vec3(0.05, 0.06, 0.10), vec3(0.16, 0.20, 0.24), daylight);
		base_sky = mix(base_sky, ground_col, smoothstep(-0.02, -0.25, dir.y));
	}

	COLOR = clamp(base_sky, vec3(0.01), vec3(1.8));
}
