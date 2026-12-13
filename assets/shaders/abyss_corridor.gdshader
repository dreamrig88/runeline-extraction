shader_type canvas_item;

// Bluepoch Editorial × Risograph Archival Paper & Halftone Micro-Grid Backdrop.
// Warm uncoated gallery newsprint (#ecebe5) with subtle fine paper fiber grain and registration hairlines.
uniform vec4 paper_light : source_color = vec4(0.933, 0.929, 0.910, 1.0);
uniform vec4 paper_stone : source_color = vec4(0.875, 0.878, 0.862, 1.0);
uniform vec4 ink_hair : source_color = vec4(0.05, 0.06, 0.08, 1.0);
uniform vec4 klein_blue : source_color = vec4(0.07, 0.18, 1.0, 1.0);

float hash21(vec2 p) {
	p = fract(p * vec2(234.34, 435.345));
	p += dot(p, p + 34.23);
	return fract(p.x * p.y);
}

void fragment() {
	vec2 uv = UV;
	// Warm archival paper gradient (restful on the eyes, zero muddy dark haze)
	vec3 col = mix(paper_light.rgb, paper_stone.rgb, smoothstep(0.0, 1.0, uv.y * 0.75 + uv.x * 0.25));

	// Subtle uncoated paper fiber grain
	float grain = (hash21(floor(FRAGCOORD.xy * 0.85)) - 0.5) * 0.026;
	col += vec3(grain);

	// Crisp editorial Swiss grid hairline ticks
	vec2 grid = fract(uv * vec2(16.0, 9.0));
	float gx = smoothstep(0.990, 1.0, grid.x);
	float gy = smoothstep(0.990, 1.0, grid.y);
	col = mix(col, ink_hair.rgb, max(gx, gy) * 0.045);

	// Subtle Klein-Blue registration hairline accent along left editorial margin
	float margin_line = smoothstep(0.0018, 0.0, abs(uv.x - 0.012));
	col = mix(col, klein_blue.rgb, margin_line * 0.35);

	COLOR = vec4(col, 1.0);
}
