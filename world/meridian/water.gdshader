shader_type spatial;
render_mode cull_disabled, diffuse_burley, specular_schlick_ggx;

varying vec2 p;
varying vec3 wp;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	p = wp.xz;
}

void fragment() {
	float t = TIME;
	float a = dot(p, vec2(0.14, 0.24)) - t * 0.82;
	float b = dot(p, vec2(-0.37, 0.29)) + t * 1.15;
	float c = dot(p, vec2(0.84, 1.12)) - t * 1.62;
	float d = dot(p, vec2(-1.62, 0.95)) + t * 2.15;
	float e = dot(p, vec2(2.45, -1.85)) - t * 2.75;

	float dx = cos(a) * 0.12 + cos(b) * 0.075 + cos(c) * 0.045 + cos(d) * 0.025 + cos(e) * 0.015;
	float dz = sin(a) * 0.10 + cos(b) * 0.055 + cos(c) * 0.052 + sin(d) * 0.028 + cos(e) * 0.014;
	vec3 n_ws = normalize(vec3(dx, 1.0, dz));
	NORMAL = normalize((VIEW_MATRIX * vec4(n_ws, 0.0)).xyz);

	float ndv = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float fresnel = pow(1.0 - ndv, 4.2);

	vec3 deep_col = vec3(0.012, 0.068, 0.125);
	vec3 shallow_col = vec3(0.055, 0.255, 0.295);
	float crest = smoothstep(0.45, 0.95, sin(a) * 0.5 + sin(b) * 0.35 + sin(c) * 0.25);

	ALBEDO = mix(deep_col, shallow_col, clamp(fresnel * 0.88 + crest * 0.24, 0.0, 1.0));
	ROUGHNESS = mix(0.11, 0.045, fresnel);
	METALLIC = 0.08;
	SPECULAR = 0.90;
}
