shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform vec3 shallow_color : source_color = vec3(0.12, 0.34, 0.37);
uniform vec3 deep_color : source_color = vec3(0.035, 0.14, 0.20);

varying vec3 v_world_pos;

void vertex() {
	vec3 wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	float wave = sin(wp.x * 0.035 + TIME * 1.1) * 0.35 + cos(wp.z * 0.028 + TIME * 0.85) * 0.25;
	VERTEX.y += wave;
	v_world_pos = wp;
}

void fragment() {
	vec2 p = v_world_pos.xz;
	float a = dot(p, vec2(0.17, 0.21)) - TIME * 0.82;
	float b = dot(p, vec2(-0.42, 0.34)) + TIME * 1.19;
	float c = dot(p, vec2(1.24, 0.88)) + TIME * 1.58;
	float dx = cos(a) * 0.15 - cos(b) * 0.09 + cos(c) * 0.031;
	float dz = cos(a) * 0.18 + cos(b) * 0.07 + cos(c) * 0.042;
	NORMAL = normalize((VIEW_MATRIX * vec4(-dx, 1.0, -dz, 0.0)).xyz);
	float fresnel = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 4.0);
	ALBEDO = mix(deep_color, shallow_color, clamp(fresnel * 0.85 + sin(a) * 0.065, 0.0, 1.0));
	ROUGHNESS = 0.19 + 0.06 * (1.0 - fresnel);
	METALLIC = 0.05;
	SPECULAR = 0.67;
}
