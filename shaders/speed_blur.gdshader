shader_type canvas_item;

// Single-pass arcade radial speed blur (ported from KTM Free World).
// Only active while driving at high speed on MEDIUM/HIGH graphics presets.
uniform sampler2D screen_tex : hint_screen_texture, filter_linear;
uniform float amount : hint_range(0.0, 1.0) = 0.0;
uniform vec2 center = vec2(0.5, 0.5);

const int SAMPLES = 8;

void fragment() {
	vec2 uv = SCREEN_UV;
	vec2 dir = uv - center;
	vec3 col = vec3(0.0);
	float total = 0.0;
	for (int i = 0; i < SAMPLES; i++) {
		float t = float(i) / float(SAMPLES - 1) - 0.5;
		float w = 1.0 - abs(t) * 2.0;
		vec2 sample_uv = uv - dir * t * amount * 0.10;
		col += textureLod(screen_tex, sample_uv, 0.0).rgb * w;
		total += w;
	}
	col /= max(total, 0.0001);
	COLOR = vec4(col, 1.0);
}
