shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled;

global uniform float harbor_night;
uniform vec4 halo_color : source_color = vec4(1.0, 0.78, 0.48, 1.0);
uniform float halo_strength = 0.75;

void vertex() {
	// Camera-facing billboard quad anchored at instance origin
	vec3 cam_right = INV_VIEW_MATRIX[0].xyz;
	vec3 cam_up = INV_VIEW_MATRIX[1].xyz;
	vec3 world_pos = (MODEL_MATRIX * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
	float scale = length(MODEL_MATRIX[0].xyz);
	vec3 displaced = world_pos + (cam_right * VERTEX.x + cam_up * VERTEX.y) * scale;
	POSITION = PROJECTION_MATRIX * VIEW_MATRIX * vec4(displaced, 1.0);
}

void fragment() {
	vec2 d = UV * 2.0 - 1.0;
	float r = length(d);
	float core = exp(-r * r * 14.0);
	float haze = exp(-r * r * 3.2) * 0.34;
	float alpha = clamp((core + haze) * smoothstep(1.0, 0.25, r), 0.0, 1.0);
	float fade = smoothstep(0.08, 0.45, harbor_night);
	ALBEDO = halo_color.rgb * alpha * halo_strength * fade * 1.65;
	ALPHA = alpha * fade;
}
