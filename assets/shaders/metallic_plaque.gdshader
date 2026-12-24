shader_type canvas_item;
render_mode unshaded;

uniform float is_hero = 0.0;
uniform float hover = 0.0;
uniform float sweep_time = 0.0;
uniform vec2 rect_size = vec2(220.0, 76.0);
uniform float anodized_blue = 0.0;
uniform float chamfer = 9.0;
uniform sampler2D tex_grain : repeat_enable, filter_linear_mipmap;

void fragment() {
	vec2 px = UV * max(rect_size, vec2(8.0, 8.0));
	vec2 far_edge = rect_size - px;
	float plane = clamp(0.72 * UV.y + 0.28 * UV.x, 0.0, 1.0);
	float grain = texture(tex_grain, px / 220.0).r - 0.5;

	vec3 satin = mix(vec3(0.961, 0.965, 0.949), vec3(0.902, 0.918, 0.945), plane);
	vec3 dark = mix(vec3(0.051, 0.082, 0.153), vec3(0.098, 0.153, 0.263), plane);
	vec3 metal = mix(satin, dark, is_hero);
	metal = mix(metal, mix(vec3(0.062, 0.192, 0.996), vec3(0.024, 0.086, 0.650), plane), anodized_blue);
	metal += grain * mix(0.052, 0.078, max(is_hero, anodized_blue));

	float axis = dot(UV, vec2(0.84, 0.54));
	float gleam_t = mod(sweep_time * 0.25, 2.1) - 0.25;
	float idle_band = (1.0 - smoothstep(0.0, 0.22, abs(axis - gleam_t))) * (0.03 + 0.05 * anodized_blue);
	float sweep = abs(axis + 0.20 - 1.85 * hover * hover);
	metal += vec3(0.14, 0.28, 0.55) * idle_band;
	metal += vec3(0.18, 0.34, 0.64) * (1.0 - smoothstep(0.0, 0.22, sweep)) * hover;
	metal += vec3(0.03, 0.065, 0.15) * hover;

	// Architectural 45-degree chamfer cut on top-right & bottom-left corners
	float tr_cut = (rect_size.x - px.x) + px.y;
	float bl_cut = px.x + (rect_size.y - px.y);
	float d_chamfer = min(tr_cut, bl_cut);
	float alpha_mask = smoothstep(chamfer - 0.75, chamfer + 0.75, d_chamfer);

	// Crisp perimeter + inner technical hairline + leading accent bar
	float d_rect = min(min(px.x, px.y), min(far_edge.x, far_edge.y));
	float d_edge = min(d_rect, (d_chamfer - chamfer) * 0.7071);
	float border_mask = 1.0 - smoothstep(0.75, 1.55, d_edge);
	vec3 border_col = mix(
		mix(vec3(0.12, 0.20, 0.38), vec3(0.055, 0.18, 0.996), hover),
		mix(vec3(0.32, 0.50, 0.82), vec3(0.45, 0.86, 1.0), hover),
		max(is_hero, anodized_blue)
	);
	metal = mix(metal, border_col, border_mask * mix(0.44, 0.78, max(is_hero, anodized_blue)));

	float top_spec = (1.0 - smoothstep(0.8, 2.0, abs(px.y - 1.5))) * step(px.x, rect_size.x - chamfer - 4.0);
	metal += vec3(0.16, 0.22, 0.34) * top_spec * mix(0.25, 0.75, max(is_hero, anodized_blue));

	float lead = (1.0 - step(3.0, px.x)) * step(2.0, px.y) * step(px.y, rect_size.y - chamfer - 2.0);
	vec3 lead_col = (anodized_blue > 0.5) ? vec3(0.55, 0.92, 1.0) : vec3(0.055, 0.18, 0.996);
	metal = mix(metal, lead_col, lead * (0.85 + 0.15 * hover));

	COLOR = vec4(metal, COLOR.a * alpha_mask * mix(0.93, 0.985, max(max(is_hero, anodized_blue), hover)));
}
