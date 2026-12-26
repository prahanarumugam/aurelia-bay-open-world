shader_type sky;

uniform vec3 zenith : source_color = vec3(0.11, 0.38, 0.82);
uniform vec3 horizon : source_color = vec3(0.68, 0.83, 0.96);
uniform vec3 cloud_tint : source_color = vec3(0.99, 0.98, 0.96);
uniform vec3 cloud_shadow : source_color = vec3(0.58, 0.69, 0.84);
uniform float night = 0.0;
uniform float drift = 0.0;
uniform float twilight = 0.0;

float hash(vec2 p) {
	vec3 q = fract(vec3(p.xyx) * 0.1031);
	q += dot(q, q.yzx + 33.33);
	return fract((q.x + q.y) * q.z);
}

float noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1.0, 0.0)), f.x),
		mix(hash(i + vec2(0.0, 1.0)), hash(i + vec2(1.0, 1.0)), f.x), f.y);
}

float fbm(vec2 p) {
	float v = 0.0;
	float a = 0.52;
	mat2 rot = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));
	for (int i = 0; i < 5; i++) {
		v += a * noise(p);
		p = rot * p * 2.07 + vec2(3.7, -1.9);
		a *= 0.49;
	}
	return v;
}

void sky() {
	vec3 dir = normalize(EYEDIR);
	float altitude = max(dir.y, 0.0);

	// Rayleigh-inspired Los Angeles coastal cerulean sky gradient
	vec3 color = mix(horizon, zenith, pow(altitude, 0.44));
	float horizon_haze = pow(1.0 - altitude, 7.5);
	color += mix(vec3(0.14, 0.18, 0.22), vec3(0.45, 0.20, 0.08), twilight) * horizon_haze * (1.0 - night * 0.82);

	// Ground hemisphere bounce below horizon for crisp car/glass reflections
	vec3 ground_bounce = mix(vec3(0.20, 0.22, 0.24), vec3(0.03, 0.04, 0.06), night);
	color = mix(color, ground_bounce, smoothstep(0.0, 0.42, -dir.y));

	vec3 sun_dir = LIGHT0_ENABLED ? normalize(LIGHT0_DIRECTION) : vec3(0.4, 0.7, 0.3);
	float sun_dot = max(dot(dir, sun_dir), 0.0);
	if (LIGHT0_ENABLED) {
		// Mie forward scattering corona + crisp solar disc
		float mie_wide = pow(sun_dot, 8.0) * 0.16;
		float mie_tight = pow(sun_dot, 72.0) * 0.55;
		float disc = smoothstep(0.99982, 0.99994, sun_dot);
		color += LIGHT0_COLOR * ((0.85 + 1.35 * twilight) * mie_wide + mie_tight + 4.2 * disc) * LIGHT0_ENERGY * 0.65;
	}
	if (LIGHT1_ENABLED) {
		float moon_dot = max(dot(dir, LIGHT1_DIRECTION), 0.0);
		color += vec3(0.60, 0.74, 0.95) * night
			* (0.14 * pow(moon_dot, 48.0) + 2.2 * smoothstep(0.99986, 0.99995, moon_dot));
	}

	// Subtle high-altitude wispy cirrus streaks
	vec2 cp_high = dir.xz / (altitude + 0.34) * 3.8 + vec2(drift * 0.0012, -drift * 0.0005);
	float cirrus = smoothstep(0.54, 0.80, fbm(cp_high * vec2(1.0, 2.3))) * smoothstep(0.05, 0.35, altitude) * 0.28;
	vec3 cirrus_col = mix(cloud_tint, vec3(0.18, 0.22, 0.30), night);
	color = mix(color, cirrus_col, cirrus);

	// Sculpted sunlit cumulus banks with silver-lining Mie rim scattering
	vec2 p = dir.xz / (altitude + 0.22) * 2.5 + vec2(1.1, -2.3) + vec2(drift * 0.0020, drift * 0.0007);
	float base_cloud = fbm(p);
	float billow = fbm(p * 2.15 + vec2(-1.6, 2.4));
	float density = base_cloud * 0.68 + billow * 0.32;
	float cover = smoothstep(0.49, 0.72, density) * smoothstep(0.02, 0.22, altitude);
	vec2 sun_off = normalize(sun_dir.xz + vec2(0.001, 0.001)) * 0.19;
	float lit_sample = fbm(p + sun_off);
	float cloud_lit = clamp(0.52 + (base_cloud - lit_sample) * 3.0 + sun_dot * 0.32 + billow * 0.18, 0.0, 1.0);
	vec3 c_dark = mix(cloud_shadow, vec3(0.05, 0.08, 0.15), night);
	vec3 c_bright = cloud_tint + vec3(0.28, 0.24, 0.18) * pow(sun_dot, 5.0) * (1.0 - night);
	vec3 c_col = mix(c_dark, c_bright, smoothstep(0.14, 0.84, cloud_lit));
	color = mix(color, c_col, cover * 0.90);

	// Subtle warm coastal city skyglow near horizon at night
	color += vec3(0.065, 0.042, 0.026) * night * pow(1.0 - altitude, 9.0) * 1.4;

	if (!AT_CUBEMAP_PASS) {
		vec2 sky_grid = SKY_COORDS * vec2(1300.0, 650.0);
		vec2 cell = floor(sky_grid);
		float s_rnd = hash(cell);
		float star = step(0.9965, s_rnd) * (1.0 - smoothstep(0.04, 0.28, length(fract(sky_grid) - 0.5)));
		float twinkle = 0.70 + 0.30 * sin(TIME * 2.2 + s_rnd * 50.0);
		color += vec3(0.85, 0.91, 1.0) * star * twinkle * night * smoothstep(0.06, 0.40, altitude) * (1.0 - cover) * 1.15;
	}
	COLOR = color;
}
