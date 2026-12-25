shader_type canvas_item;
render_mode unshaded;

// is_hero: dark ink header plate; anodized_blue: flat Klein-blue pigment plate
// (launch + modal primaries). Pigment mode has no neon rim, no cyan lead bar
// and no idle gleam: only printed ink density, paper tooth and a soft press.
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
	float tooth = texture(tex_grain, px / 61.0 + vec2(0.37, 0.11)).r - 0.5;

	vec3 satin = mix(vec3(0.961, 0.965, 0.949), vec3(0.902, 0.918, 0.945), plane);
	vec3 dark = mix(vec3(0.051, 0.082, 0.153), vec3(0.090, 0.133, 0.231), plane);
	vec3 metal = mix(satin, dark, is_hero);
	metal += grain * mix(0.040, 0.060, is_hero);

	// Flat #0E2EFF pigment: ink density breathes with the paper fibre.
	vec3 pigment = vec3(0.055, 0.180, 1.0) * (0.985 - 0.035 * plane);
	float density = grain * 0.070 + tooth * 0.045;
	pigment *= 1.0 + density;
	pigment = mix(pigment, vec3(0.035, 0.125, 0.840), 0.30 * hover);
	float press = 1.0 - smoothstep(0.0, 0.42, abs(dot(UV, vec2(0.78, 0.62)) + 0.35 - 1.6 * hover));
	pigment += vec3(0.05, 0.07, 0.12) * press * hover * 0.55;
	metal = mix(metal, pigment, anodized_blue);

	float axis = dot(UV, vec2(0.84, 0.54));
	float gleam_t = mod(sweep_time * 0.20, 2.4) - 0.25;
	float idle_band = (1.0 - smoothstep(0.0, 0.24, abs(axis - gleam_t))) * 0.022;
	float sweep = abs(axis + 0.20 - 1.85 * hover * hover);
	float chrome = 1.0 - anodized_blue;
	metal += vec3(0.14, 0.24, 0.46) * idle_band * chrome;
	metal += vec3(0.16, 0.28, 0.52) * (1.0 - smoothstep(0.0, 0.22, sweep)) * hover * chrome;
	metal += vec3(0.03, 0.06, 0.13) * hover * chrome;

	// Optional 45-degree chamfer on top-right & bottom-left corners.
	float tr_cut = (rect_size.x - px.x) + px.y;
	float bl_cut = px.x + (rect_size.y - px.y);
	float d_chamfer = min(tr_cut, bl_cut);
	float alpha_mask = chamfer > 0.5 ? smoothstep(chamfer - 0.75, chamfer + 0.75, d_chamfer) : 1.0;

	// Hairline perimeter for the chrome plates only.
	float d_rect = min(min(px.x, px.y), min(far_edge.x, far_edge.y));
	float d_edge = chamfer > 0.5 ? min(d_rect, (d_chamfer - chamfer) * 0.7071) : d_rect;
	float border_mask = (1.0 - smoothstep(0.5, 1.25, d_edge)) * chrome;
	vec3 border_col = mix(
		mix(vec3(0.12, 0.20, 0.38), vec3(0.055, 0.18, 0.996), hover),
		mix(vec3(0.30, 0.42, 0.66), vec3(0.42, 0.58, 0.96), hover),
		is_hero
	);
	metal = mix(metal, border_col, border_mask * mix(0.40, 0.62, is_hero));

	float lead = (1.0 - step(3.0, px.x)) * step(2.0, px.y) * step(px.y, rect_size.y - chamfer - 2.0);
	metal = mix(metal, vec3(0.055, 0.18, 0.996), lead * chrome * (0.85 + 0.15 * hover));

	COLOR = vec4(metal, COLOR.a * alpha_mask * mix(0.94, 1.0, max(anodized_blue, hover)));
}
