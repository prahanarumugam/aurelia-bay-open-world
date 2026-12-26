shader_type spatial;
render_mode diffuse_burley;

uniform sampler2D sand : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;

varying vec3 world_pos;
varying vec3 world_normal;

void vertex() {
	world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec2 uv = world_pos.xz;
	float elevation = world_pos.y;
	float slope = 1.0 - world_normal.y;
	float damp = 1.0 - smoothstep(-1.5, 1.9, elevation);
	float cliffs = smoothstep(0.08, 0.30, slope);
	float growth = smoothstep(2.4, 9.5, elevation + sin(uv.x * 0.13) * sin(uv.y * 0.09) * 1.9);
	vec3 beach = texture(sand, uv * 0.25).rgb * mix(1.0, 0.62, damp);
	vec3 scrub = texture(grass, uv * 0.18).rgb * vec3(1.21, 0.84, 0.96);
	vec3 stone = texture(rock, uv * 0.20).rgb;
	ALBEDO = mix(mix(beach, scrub, growth), stone, cliffs);
	ROUGHNESS = mix(0.94, 0.69, damp);
	vec2 detail = texture(rock_normal, uv * 0.20).rg * 2.0 - 1.0;
	vec3 n = normalize(world_normal + vec3(detail.x, 0.0, -detail.y) * (0.10 + 0.24 * cliffs));
	NORMAL = normalize((VIEW_MATRIX * vec4(n, 0.0)).xyz);
}
