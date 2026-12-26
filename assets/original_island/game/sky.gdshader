shader_type sky;

uniform float day : hint_range(0.0, 1.0) = 1.0;

float hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float value(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}
float clouds(vec2 p) {
	float sum = 0.0, amp = 0.5;
	for (int i = 0; i < 5; i++) { sum += value(p) * amp; p *= 2.1; amp *= 0.5; }
	return sum;
}

void sky() {
	float up = max(EYEDIR.y, 0.0);
	vec3 col = mix(vec3(0.66, 0.77, 0.90), vec3(0.11, 0.31, 0.70), pow(up, 0.55));
	if (EYEDIR.y > 0.01 && !AT_CUBEMAP_PASS) {
		vec2 uv = EYEDIR.xz / (EYEDIR.y + 0.12) * 1.4 + TIME * 0.004;
		float c = smoothstep(0.48, 0.80, clouds(uv));
		col = mix(col, vec3(1.0, 0.98, 0.95), c * smoothstep(0.0, 0.18, up));
	}
	if (LIGHT0_ENABLED) {
		float sun = max(dot(EYEDIR, LIGHT0_DIRECTION), 0.0);
		col += LIGHT0_COLOR * (pow(sun, 2000.0) * 18.0 + pow(sun, 12.0) * 0.18);
		col = mix(col, col * vec3(1.25, 0.8, 0.6), (1.0 - day) * (1.0 - up));
	}
	col *= mix(0.04, 1.0, day);
	COLOR = col;
}
