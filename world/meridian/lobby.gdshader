shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

global uniform float harbor_night;
varying vec3 wp;
varying vec3 wn;

float hash21(vec2 p) {
	p = fract(p * vec2(127.1, 311.7));
	p += dot(p, p + 33.2);
	return fract(p.x * p.y);
}

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 n = normalize(wn);
	float is_horiz = smoothstep(0.5, 0.75, abs(n.y));
	float along = abs(n.x) > 0.5 ? wp.z : wp.x;
	vec2 cell = vec2(along / 3.2, (wp.y - 21.0) / 4.4);
	vec2 cid = floor(cell);
	vec2 uv = fract(cell);
	vec2 seam = min(uv, 1.0 - uv);
	vec2 fw = max(fwidth(cell), vec2(0.004));

	float pier = 1.0 - smoothstep(0.075 - fw.x, 0.075 + fw.x, seam.x);
	float soffit = 1.0 - smoothstep(0.095 - fw.y, 0.095 + fw.y, seam.y);
	float pane = (1.0 - max(pier, soffit)) * (1.0 - is_horiz);
	float tint = hash21(cid + floor(wp.xz * 0.02));

	// Architectural granite/limestone podium cladding with subtle vertical relief
	float stone_grain = 0.90 + 0.10 * sin(wp.x * 2.1) * cos(wp.y * 3.4);
	vec3 stone = vec3(0.18, 0.185, 0.195) * stone_grain * mix(0.68, 1.0, smoothstep(21.0, 23.8, wp.y));

	// Recessed glazed lobby with warm subtle interior depth
	vec3 view_dir = normalize(VIEW);
	vec3 n_vs = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
	float fresnel = pow(1.0 - clamp(dot(n_vs, view_dir), 0.0, 1.0), 3.4);
	float interior_grad = smoothstep(0.05, 0.55, uv.y) * (1.0 - smoothstep(0.75, 0.98, uv.y));
	vec3 glass = mix(vec3(0.025, 0.048, 0.068), vec3(0.16, 0.24, 0.31), fresnel * 0.85 + tint * 0.15);
	glass *= mix(0.72, 1.15, interior_grad);

	// Soft lobby lighting: subtle warm interior glow during twilight/night
	float lit_lobby = step(0.42, tint) * pane;
	vec3 lobby_glow = mix(vec3(1.0, 0.72, 0.40), vec3(0.95, 0.86, 0.72), interior_grad);

	ALBEDO = mix(stone, glass, pane);
	METALLIC = pane * 0.58;
	ROUGHNESS = mix(0.66, 0.09, pane);
	SPECULAR = mix(0.38, 0.90, pane);
	EMISSION = lobby_glow * lit_lobby * (0.04 + 0.92 * harbor_night) * mix(0.55, 1.1, interior_grad);
}
