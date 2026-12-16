shader_type canvas_item;
render_mode unshaded;

// Lightweight 13-tap dual-ring Kawase-style frost blur (GL Compatibility / WebGL 2 safe).
uniform float blur_amount : hint_range(0.0, 1.0) = 1.0;
uniform float blur_radius : hint_range(0.0, 8.0) = 3.2;
uniform vec4 tint_color : source_color = vec4(0.043, 0.094, 0.227, 0.56);
uniform sampler2D screen_tex : hint_screen_texture, repeat_disable, filter_linear;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	float b = clamp(blur_amount, 0.0, 1.0);
	vec2 px = SCREEN_PIXEL_SIZE * (blur_radius * b);
	vec2 uv = SCREEN_UV;

	vec3 acc = texture(screen_tex, uv).rgb * 0.20;
	// Inner diamond ring (4 taps)
	vec2 r1 = px * 1.35;
	acc += texture(screen_tex, clamp(uv + vec2( r1.x,  r1.y), vec2(0.001), vec2(0.999))).rgb * 0.10;
	acc += texture(screen_tex, clamp(uv + vec2(-r1.x,  r1.y), vec2(0.001), vec2(0.999))).rgb * 0.10;
	acc += texture(screen_tex, clamp(uv + vec2( r1.x, -r1.y), vec2(0.001), vec2(0.999))).rgb * 0.10;
	acc += texture(screen_tex, clamp(uv + vec2(-r1.x, -r1.y), vec2(0.001), vec2(0.999))).rgb * 0.10;

	// Outer octagonal ring (8 taps)
	vec2 r2 = px * 2.95;
	vec2 r2d = r2 * 0.7071;
	acc += texture(screen_tex, clamp(uv + vec2( r2.x,  0.0), vec2(0.001), vec2(0.999))).rgb * 0.05;
	acc += texture(screen_tex, clamp(uv + vec2(-r2.x,  0.0), vec2(0.001), vec2(0.999))).rgb * 0.05;
	acc += texture(screen_tex, clamp(uv + vec2( 0.0,  r2.y), vec2(0.001), vec2(0.999))).rgb * 0.05;
	acc += texture(screen_tex, clamp(uv + vec2( 0.0, -r2.y), vec2(0.001), vec2(0.999))).rgb * 0.05;
	acc += texture(screen_tex, clamp(uv + vec2( r2d.x,  r2d.y), vec2(0.001), vec2(0.999))).rgb * 0.05;
	acc += texture(screen_tex, clamp(uv + vec2(-r2d.x,  r2d.y), vec2(0.001), vec2(0.999))).rgb * 0.05;
	acc += texture(screen_tex, clamp(uv + vec2( r2d.x, -r2d.y), vec2(0.001), vec2(0.999))).rgb * 0.05;
	acc += texture(screen_tex, clamp(uv + vec2(-r2d.x, -r2d.y), vec2(0.001), vec2(0.999))).rgb * 0.05;

	// Subtle cool desaturation + archival sapphire frost glaze + delicate edge vignette.
	float lum = dot(acc, vec3(0.299, 0.587, 0.114));
	vec3 frosted = mix(acc, vec3(lum) * vec3(0.94, 0.97, 1.04), 0.24 * b);
	float vig = smoothstep(0.32, 1.15, length((UV - vec2(0.5)) * vec2(1.45, 1.0)));
	float tint_a = clamp((tint_color.a + 0.12 * vig) * b, 0.0, 0.92);
	vec3 col = mix(frosted, tint_color.rgb, tint_a);

	// Fine editorial paper micro-grain so frosted glass feels printed, not plastic.
	float grain = (hash12(floor(FRAGCOORD.xy)) - 0.5) * 0.018 * b;
	col += vec3(grain);

	COLOR = vec4(col, smoothstep(0.0, 0.15, b) * COLOR.a);
}
