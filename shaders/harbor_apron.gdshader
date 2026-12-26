shader_type spatial;
render_mode diffuse_burley;

uniform sampler2D tarmac : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float core_half = 170.0;
uniform float edge = 260.0;
varying vec2 world_xz;

float stripe(float distance, float width) {
	return 1.0 - smoothstep(width, width + max(fwidth(distance), 0.017), abs(distance));
}

float patch_noise(vec2 p) {
	vec2 cell = floor(p);
	vec2 t = fract(p);
	t = t * t * (3.0 - 2.0 * t);
	vec4 corner = fract(sin(vec4(dot(cell, vec2(127.1, 311.7)))
		+ vec4(0.0, 127.1, 311.7, 438.8)) * 43758.5453);
	return mix(mix(corner.x, corner.y, t.x), mix(corner.z, corner.w, t.x), t.y);
}

void vertex() {
	world_xz = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 p = world_xz;
	vec2 absolute = abs(p);
	float radius = max(absolute.x, absolute.y);
	float along = absolute.x > absolute.y ? p.y : p.x;
	float ring = core_half + 17.6;
	float distance = radius - ring;
	float weather = sin(p.x * 0.30 + cos(p.y * 0.26)) * cos(p.y * 0.31);
	vec3 pavement = texture(tarmac, p * 0.44).rgb * vec3(0.68, 0.66, 0.62);
	vec3 lawn = texture(grass, p * 0.18).rgb * vec3(1.04, 0.88, 0.73);
	lawn = mix(lawn, vec3(dot(lawn, vec3(0.2126, 0.7152, 0.0722))), 0.33);
	vec3 dirt = texture(sand, p * 0.28).rgb * vec3(0.62, 0.58, 0.52);
	float landscaping = smoothstep(core_half - 2.0, core_half + 10.0, radius + weather);
	float grass_blend = smoothstep(0.28, 0.73,
		patch_noise(p * 0.047) * 0.72 + patch_noise(p * 0.19) * 0.28);
	lawn = mix(dirt, lawn, grass_blend);
	lawn = mix(lawn, dirt, smoothstep(edge - 9.0, edge - 2.0, radius));
	float ring_road = 1.0 - smoothstep(5.4, 6.1, abs(distance));
	float access = (1.0 - smoothstep(6.0, 7.0, min(absolute.x, absolute.y))) * smoothstep(core_half - 3.0, core_half + 2.0, radius);
	float land = landscaping * (1.0 - max(ring_road, access));
	float marks = stripe(abs(distance) - 5.0, 0.07);
	marks += stripe(distance, 0.077) * (1.0 - smoothstep(2.6, 2.8, mod(along + 128.0, 7.8)));
	marks *= 1.0 - smoothstep(0.58, 0.98, access);
	vec2 lot = p - vec2(82.0, core_half + 48.0);
	float parking = (1.0 - smoothstep(25.0, 26.0, abs(lot.x))) * (1.0 - smoothstep(13.0, 14.0, abs(lot.y)));
	float stalls = stripe(mod(lot.x + 25.0, 3.1) - 1.55, 0.058)
		* smoothstep(6.0, 6.2, abs(lot.y)) * (1.0 - smoothstep(11.2, 11.4, abs(lot.y)));
	marks = max(marks, max(stalls, stripe(abs(lot.y) - 11.25, 0.065)) * parking);
	ALBEDO = mix(mix(pavement, lawn, land * (1.0 - parking)),
		vec3(0.45, 0.43, 0.35), clamp(marks, 0.0, 1.0) * 0.75);
	SPECULAR = 0.22;
	ROUGHNESS = mix(0.86, 0.96, land);
}
