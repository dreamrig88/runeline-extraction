shader_type canvas_item;
render_mode unshaded;

// WebGL-2-safe optical post-shader amplifying real Blender 5.3 Cycles + AE 2024 title poster.
// Zero procedural hero shapes: adds only subtle mouse parallax, sunlit rose-window bloom breath,
// and delicate archival 35mm grain directly on top of the real rendered film plate.
uniform vec2 pointer_uv = vec2(0.0, 0.0);
uniform float time_sec = 0.0;
uniform float grain_strength : hint_range(0.0, 0.06) = 0.018;
uniform float shimmer_strength : hint_range(0.0, 0.30) = 0.09;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	// Subtle camera breathing + interactive parallax inside safe overscan margin (1.032x)
	vec2 drift = pointer_uv * 0.012 + vec2(sin(time_sec * 0.24) * 0.0025, cos(time_sec * 0.18) * 0.0018);
	vec2 suv = clamp((UV - 0.5) * 0.968 + 0.5 + drift, vec2(0.002), vec2(0.998));
	vec4 col = texture(TEXTURE, suv);

	// Delicate sunlit breath strictly locked to high-luminance real Cycles clouds/window glass
	float lum = dot(col.rgb, vec3(0.299, 0.587, 0.114));
	float highlight = smoothstep(0.66, 0.98, lum);
	float breath = 0.55 + 0.45 * sin(time_sec * 1.15 - (UV.x * 1.8 - UV.y * 0.9));
	// Gentle diagonal sunlit shaft sweep every ~7s
	float shaft_pos = fract(time_sec * 0.13) * 1.8 - 0.4;
	float shaft = exp(-pow(((UV.x * 0.85 - UV.y * 0.35) - shaft_pos) * 5.2, 2.0));
	col.rgb += vec3(0.86, 0.93, 1.0) * highlight * (breath * 0.04 + shaft * shimmer_strength);

	// Fine archival 35mm paper/film grain
	float g = hash12(floor(UV * vec2(1280.0, 720.0)) + fract(time_sec * 12.0) * 137.0) - 0.5;
	col.rgb += vec3(g * grain_strength);

	COLOR = vec4(clamp(col.rgb, 0.0, 1.0), col.a * COLOR.a);
}
