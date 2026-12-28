shader_type canvas_item;
render_mode unshaded;

uniform float elapsed = 0.0;
uniform vec2 aperture_center = vec2(0.7375, 0.4236);
uniform vec2 viewport_size = vec2(1280.0, 720.0);

// A03 plate coordinates default to the unlocked 3x3 grid at 1280×720.
void fragment() {
	vec2 vp = max(viewport_size, vec2(1.0));
	vec2 offset = abs((UV - aperture_center) * vp);
	vec2 far_corner = max(aperture_center * vp, (vec2(1.0) - aperture_center) * vp);
	float max_radius = max(far_corner.x, far_corner.y) + 26.0;
	float t = smoothstep(2.17, 2.50, elapsed);
	float distance_to_square = max(offset.x, offset.y);
	float radius = mix(-12.0, max_radius, 1.0 - pow(1.0 - t, 1.7));
	float rim = smoothstep(radius - 8.0, radius + 8.0, distance_to_square);
	float edge = 1.0 - smoothstep(0.0, 2.0, abs(distance_to_square - radius - 7.0));
	COLOR.rgb = mix(COLOR.rgb, vec3(0.80, 0.87, 1.0), edge * 0.72);
	COLOR.a *= rim * smoothstep(0.015, 0.19, elapsed);
}
