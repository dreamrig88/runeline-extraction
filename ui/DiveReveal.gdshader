shader_type canvas_item;
render_mode unshaded;

uniform float elapsed = 0.0;

// A03 plate coordinates match the unlocked 3x3 grid at 1280×720.
void fragment() {
	vec2 offset = abs(UV * vec2(1280.0, 720.0) - vec2(944.0, 305.0));
	float t = smoothstep(2.17, 2.50, elapsed);
	float distance_to_square = max(offset.x, offset.y);
	float radius = mix(-12.0, 970.0, 1.0 - pow(1.0 - t, 1.7));
	float rim = smoothstep(radius - 8.0, radius + 8.0, distance_to_square);
	float edge = 1.0 - smoothstep(0.0, 2.0, abs(distance_to_square - radius - 7.0));
	COLOR.rgb = mix(COLOR.rgb, vec3(0.80, 0.87, 1.0), edge * 0.72);
	COLOR.a *= rim * smoothstep(0.015, 0.19, elapsed);
}
