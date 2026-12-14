shader_type canvas_item;
render_mode unshaded;

uniform float is_hero = 0.0;
uniform float hover = 0.0;
uniform float sweep_time = 0.0;
uniform vec2 rect_size = vec2(220.0, 76.0);
uniform float anodized_blue = 0.0;

float hash21(vec2 p) {
	vec3 a = fract(p.xyx * vec3(0.1031, 0.1030, 0.0973));
	a += dot(a, a.yzx + 33.33);
	return fract((a.x + a.y) * a.z);
}

void fragment() {
	vec2 px = UV * rect_size;
	float brush = hash21(vec2(floor(px.y), floor(px.x * 0.08)));
	float grain = hash21(floor(px));
	float plane = 0.74 * UV.y + 0.26 * UV.x;
	vec3 satin = mix(vec3(0.933, 0.949, 0.976), vec3(0.835, 0.871, 0.929), plane);
	vec3 dark = mix(vec3(0.051, 0.082, 0.149), vec3(0.110, 0.173, 0.290), plane);
	vec3 metal = mix(satin, dark, is_hero);
	metal = mix(metal, mix(vec3(0.068, 0.205, 1.0), vec3(0.024, 0.083, 0.68), plane), anodized_blue);
	metal += (brush - 0.5) * 0.042 + (grain - 0.5) * 0.026;

	float axis = dot(UV, vec2(0.82, 0.57));
	float band = axis - 0.42 - sin(sweep_time * 0.61) * 0.16;
	float highlight = 1.0 - smoothstep(0.0, 0.32, abs(band));
	float sweep = abs(axis + 0.25 - 1.9 * hover * hover);
	metal += vec3(0.072, 0.080, 0.098) * highlight;
	metal -= 0.035 * (1.0 - smoothstep(0.0, 0.12, abs(band - 0.25)));
	metal += vec3(0.14, 0.21, 0.34) * (1.0 - smoothstep(0.0, 0.21, sweep));
	metal += vec3(0.03, 0.064, 0.15) * hover;

	// Offset alternate rows by half a pitch, preserving circular dots at any aspect.
	vec2 lattice = px / 4.0;
	lattice.x += 0.5 * mod(floor(lattice.y), 2.0);
	float dot_mask = 1.0 - smoothstep(0.095, 0.285, length(fract(lattice) - 0.5));
	vec3 print_ink = mix(vec3(0.07, 0.16, 0.49), vec3(0.75, 0.87, 1.0), is_hero);
	metal = mix(metal, print_ink, dot_mask * smoothstep(0.72, 1.0, UV.x) * (0.24 + hover * 0.15));

	vec2 far_edge = rect_size - px;
	float bevel = 1.0 - step(1.0, min(px.x, px.y));
	float etch = 1.0 - step(1.0, min(far_edge.x, far_edge.y));
	metal += vec3(0.32, 0.35, 0.40) * bevel;
	metal = mix(metal, vec3(0.035, 0.06, 0.13), etch * 0.61);
	COLOR = vec4(metal, COLOR.a * mix(0.91, 0.98, max(is_hero, hover)));
}
