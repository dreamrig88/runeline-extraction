shader_type canvas_item;
render_mode unshaded;

uniform sampler2D paper : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D wash : repeat_enable, filter_linear;
uniform float print_phase;
uniform float front;
uniform vec2 start_uv;
uniform vec2 end_uv;

// A blue field prints as empty paper with an inked boundary. Keep the fine
// hatched marks in the original whale. Break up large areas of solid black.
float engraving(vec2 px, vec3 base, vec2 step_uv, vec2 point) {
	vec3 dx = texture(paper, px + vec2(step_uv.x, 0.0)).rgb -
			  texture(paper, px - vec2(step_uv.x, 0.0)).rgb;
	vec3 dy = texture(paper, px + vec2(0.0, step_uv.y)).rgb -
			  texture(paper, px - vec2(0.0, step_uv.y)).rgb;
	float edge = smoothstep(0.08, 0.88, max(length(dx), length(dy)));
	float darkness = 1.0 - max(base.r, max(base.g, base.b));
	float hatch = smoothstep(0.33, 0.98, sin(dot(point, vec2(1.14, 0.66))));
	float detail = smoothstep(0.1, 0.97, darkness) * (0.2 + hatch * 0.7);
	return 1.0 - max(detail, edge * 0.91);
}

void fragment() {
	vec2 uv = SCREEN_UV;
	vec3 source = texture(paper, uv).rgb;
	vec2 axis = (end_uv - start_uv) / SCREEN_PIXEL_SIZE;
	vec2 offset = (uv - start_uv) / SCREEN_PIXEL_SIZE;
	float along = dot(offset, axis) / max(dot(axis, axis), 1.0);
	float grain = texture(wash, uv * vec2(1.4, 1.0)).r - 0.5;
	float field = clamp(along + 0.14 * grain, 0.0, 1.0);
	float etch = smoothstep(field - 0.25, field + 0.25, print_phase);
	float line = engraving(uv, source, SCREEN_PIXEL_SIZE * 0.85, FRAGCOORD.xy);
	float separation = abs(offset.x * axis.y - offset.y * axis.x) / max(dot(axis, axis), 1.0);
	float dist = clamp(along + 0.38 * separation + grain * 0.055, 0.0, 1.0);
	float color = smoothstep(dist - 0.075, dist + 0.065, front);
	COLOR = vec4(mix(vec3(mix(1.0, line, etch)), source, color), 1.0);
}
