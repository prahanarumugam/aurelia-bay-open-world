shader_type spatial;
render_mode cull_back, diffuse_burley, specular_schlick_ggx;

uniform sampler2D tex_grass : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_sand : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_desert : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_rock : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D tex_urban : source_color, filter_linear_mipmap, repeat_enable;
uniform sampler2D norm_rock : hint_normal, filter_linear_mipmap, repeat_enable;

varying vec3 v_world_pos;
varying vec3 v_world_normal;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	float h = v_world_pos.y;
	float slope = 1.0 - clamp(v_world_normal.y, 0.0, 1.0);

	// Dual-scale world-space UVs to eliminate visible tiling
	vec2 uv_near = v_world_pos.xz * 0.045;
	vec2 uv_far  = v_world_pos.xz * 0.011;

	vec3 c_grass  = mix(texture(tex_grass, uv_near).rgb,  texture(tex_grass, uv_far).rgb,  0.42);
	vec3 c_sand   = mix(texture(tex_sand, uv_near).rgb,   texture(tex_sand, uv_far).rgb,   0.38);
	vec3 c_desert = mix(texture(tex_desert, uv_near).rgb, texture(tex_desert, uv_far).rgb, 0.45);
	vec3 c_rock   = mix(texture(tex_rock, uv_near).rgb,   texture(tex_rock, uv_far).rgb,   0.45);
	vec3 c_urban  = mix(texture(tex_urban, uv_near).rgb,  texture(tex_urban, uv_far).rgb,  0.35);
	vec3 c_forest = c_grass * vec3(0.58, 0.72, 0.56);
	vec3 c_snow   = vec3(0.84, 0.86, 0.90);

	// Base coastal elevation blend: Sand -> Grassland
	vec3 col = mix(c_sand, c_grass, smoothstep(2.5, 11.5, h));

	// Wet dark shoreline sand near sea level (y = 0)
	float wet = 1.0 - smoothstep(0.0, 2.6, abs(h));
	col = mix(col, col * 0.56, wet * 0.65);

	// Northeast desert region
	float desert_mask = smoothstep(1600.0, 3400.0, v_world_pos.x) * smoothstep(-400.0, -2400.0, v_world_pos.z);
	col = mix(col, c_desert, desert_mask * 0.94);

	// Forest belt on northern foothills
	float forest_mask = smoothstep(26.0, 88.0, h) * (1.0 - smoothstep(195.0, 320.0, h)) * (1.0 - desert_mask);
	col = mix(col, c_forest, forest_mask * 0.82);

	// Urban basin (Downtown / Skyscrapers / Airport / Industrial)
	float dt_mask = (1.0 - smoothstep(1550.0, 2150.0, abs(v_world_pos.x))) * smoothstep(-950.0, -250.0, v_world_pos.z) * (1.0 - smoothstep(1850.0, 2550.0, v_world_pos.z));
	float ap_mask = smoothstep(-6600.0, -6100.0, v_world_pos.x) * (1.0 - smoothstep(-2700.0, -2200.0, v_world_pos.x)) * smoothstep(-100.0, 300.0, v_world_pos.z) * (1.0 - smoothstep(2200.0, 2600.0, v_world_pos.z));
	float ind_mask = smoothstep(2500.0, 2900.0, v_world_pos.x) * (1.0 - smoothstep(6100.0, 6600.0, v_world_pos.x)) * smoothstep(500.0, 900.0, v_world_pos.z) * (1.0 - smoothstep(3200.0, 3700.0, v_world_pos.z));
	col = mix(col, c_urban * 0.72, clamp(dt_mask + ap_mask + ind_mask, 0.0, 1.0) * 0.88);

	// Steep rocky cliffs
	float rock_blend = smoothstep(0.18, 0.44, slope);
	col = mix(col, c_rock, rock_blend);

	// High mountain alpine snow dusting
	col = mix(col, c_snow, smoothstep(465.0, 565.0, h) * (1.0 - smoothstep(0.30, 0.55, slope)));

	ALBEDO = col;
	NORMAL_MAP = texture(norm_rock, uv_near).rgb;
	NORMAL_MAP_DEPTH = mix(0.28, 0.95, rock_blend);
	ROUGHNESS = mix(0.86, 0.52, wet * 0.8);
	METALLIC = 0.0;
}
