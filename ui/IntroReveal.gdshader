shader_type canvas_item;
render_mode unshaded;

// Organic snow-grain & ink-luminance feathered dissolve for AE v3 -> live HomeScreen hand-off.
// Loop-free and gl_compatibility / WebGL 2 safe; guarantees exact 1.0 hold before fade_start
// and clean 0.0 exit at fade_end with zero visual pop on pixel-locked home_stage_exact.png.
uniform float elapsed = 0.0;
uniform float fade_start = 2.48;
uniform float fade_end = 2.92;
uniform float feather : hint_range(0.10, 1.0) = 0.66;
uniform float ink_linger : hint_range(0.0, 0.5) = 0.18;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

float value_noise(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	vec2 u = f * f * (3.0 - 2.0 * f);
	float a = hash12(i);
	float b = hash12(i + vec2(1.0, 0.0));
	float c = hash12(i + vec2(0.0, 1.0));
	float d = hash12(i + vec2(1.0, 1.0));
	return mix(mix(a, b, u.x), mix(c, d, u.x), u.y);
}

void fragment() {
	float span = max(fade_end - fade_start, 0.001);
	float t = clamp((elapsed - fade_start) / span, 0.0, 1.0);
	// Quintic smootherstep for weightless onset and effortless settle.
	float p = t * t * t * (t * (t * 6.0 - 15.0) + 10.0);
	vec2 q = UV * vec2(16.0, 9.0);
	vec2 wind = vec2(0.32, -0.14) * elapsed;
	// Counter-drifting polar mist strata + fine archival cotton-paper grain.
	float broad = value_noise(q * vec2(0.38, 0.85) + wind);
	float fine = value_noise(q * 2.85 - wind * 1.6 + vec2(broad * 1.25, -broad * 0.85));
	float lum = dot(COLOR.rgb, vec3(0.299, 0.587, 0.114));
	float field = clamp(0.54 * broad + 0.28 * fine + ink_linger * (1.0 - lum), 0.0, 1.0);
	float edge = p * (1.0 + feather);
	float dissolve = smoothstep(edge - feather, edge, field);
	float alpha = mix(1.0, dissolve, smoothstep(0.0, 0.08, p)) * (1.0 - smoothstep(0.90, 1.0, p));
	COLOR.a *= alpha;
}
