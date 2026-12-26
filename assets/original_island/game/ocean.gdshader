shader_type spatial;
render_mode cull_disabled;

uniform vec3 deep : source_color = vec3(0.012, 0.11, 0.17);
uniform vec3 shallow : source_color = vec3(0.04, 0.30, 0.34);
uniform sampler2D waves : hint_normal, repeat_enable, filter_linear_mipmap;
varying vec3 world_pos;

void vertex() { world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 a = world_pos.xz / 41.0 + TIME * vec2(0.021, 0.013);
	vec2 b = world_pos.xz / 17.0 - TIME * vec2(0.017, 0.029);
	NORMAL_MAP = (texture(waves, a).rgb + texture(waves, b).rgb) * 0.5;
	NORMAL_MAP_DEPTH = 0.9;
	float facing = clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = mix(shallow, deep, sqrt(facing));
	ROUGHNESS = 0.06;
	METALLIC = 0.25;
	SPECULAR = 0.6;
}
