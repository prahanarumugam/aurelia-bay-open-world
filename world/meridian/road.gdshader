shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx, cull_disabled;

uniform sampler2D asphalt : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D normal_tex : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D roughness_tex : hint_roughness_r, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float wet = 0.0;

varying vec2 world_xz;
varying vec3 markings;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 19.19);
	return fract(p.x * p.y);
}

float vnoise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1.0, 0.0)), f.x),
		mix(hash21(i + vec2(0.0, 1.0)), hash21(i + vec2(1.0, 1.0)), f.x), f.y);
}

float line(float x, float width) {
	return 1.0 - smoothstep(width, width + max(0.008, fwidth(x)), abs(x));
}

void vertex() {
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
	markings = COLOR.rgb;
}

void fragment() {
	vec2 p = world_xz;
	// Sample Poly Haven asphalt aggregate and color-correct brown warmth into neutral Los Angeles charcoal-slate
	vec3 raw_a = texture(asphalt, p * 0.42).rgb;
	vec3 raw_b = texture(asphalt, p * 0.11 + vec2(3.1, -1.7)).rgb;
	vec3 raw = mix(raw_a, raw_b, 0.32);
	float luma = dot(raw, vec3(0.299, 0.587, 0.114));
	vec3 tarmac = mix(vec3(luma), raw, 0.18) * vec3(0.36, 0.38, 0.42);

	// Subtle macro asphalt resurfacing variation
	float patch_var = vnoise(p * 0.065) * 0.65 + vnoise(p * 0.22) * 0.35;
	tarmac *= mix(0.84, 1.18, patch_var);

	// Realistic lane tire-wear polishing tracks (darker, smoother wheel ruts)
	float half_w = max(UV2.x * 0.5, 1.0);
	float lane_abs = abs(UV.x);
	float tire_rut = exp(-pow((lane_abs - half_w * 0.34) / 0.85, 2.0))
		+ exp(-pow((lane_abs - half_w * 0.66) / 0.85, 2.0));
	tire_rut = clamp(tire_rut, 0.0, 1.0);
	tarmac *= mix(1.0, 0.78, tire_rut);

	// Gutter / curb dust & oil contact darkening at outer edge
	float gutter = smoothstep(half_w * 0.78, half_w * 0.99, lane_abs);
	tarmac *= mix(1.0, 0.68, gutter);

	float city = markings.r;
	float direction = markings.g;
	float runway = markings.b;
	float cross_coord = mix(p.x, p.y, direction);
	float main_coord = mix(p.y, p.x, direction);
	float on_intersection = city * (1.0 - smoothstep(12.5, 13.7, abs(mod(main_coord + 62.5, 125.0) - 62.5)));

	// Crisp slightly weathered thermoplastic lane markings with subtle asphalt grain bleed-through
	float paint_wear = mix(0.76, 1.0, smoothstep(0.18, 0.72, luma * 3.8 + patch_var * 0.4));
	float double_center = max(line(UV.x - 0.14, 0.052), line(UV.x + 0.14, 0.052)) * city;
	float dashed_center = line(UV.x, 0.068) * (1.0 - smoothstep(3.4, 3.6, mod(UV.y, 8.6))) * (1.0 - city);
	float center = max(double_center, dashed_center);
	float edge = line(abs(UV.x) - UV2.x * 0.45, 0.065);
	float runway_center = line(UV.x, 0.24) * (1.0 - smoothstep(17.5, 18.0, mod(UV.y, 39.0)));
	float verge = mix(edge, line(abs(UV.x) - UV2.x * 0.46, 0.15), runway);

	vec3 yellow = vec3(0.82, 0.62, 0.16);
	vec3 ivory = vec3(0.82, 0.81, 0.77);

	vec3 col = tarmac;
	col = mix(col, mix(yellow, ivory, runway), mix(center, runway_center, runway) * (1.0 - on_intersection) * paint_wear);
	col = mix(col, ivory, verge * (1.0 - on_intersection) * paint_wear);

	// Crisp zebra crosswalks and stop bars at city intersections (softened in far distance)
	float corner = abs(mod(main_coord + 62.5, 125.0) - 62.5);
	float crossing = city * smoothstep(9.1, 9.45, corner) * (1.0 - smoothstep(12.25, 12.6, corner));
	float stripe_phase = abs(mod(cross_coord + 0.45, 0.94) - 0.47);
	float fw_s = max(0.025, fwidth(cross_coord) * 0.6);
	crossing *= (1.0 - smoothstep(0.19 - fw_s, 0.22 + fw_s, stripe_phase));
	crossing *= 1.0 - smoothstep(UV2.x * 0.41, UV2.x * 0.43, abs(UV.x));
	float stop_bar = city * smoothstep(12.9, 13.05, corner) * (1.0 - smoothstep(13.45, 13.6, corner))
		* (1.0 - smoothstep(UV2.x * 0.42, UV2.x * 0.44, abs(UV.x)));
	col = mix(col, ivory, max(crossing, stop_bar * 0.90) * paint_wear * 0.92);

	// PBR roughness: dry worn tarmac + glossy tire tracks + rainwater mirror puddles when wet
	float base_r = clamp(mix(0.64, 0.90, texture(roughness_tex, p * 0.42).r) - tire_rut * 0.16, 0.42, 0.92);
	float puddle_noise = vnoise(p * 0.13 + vec2(4.2, 7.7)) * 0.65 + vnoise(p * 0.31) * 0.35;
	float puddle = wet * smoothstep(0.50, 0.66, puddle_noise + gutter * 0.16);
	float damp = wet * 0.65;
	col *= 1.0 - clamp(damp * 0.38 + puddle * 0.18, 0.0, 0.52);
	float final_r = mix(base_r, 0.26, damp);
	final_r = mix(final_r, 0.055, puddle);

	// Distance-faded micro aggregate normal (smooths out inside puddles)
	vec2 grain = (texture(normal_tex, p * 0.42).rg * 2.0 - 1.0) * 0.34 * (1.0 - puddle * 0.92);
	if (wet > 0.05) {
		float rip = sin(length(fract(p * 1.4) - 0.5) * 28.0 - TIME * 12.0) * puddle * 0.03;
		grain += vec2(rip, rip * 0.7);
	}
	vec3 n_ws = normalize(vec3(grain.x, 1.0, -grain.y));

	ALBEDO = col;
	ROUGHNESS = final_r;
	SPECULAR = mix(0.42, 0.88, max(damp, puddle));
	METALLIC = puddle * 0.18;
	NORMAL = normalize((VIEW_MATRIX * vec4(n_ws, 0.0)).xyz);
}
