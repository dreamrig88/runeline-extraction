shader_type canvas_item;
render_mode unshaded;

uniform sampler2D paper : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D wash : repeat_enable, filter_linear;
uniform sampler2D flow : repeat_enable, filter_linear;
uniform float print_phase;
uniform float front;
uniform vec2 start_uv;
uniform vec2 end_uv;

// Risograph archival micro-stipple: breaks solid blacks with fine cotton-rag
// paper tooth instead of linear sin() hatching or low-frequency cloudy blotches.
float engraving(vec2 uv, vec3 base, vec2 step_uv, float paper_tooth, float fine_grain) {
	vec3 dx = texture(paper, uv + vec2(step_uv.x, 0.0)).rgb -
			  texture(paper, uv - vec2(step_uv.x, 0.0)).rgb;
	vec3 dy = texture(paper, uv + vec2(0.0, step_uv.y)).rgb -
			  texture(paper, uv - vec2(0.0, step_uv.y)).rgb;
	float edge = smoothstep(0.07, 0.82, max(length(dx), length(dy)));
	float darkness = 1.0 - max(base.r, max(base.g, base.b));
	float grain_mix = (paper_tooth - 0.5) * 0.24 + (fine_grain - 0.5) * 0.34;
	float stipple = smoothstep(0.24, 0.86, darkness * 0.96 + grain_mix);
	float detail = smoothstep(0.08, 0.92, darkness) * (0.48 + 0.46 * stipple);
	return 1.0 - max(detail, edge * 0.92);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 source = texture(paper, uv).rgb;
	vec2 axis = (end_uv - start_uv) / SCREEN_PIXEL_SIZE;
	vec2 offset = (uv - start_uv) / SCREEN_PIXEL_SIZE;
	float axis_len2 = max(dot(axis, axis), 1.0);
	float along = dot(offset, axis) / axis_len2;
	float separation = abs(offset.x * axis.y - offset.y * axis.x) / axis_len2;

	// Two-octave domain-warped UV advection for organic ink-bleed edge breakup.
	vec2 warp_a = texture(flow, uv * vec2(0.85, 0.65) + vec2(0.11, -0.07)).rg - 0.5;
	vec2 warp_b = texture(flow, uv * vec2(1.95, 1.55) - warp_a * 0.24).rg - 0.5;
	vec2 bleed_uv = uv + warp_a * 0.065 + warp_b * 0.032;

	float coarse_wash = texture(wash, bleed_uv * vec2(1.15, 0.90)).r;
	float mid_wash = texture(wash, bleed_uv * vec2(2.60, 2.10) + vec2(0.37, 0.19)).r;
	float paper_tooth = texture(wash, uv * vec2(11.0, 7.2) + warp_b * 0.05).r;
	float fine_grain = texture(wash, uv * vec2(19.5, 13.0) + vec2(0.23, 0.61)).r;
	float bleed = (coarse_wash * 0.55 + mid_wash * 0.30 + paper_tooth * 0.15) - 0.5;

	float field = clamp(along + 0.22 * bleed, 0.0, 1.0);
	float etch = smoothstep(field - 0.22, field + 0.24, print_phase);
	float line = engraving(uv, source, SCREEN_PIXEL_SIZE * 0.85, paper_tooth, fine_grain);

	float dist = clamp(along + 0.34 * separation + bleed * 0.18, 0.0, 1.0);
	float color_mask = smoothstep(dist - 0.12, dist + 0.14, front);
	float wet_rim = smoothstep(dist - 0.16, dist - 0.02, front) * (1.0 - smoothstep(dist - 0.02, dist + 0.12, front));

	vec3 paper_tone = vec3(0.972, 0.976, 0.965);
	vec3 ink_tone = vec3(0.068, 0.102, 0.185);
	vec3 etched = mix(paper_tone, mix(ink_tone, paper_tone, line), etch);
	vec3 frost_rim = mix(etched, vec3(0.863, 0.910, 1.0), wet_rim * 0.36 * (0.5 + coarse_wash));
	COLOR = vec4(mix(frost_rim, source, color_mask), 1.0);
}
