shader_type canvas_item;
render_mode unshaded;

uniform float progress : hint_range(0.0, 2.0) = 0.0;
uniform sampler2D powder : repeat_enable, filter_linear;
uniform sampler2D backdrop : hint_screen_texture, repeat_disable, filter_linear;

float field(vec2 p) {
	return texture(powder, (p + 0.5) / 128.0).r;
}

float fbm(vec2 p) {
	return 0.55 * field(p) + 0.28 * field(p * 2.13 + 9.4)
		+ 0.12 * field(p * 4.3 - 6.2) + 0.05 * field(p * 8.7 + 2.1);
}

void fragment() {
	vec2 uv = UV - vec2(0.500, 0.4854);
	float t = progress;
	float opening = max(0.0, t - 1.0);
	vec2 wind = vec2(uv.x - 1.24 * t, uv.y + 0.32 * uv.x);
	float billow = fbm(wind * vec2(4.4, 5.6) + vec2(0.0, 0.7 * t));
	wind.y += 0.064 * (billow - 0.5) + 0.017 * sin(9.0 * wind.x);
	float streaks = fbm(wind * vec2(2.2, 10.5) * vec2(1.0, 3.0));
	float filaments = field(wind * vec2(9.0, 245.0) + streaks * 2.0);
	float turbulence = 0.39 * (billow - 0.5) + 0.21 * (streaks - 0.5) + 0.049 * (filaments - 0.5);
	float drift = 1.52 * t - 0.87 - 0.73 * uv.x + 0.32 * uv.y;
	// Use physical aspect for the opening, so the first clear area hugs the chrome core.
	float radius = length(uv * vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0));
	float part = radius - 1.64 * opening + 0.04;
	float d = t < 1.0 ? drift + turbulence : part + turbulence * smoothstep(0.0, 0.42, radius);
	float zenith = 1.0 - smoothstep(0.0, 0.115, abs(t - 1.0));
	float edge = (1.0 - smoothstep(0.0, 0.206, abs(d))) * (1.0 - zenith);
	float cover = mix(smoothstep(-0.15, 0.095, d), 1.0, zenith);
	float mist = smoothstep(0.1, 0.72, t) * (1.0 - smoothstep(1.2, 1.93, t));
	float wisp = smoothstep(0.46, 0.90, streaks * 0.73 + filaments * 0.27);
	float opacity = max(cover, wisp * mist * 0.48) * (1.0 - smoothstep(1.52, 1.98, t));
	float grain = field(floor(FRAGCOORD.xy) + floor(t * 90.0));
	float sparkle = smoothstep(0.92, 1.0, grain) * (0.1 + edge * 0.45);
	vec3 ice = mix(vec3(0.985, 0.990, 1.0), vec3(0.70, 0.82, 0.98), edge * (0.96 - 0.65 * streaks));
	vec2 bend = vec2(streaks - 0.5, billow - 0.5) * SCREEN_PIXEL_SIZE * vec2(17.0, 6.0);
	vec3 refracted = texture(backdrop, SCREEN_UV + bend).rgb;
	ice = mix(ice, refracted, 0.28 * edge);
	ice += (grain - 0.5) * 0.024 + sparkle + 0.013 * zenith;
	COLOR = vec4(ice, opacity * COLOR.a);
}
