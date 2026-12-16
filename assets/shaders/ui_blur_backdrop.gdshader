shader_type canvas_item;
render_mode unshaded;

// Smooth 19-tap 3-ring Gaussian frost blur (GL Compatibility / WebGL 2 safe, zero text ghosting).
uniform float blur_amount : hint_range(0.0, 1.0) = 1.0;
uniform float blur_radius : hint_range(0.0, 12.0) = 7.2;
uniform vec4 tint_color : source_color = vec4(0.043, 0.094, 0.227, 0.56);
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

vec3 tap(vec2 uv, vec2 off) {
	return texture(screen_tex, clamp(uv + off, vec2(0.001), vec2(0.999))).rgb;
}

void fragment() {
	float b = clamp(blur_amount, 0.0, 1.0);
	vec2 px = SCREEN_PIXEL_SIZE * (blur_radius * b);
	vec2 uv = SCREEN_UV;

	// Gaussian-weighted 3-ring concentric sampling (max ring step <= 2.4px -> zero double-echo).
	vec3 acc = texture(screen_tex, uv).rgb * 0.120;

	// Ring 1 (r = 0.36, 4 diagonal taps, total 0.280)
	vec2 r1 = px * (0.36 * 0.7071);
	acc += tap(uv, vec2( r1.x,  r1.y)) * 0.070;
	acc += tap(uv, vec2(-r1.x,  r1.y)) * 0.070;
	acc += tap(uv, vec2( r1.x, -r1.y)) * 0.070;
	acc += tap(uv, vec2(-r1.x, -r1.y)) * 0.070;

	// Ring 2 (r = 0.68, 6 hexagonal taps, total 0.348)
	vec2 r2 = px * 0.68;
	acc += tap(uv, vec2( r2.x,  0.0)) * 0.058;
	acc += tap(uv, vec2(-r2.x,  0.0)) * 0.058;
	acc += tap(uv, vec2( r2.x * 0.5,  r2.y * 0.866)) * 0.058;
	acc += tap(uv, vec2(-r2.x * 0.5,  r2.y * 0.866)) * 0.058;
	acc += tap(uv, vec2( r2.x * 0.5, -r2.y * 0.866)) * 0.058;
	acc += tap(uv, vec2(-r2.x * 0.5, -r2.y * 0.866)) * 0.058;

	// Ring 3 (r = 1.00, 8 rotated octagonal taps, total 0.252)
	vec2 r3 = px;
	const float c1 = 0.9239;
	const float s1 = 0.3827;
	acc += tap(uv, vec2( r3.x * c1,  r3.y * s1)) * 0.0315;
	acc += tap(uv, vec2(-r3.x * c1,  r3.y * s1)) * 0.0315;
	acc += tap(uv, vec2( r3.x * c1, -r3.y * s1)) * 0.0315;
	acc += tap(uv, vec2(-r3.x * c1, -r3.y * s1)) * 0.0315;
	acc += tap(uv, vec2( r3.x * s1,  r3.y * c1)) * 0.0315;
	acc += tap(uv, vec2(-r3.x * s1,  r3.y * c1)) * 0.0315;
	acc += tap(uv, vec2( r3.x * s1, -r3.y * c1)) * 0.0315;
	acc += tap(uv, vec2(-r3.x * s1, -r3.y * c1)) * 0.0315;

	// Cool editorial frost desaturation + sapphire archival glaze + subtle edge vignette.
	float lum = dot(acc, vec3(0.299, 0.587, 0.114));
	vec3 frosted = mix(acc, vec3(lum) * vec3(0.94, 0.97, 1.04), 0.26 * b);
	float vig = smoothstep(0.32, 1.15, length((UV - vec2(0.5)) * vec2(1.45, 1.0)));
	float tint_a = clamp((tint_color.a + 0.12 * vig) * b, 0.0, 0.92);
	vec3 col = mix(frosted, tint_color.rgb, tint_a);

	// Fine editorial paper micro-grain so frosted glass feels printed, not plastic.
	float grain = (hash12(floor(FRAGCOORD.xy)) - 0.5) * 0.016 * b;
	col = clamp(col + vec3(grain), 0.0, 1.0);

	COLOR = vec4(col, smoothstep(0.0, 0.15, b) * COLOR.a);
}
