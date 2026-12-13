shader_type canvas_item;

// Whisper-light analog print paper texture & ultra-clean edge framing. Keeps UI razor-sharp.
uniform vec4 edge_tint : source_color = vec4(0.06, 0.07, 0.10, 0.12);

void fragment() {
	vec2 centered = UV - vec2(0.5, 0.5);
	float dist = length(centered * vec2(1.02, 1.08));
	float vig = smoothstep(0.62, 0.98, dist);
	COLOR = vec4(edge_tint.rgb, vig * edge_tint.a);
}
