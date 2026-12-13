shader_type canvas_item;

// Procedural Neo-Chinese Cyberpunk Abyss Alchemy Corridor backdrop.
// Renders subterranean obsidian pillars, gilded geometric floor grid, and drifting crimson mist.
uniform vec4 bg_top : source_color = vec4(0.035, 0.024, 0.052, 1.0);
uniform vec4 bg_mid : source_color = vec4(0.082, 0.043, 0.075, 1.0);
uniform vec4 bg_bot : source_color = vec4(0.030, 0.025, 0.040, 1.0);
uniform vec4 gold_line : source_color = vec4(0.84, 0.64, 0.28, 1.0);
uniform vec4 crimson_mist : source_color = vec4(0.78, 0.18, 0.28, 1.0);

void fragment() {
	vec2 uv = UV;
	// Vertical atmospheric gradient
	vec3 col = mix(bg_top.rgb, bg_mid.rgb, smoothstep(0.0, 0.36, uv.y));
	col = mix(col, bg_bot.rgb, smoothstep(0.36, 0.95, uv.y));

	// Subtle perspective pillar silhouettes in upper combat corridor
	float upper_mask = 1.0 - smoothstep(0.28, 0.44, uv.y);
	float pillar_x = abs(fract(uv.x * 5.0 + 0.5) - 0.5);
	float pillar = smoothstep(0.11, 0.08, pillar_x) * upper_mask;
	col = mix(col, vec3(0.025, 0.018, 0.035), pillar * 0.65);

	// Glowing gilded rune strip inlaid along each pillar
	float inlay = smoothstep(0.016, 0.004, abs(pillar_x - 0.04)) * upper_mask;
	float pulse = 0.65 + 0.35 * sin(TIME * 1.4 - uv.y * 12.0);
	col += gold_line.rgb * inlay * 0.26 * pulse;

	// Distant crimson lantern glow near horizon (y ~ 0.24)
	float horizon_glow = exp(-pow((uv.y - 0.23) * 7.5, 2.0)) * (0.65 + 0.35 * sin(uv.x * 6.283 + TIME * 0.4));
	col += crimson_mist.rgb * horizon_glow * 0.22;

	// Subtle carved stone lattice in lower tactical deck
	float lower_mask = smoothstep(0.38, 0.52, uv.y);
	vec2 grid_uv = fract(uv * vec2(12.0, 22.0));
	float grid_line = max(step(0.965, grid_uv.x), step(0.965, grid_uv.y)) * lower_mask;
	col += gold_line.rgb * grid_line * 0.045;

	COLOR = vec4(col, 1.0);
}
