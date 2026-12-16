shader_type canvas_item;
render_mode unshaded;

uniform float progress : hint_range(0.0, 2.0) = 0.0;
uniform sampler2D flow_tex : repeat_enable, filter_linear;
uniform sampler2D dissolve_tex : repeat_enable, filter_linear;
uniform sampler2D backdrop : hint_screen_texture, repeat_disable, filter_linear;

void fragment() {
	vec2 uv = UV - vec2(0.500, 0.4854);
	float t = progress;
	float opening = max(0.0, t - 1.0);
	float aspect = SCREEN_PIXEL_SIZE.y / max(SCREEN_PIXEL_SIZE.x, 0.0001);
	vec2 aspect_uv = vec2(uv.x * aspect, uv.y);

	// Dual-scale advected ComfyUI seamless blizzard flow.
	vec2 wind = vec2(aspect_uv.x - 1.18 * t, aspect_uv.y + 0.28 * aspect_uv.x);
	float flow_a = texture(flow_tex, wind * vec2(0.58, 0.72) + vec2(0.0, 0.14 * t)).r;
	vec2 warp = vec2(flow_a - 0.5, sin(wind.x * 6.5 + flow_a * 3.2) * 0.25);
	float flow_b = texture(flow_tex, wind * vec2(1.25, 1.85) + warp * 0.16 - vec2(0.32 * t, 0.06 * t)).r;

	// ComfyUI Risograph halftone cloud dissolve mask for tactile frost-grain edges.
	float dissolve_macro = texture(dissolve_tex, wind * vec2(0.85, 0.92) + warp * 0.12).r;
	float halftone = texture(dissolve_tex, aspect_uv * 2.85 + vec2(-0.55 * t, 0.14 * t) + warp * 0.05).r;

	float billow = 0.62 * flow_a + 0.38 * flow_b;
	float streaks = smoothstep(0.20, 0.88, 0.58 * flow_b + 0.42 * dissolve_macro);
	float turbulence = 0.34 * (billow - 0.5) + 0.24 * (dissolve_macro - 0.5) + 0.08 * (halftone - 0.5);

	// Phase 1 (t < 1.0): diagonal snow front buries title calligraphy.
	// Phase 2 (t >= 1.0): snow veil parts radially from the chrome icosahedron core.
	float drift = 1.52 * t - 0.87 - 0.73 * uv.x + 0.32 * uv.y;
	float radius = length(aspect_uv);
	float part = radius - 1.66 * opening + 0.04;
	float d = t < 1.0 ? drift + turbulence : part + turbulence * smoothstep(0.0, 0.40, radius);

	float zenith = 1.0 - smoothstep(0.0, 0.115, abs(t - 1.0));
	float edge = (1.0 - smoothstep(0.0, 0.23, abs(d))) * (1.0 - zenith);
	float crest = (1.0 - smoothstep(0.0, 0.09, abs(d - 0.03))) * (1.0 - zenith);
	float cover = mix(smoothstep(-0.14, 0.10, d), 1.0, zenith);
	float mist = smoothstep(0.08, 0.72, t) * (1.0 - smoothstep(1.22, 1.94, t));
	float wisp = smoothstep(0.42, 0.90, streaks * 0.68 + halftone * 0.32);
	float opacity = max(cover, wisp * mist * 0.50) * (1.0 - smoothstep(1.54, 1.98, t));

	// Dark-to-light sculptural rim depth + Klein glacial frost tint.
	vec3 snow_white = vec3(0.985, 0.992, 1.0);
	vec3 glacial_blue = vec3(0.66, 0.80, 0.98);
	vec3 shadow_lip = vec3(0.24, 0.36, 0.64);
	vec3 ice = mix(snow_white, glacial_blue, edge * (0.94 - 0.55 * streaks));
	ice = mix(ice, shadow_lip, crest * (0.26 + 0.20 * (1.0 - halftone)));

	vec2 bend = vec2(flow_b - 0.5, flow_a - 0.5) * SCREEN_PIXEL_SIZE * vec2(18.0, 7.0);
	vec3 refracted = texture(backdrop, clamp(SCREEN_UV + bend, vec2(0.001), vec2(0.999))).rgb;
	ice = mix(ice, refracted, 0.26 * edge);

	// Fine ice-crystal glint from high-frequency dissolve mask.
	float grain = texture(dissolve_tex, FRAGCOORD.xy / 512.0 + vec2(floor(t * 60.0) * 0.17, 0.0)).r;
	float sparkle = smoothstep(0.86, 0.99, grain * halftone * 1.45) * (0.08 + edge * 0.38);
	ice += (grain - 0.5) * 0.020 + sparkle + 0.012 * zenith;

	COLOR = vec4(ice, clamp(opacity * COLOR.a, 0.0, 1.0));
}
