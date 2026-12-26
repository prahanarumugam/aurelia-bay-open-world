shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

global uniform float harbor_night;

uniform vec3 glass_deep : source_color = vec3(0.035, 0.075, 0.115);
uniform vec3 glass_sky : source_color = vec3(0.16, 0.28, 0.40);
uniform vec3 frame_color : source_color = vec3(0.13, 0.14, 0.16);
uniform vec3 spandrel_color : source_color = vec3(0.18, 0.20, 0.23);
uniform vec3 warm_light : source_color = vec3(1.0, 0.72, 0.38);
uniform vec3 cool_light : source_color = vec3(0.68, 0.84, 1.0);
uniform float bay_width = 2.6;
uniform float floor_height = 3.8;
uniform float mullion_width = 0.065;
uniform float spandrel_ratio = 0.24;
uniform float lit_fraction = 0.22;
uniform float metallic_amount = 0.62;
uniform float roughness_glass = 0.08;
uniform float facade_seed = 0.0;
uniform bool is_residential = false;

varying vec3 wp;
varying vec3 wn;
varying vec3 obj_origin;

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
	obj_origin = MODEL_MATRIX[3].xyz;
}

void fragment() {
	vec3 n = normalize(wn);
	float is_roof = smoothstep(0.55, 0.82, abs(n.y));

	vec2 horiz = n.xz / max(length(n.xz), 0.0001);
	vec2 tangent_xz = vec2(horiz.y, -horiz.x);
	float along = dot(wp.xz, tangent_xz);
	float plane = dot(wp.xz, horiz);
	float bldg_id = floor(plane * 0.08) + floor(facade_seed * 17.0);

	// Architectural bay and floor grid in real-world meters
	vec2 grid = vec2(along / bay_width, (wp.y - 21.0) / floor_height);
	vec2 cell_id = floor(grid);
	vec2 uv = fract(grid);
	vec2 fw = max(fwidth(grid), vec2(0.003));

	float rnd = hash21(cell_id + vec2(bldg_id * 3.17, floor(along * 0.04)));
	float floor_rnd = hash21(vec2(cell_id.y, bldg_id * 7.31));
	float suite_id = floor(cell_id.x / (is_residential ? 1.5 : 3.0));
	float suite_rnd = hash21(vec2(suite_id, cell_id.y * 1.7 + bldg_id));

	// Extruded vertical mullions and horizontal floor spandrel slabs
	float dist_x = min(uv.x, 1.0 - uv.x);
	float mullion = 1.0 - smoothstep(mullion_width - fw.x, mullion_width + fw.x, dist_x);
	float spandrel = 1.0 - smoothstep(spandrel_ratio - fw.y, spandrel_ratio + fw.y, uv.y);
	float top_transom = 1.0 - smoothstep(0.045 - fw.y, 0.045 + fw.y, 1.0 - uv.y);
	float is_frame = max(mullion, top_transom);

	// Secondary thin structural column every 4 bays
	float col_phase = abs(fract(grid.x * 0.25 + 0.5) - 0.5) * 4.0;
	float major_col = 1.0 - smoothstep(0.11 - fw.x, 0.11 + fw.x, col_phase);
	spandrel = max(spandrel, major_col * (is_residential ? 0.45 : 0.75));

	// Fade harsh micro-mullions cleanly at long distance to prevent shimmer
	float detail_fade = 1.0 - smoothstep(0.18, 0.55, max(fw.x, fw.y));
	float pane_mask = (1.0 - max(is_frame, spandrel)) * detail_fade + (1.0 - detail_fade) * (1.0 - spandrel_ratio * 0.85);

	// Slight pane-to-pane glass tilt variation for realistic sky reflections
	vec3 view_dir = normalize(VIEW);
	vec3 pane_n_ws = normalize(n + vec3(tangent_xz.x, 0.0, tangent_xz.y) * (rnd - 0.5) * 0.045 * pane_mask + vec3(0.0, (floor_rnd - 0.5) * 0.03 * pane_mask, 0.0));
	vec3 n_vs = normalize((VIEW_MATRIX * vec4(pane_n_ws, 0.0)).xyz);
	float ndv = clamp(dot(n_vs, view_dir), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 3.6);

	// Fake interior depth: ceiling soffit darker at top, floor slab, blinds
	float blind_drop = is_residential ? step(0.45, rnd) * (0.28 + 0.35 * floor_rnd) : step(0.62, rnd) * (0.18 + 0.28 * hash21(cell_id + 12.0));
	float in_blind = smoothstep(1.0 - blind_drop - 0.02, 1.0 - blind_drop + 0.02, uv.y);
	float slats = 0.86 + 0.14 * sin(uv.y * 95.0);
	float room_depth = smoothstep(spandrel_ratio, spandrel_ratio + 0.14, uv.y) * (1.0 - smoothstep(0.84, 0.98, uv.y));
	float room_shade = mix(0.32, 1.0, room_depth);

	// Subtle per-floor architectural variation and street-level contact darkening
	float street_ao = smoothstep(21.0, 32.0, wp.y);
	float height_grad = clamp((wp.y - 21.0) / 85.0, 0.0, 1.0);
	vec3 pane_col = mix(glass_deep.rgb, glass_sky.rgb, clamp(fresnel * 0.88 + height_grad * 0.24 + (rnd - 0.5) * 0.16, 0.0, 1.0));
	vec3 blind_col = mix(vec3(0.26, 0.25, 0.23), vec3(0.42, 0.40, 0.36), rnd) * slats;
	pane_col = mix(pane_col * mix(0.68, 1.08, room_shade), blind_col, in_blind * (1.0 - fresnel * 0.72) * (is_residential ? 0.58 : 0.34));

	// Architectural frame & spandrel shading
	vec3 spandrel_alb = spandrel_color.rgb * mix(0.84, 1.12, floor_rnd) * mix(0.72, 1.0, street_ao);
	vec3 frame_alb = frame_color.rgb * mix(0.78, 1.0, street_ao);
	vec3 wall_alb = mix(spandrel_alb, frame_alb, is_frame * (1.0 - spandrel * 0.4));

	// Tasteful clustered night lighting (whole suites / occasional apartments, NEVER noisy static)
	float lit_band = is_residential ? step(1.0 - lit_fraction, rnd * 0.75 + suite_rnd * 0.25)
		: step(1.0 - lit_fraction, suite_rnd * 0.62 + floor_rnd * 0.22 + rnd * 0.16);
	float is_lit_warm = is_residential ? step(0.14, rnd) : step(0.24, suite_rnd);
	vec3 room_glow = mix(cool_light.rgb, warm_light.rgb, is_lit_warm);
	float glow_falloff = mix(0.45, 0.92, room_depth) * (1.0 - in_blind * 0.50) * mix(0.65, 1.15, rnd);
	float night_lit = harbor_night * lit_band * pane_mask * (1.0 - is_roof);

	// Rooftop dark gravel membrane
	vec3 roof_alb = vec3(0.14, 0.145, 0.155) * (0.85 + 0.15 * sin(wp.x * 0.6) * cos(wp.z * 0.6));

	vec3 final_albedo = mix(wall_alb, pane_col, pane_mask);
	final_albedo = mix(final_albedo, roof_alb, is_roof);
	final_albedo *= mix(0.80, 1.0, street_ao);

	ALBEDO = final_albedo;
	METALLIC = mix(0.28, metallic_amount, pane_mask) * (1.0 - is_roof);
	ROUGHNESS = mix(mix(0.46, 0.62, spandrel), roughness_glass + in_blind * 0.14 + (rnd - 0.5) * 0.03, pane_mask);
	ROUGHNESS = mix(ROUGHNESS, 0.88, is_roof);
	SPECULAR = mix(0.45, 0.92, pane_mask) * (1.0 - is_roof);
	EMISSION = room_glow * night_lit * glow_falloff * (is_residential ? 0.82 : 0.72) * (1.0 + 0.18 * (1.0 - height_grad));
	NORMAL = mix(n_vs, normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz), is_roof);
}
