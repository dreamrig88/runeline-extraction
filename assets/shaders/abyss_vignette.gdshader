shader_type canvas_item;

// Subtle edge-only optical vignette. Keeps center UI & typography 100% crisp and haze-free.
uniform vec4 vignette_color : source_color = vec4(0.02, 0.022, 0.028, 0.42);
uniform float vignette_strength = 0.45;

void fragment() {
	vec2 centered = UV - vec2(0.5, 0.5);
	float dist = length(centered * vec2(1.05, 1.15));
	float vig = smoothstep(0.52, 0.96, dist) * vignette_strength;
	COLOR = vec4(vignette_color.rgb, clamp(vig * vignette_color.a, 0.0, 0.45));
}
