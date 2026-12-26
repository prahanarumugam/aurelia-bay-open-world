shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;

uniform sampler2D grass : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D grass_rough : hint_roughness_r, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D sand_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D rock_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D pavement : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D pavement_normal : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D pavement_rough : hint_roughness_r, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool road_shoulder = false;

varying vec3 wp;
varying vec3 wn;

void vertex() {
	wp = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	wn = normalize(MODEL_NORMAL_MATRIX * NORMAL);
}

void fragment() {
	vec2 p = wp.xz;
	vec3 n = normalize(wn);
	mat2 rot37 = mat2(vec2(0.80, 0.60), vec2(-0.60, 0.80));
	vec2 p_rot = rot37 * p;

	float macro = 0.5 + 0.25 * sin(p.x * 0.009 + cos(p.y * 0.013)) * cos(p.y * 0.007)
		+ 0.25 * sin(p.x * 0.003 - p.y * 0.004);
	float patch = sin(p.x * 0.046 + cos(p.y * 0.029)) * sin(p.y * 0.041 + p.x * 0.016);
	float cam_dist = length(wp - CAMERA_POSITION_WORLD);
	float near_detail = 1.0 - smoothstep(40.0, 165.0, cam_dist);

	float urban = smoothstep(-810.0, -745.0, p.x) * (1.0 - smoothstep(1460.0, 1560.0, p.x))
		* (1.0 - smoothstep(1215.0, 1290.0, abs(p.y)));
	float suburban = smoothstep(720.0, 940.0, p.x);
	vec2 block = abs(mod(p + 62.5, 125.0) - 62.5);
	float min_block = min(block.x, block.y);
	float sidewalk = 1.0 - smoothstep(12.2, 16.0, min_block);
	float curb_ao = smoothstep(7.0, 11.4, min_block) * 0.28 + 0.72;
	float park = smoothstep(0.32, 0.68, patch) * (1.0 - sidewalk);
	float is_pave = max(urban * (1.0 - park * 0.44), urban * sidewalk);
	float garden = suburban * (1.0 - sidewalk);
	if (urban > 0.001) {
		is_pave *= (1.0 - garden);
	}

	float cliff_mix = smoothstep(0.06, 0.26, 1.0 - n.y);
	cliff_mix = max(cliff_mix, smoothstep(130.0, 460.0, wp.y) * (1.0 - smoothstep(0.32, 0.72, macro)) * 0.68);
	float coastal = 1.0 - smoothstep(3.0, 17.0, wp.y + patch * 2.8);
	float airfield = smoothstep(2300.0, 2360.0, p.x) * (1.0 - smoothstep(2870.0, 2930.0, p.x))
		* smoothstep(1600.0, 1680.0, p.y) * (1.0 - smoothstep(3800.0, 3870.0, p.y));

	vec3 col = vec3(0.0);
	float rough = 0.90;
	vec2 bump = vec2(0.0);

	// Branch texture fetches so Intel UHD skips unused biome layers!
	float need_natural = (1.0 - is_pave) * (1.0 - airfield);
	if (need_natural > 0.005 || road_shoulder) {
		vec3 lawn = texture(grass, p * 0.16).rgb;
		if (near_detail > 0.05) {
			lawn = mix(lawn, texture(grass, p_rot * 0.042).rgb, 0.44);
		}
		lawn *= mix(vec3(0.54, 0.52, 0.31), vec3(0.70, 0.82, 0.50), macro);
		vec2 g_n = near_detail > 0.05 ? (texture(grass_normal, p * 0.16).rg * 2.0 - 1.0) * 0.45 : vec2(0.0);
		float g_r = near_detail > 0.05 ? clamp(texture(grass_rough, p * 0.16).r, 0.82, 0.96) : 0.91;

		col = lawn;
		rough = g_r;
		bump = g_n;

		if (coastal > 0.005 && !road_shoulder) {
			float wet_shore = 1.0 - smoothstep(0.0, 2.8, wp.y);
			vec3 beach = texture(sand, p * 0.22).rgb * mix(vec3(1.0, 0.96, 0.88), vec3(0.54, 0.48, 0.40), wet_shore);
			vec2 s_n = near_detail > 0.05 ? (texture(sand_normal, p * 0.22).rg * 2.0 - 1.0) * 0.52 : vec2(0.0);
			col = mix(col, beach, coastal);
			rough = mix(rough, mix(0.88, 0.36, wet_shore), coastal);
			bump = mix(bump, s_n, coastal);
		}

		if (cliff_mix > 0.005 || road_shoulder) {
			vec3 cliff = texture(rock, p * 0.13).rgb;
			float strata = 0.84 + 0.16 * sin(wp.y * 0.55);
			cliff *= strata * vec3(0.90, 0.86, 0.80);
			vec2 r_n = near_detail > 0.05 ? (texture(rock_normal, p * 0.13).rg * 2.0 - 1.0) * 1.1 : vec2(0.0);
			if (road_shoulder) {
				float sh_mix = smoothstep(0.60, 0.94, n.y);
				col = mix(cliff, lawn, sh_mix);
				bump = mix(r_n, g_n, sh_mix);
				rough = mix(0.86, 0.92, sh_mix);
			} else {
				col = mix(col, cliff, cliff_mix);
				rough = mix(rough, 0.86, cliff_mix);
				bump = mix(bump, r_n, cliff_mix);
			}
		}
	}

	if (!road_shoulder && (is_pave > 0.005 || airfield > 0.005)) {
		vec2 pave_uv = p * 0.28;
		vec3 stone_raw = texture(pavement, pave_uv).rgb;
		float luma_s = dot(stone_raw, vec3(0.299, 0.587, 0.114));
		if (is_pave > 0.005) {
			float grime = 0.86 + 0.14 * sin(p.x * 0.11 + cos(p.y * 0.09)) * cos(p.y * 0.13);
			vec3 stone = mix(vec3(luma_s), stone_raw, 0.42) * vec3(0.92, 0.91, 0.88) * grime * curb_ao;
			float stone_r = near_detail > 0.05 ? clamp(mix(0.68, 0.94, texture(pavement_rough, pave_uv).r), 0.62, 0.95) : 0.84;
			vec2 st_n = near_detail > 0.05 ? (texture(pavement_normal, pave_uv).rg * 2.0 - 1.0) * 0.62 : vec2(0.0);
			col = mix(col, stone, is_pave);
			rough = mix(rough, stone_r, is_pave);
			bump = mix(bump, st_n, is_pave);
		}
		if (airfield > 0.005) {
			vec3 apron = mix(vec3(luma_s), stone_raw, 0.25) * vec3(0.34, 0.36, 0.38);
			col = mix(col, apron, airfield);
			rough = mix(rough, 0.78, airfield);
		}
	}

	vec3 n_ws = near_detail > 0.02 ? normalize(n + vec3(bump.x, 0.0, bump.y) * 0.45 * near_detail) : n;
	ALBEDO = col;
	ROUGHNESS = rough;
	SPECULAR = mix(0.28, 0.42, is_pave);
	NORMAL = normalize((VIEW_MATRIX * vec4(n_ws, 0.0)).xyz);
}
