shader_type canvas_item;
render_mode unshaded;

// Knock out only the paper immediately under the engraved strokes.
// UVs belong to the original atlas. No opaque rectangular backing.
varying float opacity;
void vertex() {
	opacity = COLOR.a;
}

void fragment() {
	vec4 ink = texture(TEXTURE, UV);
	vec2 step_uv = 1.25 * fwidth(UV);
	float rim = 0.0;
	for (int i = 0; i < 8; i++) {
		float a = float(i) * 0.78539816;
		rim = max(rim, texture(TEXTURE, UV + vec2(cos(a), sin(a)) * step_uv).a);
	}
	float body = min(1.0, ink.a * 1.32);
	float white = min(rim * 1.5, 0.96) * (1.0 - body);
	float alpha = body + white;
	COLOR = vec4((ink.rgb * body + vec3(white)) / max(alpha, 0.001), alpha * opacity);
}
