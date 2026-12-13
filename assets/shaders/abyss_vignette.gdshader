shader_type canvas_item;

// Global dark gilded alchemy atmosphere vignette + subtle crimson ember mist.
// Unifies all art assets and UI panels into one cohesive painterly color grade.
uniform vec4 vignette_color : source_color = vec4(0.04, 0.025, 0.055, 0.72);
uniform vec4 ember_tint : source_color = vec4(0.82, 0.55, 0.22, 0.07);
uniform float vignette_strength = 0.78;
uniform float breath_speed = 0.45;

void fragment() {
	vec2 centered = UV - vec2(0.5, 0.46);
	float dist = length(centered * vec2(1.15, 1.0));
	float vig = smoothstep(0.34, 0.88, dist) * vignette_strength;
	float mist = 0.5 + 0.5 * sin(UV.y * 5.0 - TIME * breath_speed + sin(UV.x * 3.0 + TIME * 0.3));
	vec3 rgb = mix(ember_tint.rgb, vignette_color.rgb, clamp(vig, 0.0, 1.0));
	float alpha = clamp(vig * vignette_color.a + mist * ember_tint.a * (1.0 - vig * 0.5), 0.0, 0.85);
	COLOR = vec4(rgb, alpha);
}
