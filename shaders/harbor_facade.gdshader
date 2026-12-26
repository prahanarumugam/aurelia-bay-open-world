shader_type spatial;
render_mode diffuse_burley;

uniform sampler2D window_atlas : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D masonry_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D masonry_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D masonry_roughness : hint_roughness_r, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D roof_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D panel_color : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D panel_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D panel_roughness : hint_roughness_r, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool has_window_atlas = true;
global uniform float harbor_night;

varying vec3 world_position;
varying vec3 world_normal;

float variation(vec2 cell) {
	return fract(sin(dot(cell, vec2(127.1, 311.7))) * 43758.5453);
}

void vertex() {
	world_position = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	world_normal = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec3 n = normalize(world_normal);
	vec2 horizontal = n.xz / max(length(n.xz), 0.001);
	vec2 wall_tangent = vec2(horizontal.y, -horizontal.x);
	float along = dot(world_position.xz, wall_tangent);
	vec2 wall_position = vec2(along, world_position.y);
	vec2 masonry_uv = wall_position * (has_window_atlas ? 0.43 : 0.38);
	float base = 1.0 - smoothstep(0.7, 3.0, world_position.y);
	vec3 wall = texture(masonry_color, masonry_uv).rgb;
	float panels = float(has_window_atlas) * smoothstep(-8.0, 12.0, world_position.x + world_position.z);
	wall = mix(wall, texture(panel_color, wall_position * 0.34).rgb, panels);
	float plane = dot(world_position.xz, horizontal);
	float building_tint = variation(vec2(floor(plane / 8.0), horizontal.x));
	wall *= mix(vec3(0.60, 0.53, 0.43), vec3(0.95, 0.85, 0.69), building_tint * 0.54 + 0.28);
	float runoff = sin(along * 2.4 + sin(along * 0.97)) * sin(along * 0.43 - world_position.y * 0.03);
	wall *= mix(0.87, 1.0, smoothstep(-0.7, 0.35, runoff)) * mix(1.0, 0.62, base);

	vec2 grid = has_window_atlas ? (UV - vec2(0.156, 0.084)) / vec2(0.140, 0.092)
		: (wall_position - vec2(0.4, 1.86)) / vec2(2.65, 3.1);
	vec2 cell = abs(fract(grid + 0.5) - 0.5);
	vec2 aa = max(fwidth(grid), vec2(0.004));
	float window = smoothstep(0.31, 0.78, texture(window_atlas, UV).r);
	float width = 0.33;
	float height = 0.16;
	if (!has_window_atlas) {
		width = 0.29;
		height = 0.295;
		window = (1.0 - smoothstep(width - aa.x, width + aa.x, cell.x))
			* (1.0 - smoothstep(height - aa.y, height + aa.y, cell.y));
	}

	float sill = smoothstep(height - 0.04 - aa.y, height - 0.04 + aa.y, cell.y);
	float jamb = smoothstep(width - 0.05 - aa.x, width - 0.05 + aa.x, cell.x);
	float mullion = 1.0 - smoothstep(0.016, 0.016 + aa.x, cell.x);
	float frame = max(max(sill, jamb), mullion) * (1.0 - smoothstep(0.07, 0.37, max(aa.x, aa.y)));
	float shade = variation(floor(grid + 0.5) + vec2(floor(along * 0.13), 0.0));
	float top_to_bottom = fract(grid.y + 0.5);
	vec3 glass = mix(vec3(0.030, 0.050, 0.057), vec3(0.122, 0.163, 0.163), top_to_bottom * 0.65 + shade * 0.35);
	float lit = step(mix(0.93, 0.68, harbor_night), shade);
	float grazing = pow(1.0 - clamp(dot(normalize(NORMAL), VIEW), 0.0, 1.0), 3.0);
	glass = mix(glass, vec3(0.12, 0.17, 0.19), grazing * 0.57);
	glass = mix(glass, wall * 0.78, frame);

	float roof = smoothstep(0.45, 0.78, abs(n.y));
	window *= 1.0 - roof;
	vec3 roofing = texture(roof_color, world_position.xz * 0.41).rgb * vec3(0.76, 0.72, 0.62);
	ALBEDO = mix(mix(wall, glass, window), roofing, roof);
	float wall_rough = mix(texture(masonry_roughness, masonry_uv).r,
		texture(panel_roughness, wall_position * 0.34).r, panels);
	ROUGHNESS = mix(wall_rough, 0.22 + 0.31 * frame, window);
	ROUGHNESS = mix(ROUGHNESS, 0.87, roof);
	SPECULAR = mix(0.25, 0.44, window);
	METALLIC = 0.14 * window * (1.0 - frame);
	vec3 interior = mix(vec3(1.0, 0.54, 0.19), vec3(0.63, 0.79, 1.0), step(0.89, shade) * 0.75);
	EMISSION = interior * (0.91 * harbor_night) * window * (1.0 - frame) * lit * mix(0.55, 1.0, top_to_bottom);

	vec2 wall_normal = mix(texture(masonry_normal, masonry_uv).rg,
		texture(panel_normal, wall_position * 0.34).rg, panels);
	vec2 bump = (wall_normal * 2.0 - 1.0) * 0.43 * (1.0 - max(roof, window));
	vec3 tangent = vec3(wall_tangent.x, 0.0, wall_tangent.y);
	vec3 bumped = n + tangent * bump.x - vec3(0.0, bump.y, 0.0);
	NORMAL = normalize((VIEW_MATRIX * vec4(bumped, 0.0)).xyz);
}
