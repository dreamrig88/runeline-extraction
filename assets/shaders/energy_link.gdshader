shader_type canvas_item;

// Animated gilded/crimson rune energy flow shader for DAG grid connections.
uniform vec4 beam_color : source_color = vec4(0.88, 0.68, 0.30, 0.92);
uniform vec4 pulse_color : source_color = vec4(1.0, 0.94, 0.72, 1.0);
uniform float flow_speed = 2.4;
uniform float pulse_density = 4.5;
uniform float is_preview = 0.0;

void fragment() {
	float pulse = 0.5 + 0.5 * sin(UV.x * pulse_density * 6.28318 - TIME * flow_speed * 6.28318);
	float core = smoothstep(0.5, 0.08, abs(UV.y - 0.5));
	float dash = 1.0;
	if (is_preview > 0.5) {
		dash = step(0.35, fract(UV.x * 6.0 - TIME * 1.8));
	}
	vec4 col = mix(beam_color, pulse_color, pow(pulse, 2.2) * 0.75);
	col.a *= core * (0.58 + 0.42 * pulse) * dash;
	COLOR = col;
}
