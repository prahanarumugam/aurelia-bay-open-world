shader_type spatial;
render_mode diffuse_burley;

uniform sampler2D city_atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D asphalt_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asphalt_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asphalt_roughness : hint_roughness_r, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D asphalt_macro : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
global uniform float harbor_night;

varying vec3 world_position;

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 atlas = texture(city_atlas, UV).rgb;
	vec2 world_xz = world_position.xz;
	vec2 detail_uv = world_xz * 0.52;
	vec3 grit = texture(asphalt_color, detail_uv).rgb;
	vec3 seams = texture(asphalt_macro, world_xz * 0.034).rgb;
	float luminance = dot(grit, vec3(0.2126, 0.7152, 0.0722));
	vec3 asphalt = mix(grit, vec3(luminance), 0.79) * vec3(0.75, 0.73, 0.68);
	asphalt *= mix(0.85, 1.16, smoothstep(0.045, 0.23, seams.r));
	float grass = smoothstep(0.025, 0.075, atlas.g - atlas.r);
	vec3 verge = texture(grass_color, world_xz * 0.31).rgb * vec3(1.2, 0.77, 1.42);
	float coarse = sin(world_xz.x * 0.34 + sin(world_xz.y * 0.14))
		* sin(world_xz.y * 0.43 + cos(world_xz.x * 0.22));
	float weathering = smoothstep(0.09, 0.76, coarse);
	float paint = smoothstep(0.19, 0.64, min(atlas.r, min(atlas.g, atlas.b))) * (1.0 - grass);
	float aggregate = texture(asphalt_roughness, detail_uv).r;
	ALBEDO = mix(asphalt * mix(1.0, 0.87, weathering), verge, grass);
	ALBEDO = mix(ALBEDO, vec3(0.55, 0.51, 0.41) * mix(0.64, 1.0, aggregate), paint);
	float polished = smoothstep(0.62, 0.94, weathering) * (1.0 - paint) * (1.0 - grass);
	ROUGHNESS = mix(mix(aggregate, 0.38, polished * (0.48 + 0.30 * harbor_night)), 0.93, max(paint, grass));
	SPECULAR = mix(0.25, 0.44, polished) * (1.0 - grass);

	vec2 grain = texture(asphalt_normal, detail_uv).rg * 2.0 - 1.0;
	grain *= 0.40 * (1.0 - 0.75 * grass);
	NORMAL = normalize((VIEW_MATRIX * vec4(grain.x, 1.0, -grain.y, 0.0)).xyz);
}
