shader_type canvas_item;
render_mode unshaded;

// Keep the AE composition locked to the film gate. The oblique bands are
// light through water, modulated by two filtered scans of a texture.
uniform sampler2D current : repeat_enable, filter_linear;
uniform float phase = 0.0;
uniform float strength = 0.0;
uniform float rail = 0.0;
uniform float edge = 0.0;
uniform bool daylight = false;
uniform vec2 glance = vec2(0.0);
void fragment() {
	vec2 p = UV;
	float t = phase;
	float a = texture(current, p * vec2(0.64, 0.31) + t * vec2(0.016, -0.009)).r;
	float b = texture(current, p.yx * vec2(0.49, 1.16) - t * vec2(0.02, 0.011)).g;
	float x = p.x + p.y * 0.19 + (a - b) * 0.089 - glance.x * 0.044;
	float beam = exp(-abs(x - (0.51 + 0.37 * sin(t * 0.54))) * 23.0);
	float film = 0.5 + 0.5 * cos(8.0 * x + a * 3.0 - t * 0.73);
	vec3 col = COLOR.rgb;
	float y = dot(col,vec3(0.299, 0.587, 0.114));
	vec3 gleam = vec3(1.0,0.77,0.48) * (0.022 + y * 0.35) * beam;
	if (daylight) {
		float mask = (1.0 - smoothstep(0.51,0.71,p.x)) * (1.0 - smoothstep(0.32,1.0,p.y));
		col += strength * mask * (vec3(0.35,0.71,1.0) * (0.062 * film + 0.17 * beam) + 0.23 * gleam);
		float bottom = smoothstep(0.74, 1.0, p.y) * (1.0 - smoothstep(0.20, 0.46, p.x));
		float top = 1.0 - smoothstep(0.04, 0.16, p.y);
		float veil = max((top * 0.76 + bottom * 0.88) * rail, edge * (1.0 - smoothstep(0.0, 0.125, min(p.y,1.0-p.y))));
		col = mix(col, vec3(0.937,0.949,0.965), veil);
	} else {
		col += strength * (gleam + vec3(0.034,0.05,0.087) * film * smoothstep(0.43,0.72,p.x));
	}
	COLOR.rgb = col;
}
