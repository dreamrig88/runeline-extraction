shader_type canvas_item;

// WebGL-2-safe optical sheen & glass-bevel shader amplifying real Blender 5.3 Cycles UI hardware plates.
uniform float hover : hint_range(0.0, 1.0) = 0.0;
uniform float pressed : hint_range(0.0, 1.0) = 0.0;
uniform float time_sec = 0.0;
uniform vec4 tint_col : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform float sheen_power : hint_range(0.0, 1.0) = 0.45;
uniform float blue_rim : hint_range(0.0, 1.0) = 0.0;

void fragment() {
	vec4 tex = texture(TEXTURE, UV);
	// Diagonal anisotropic metallic/glass specular sweep on hover
	float band = fract(time_sec * 0.48) * 1.9 - 0.45;
	float diag = UV.x * 0.86 - UV.y * 0.34;
	float sweep = exp(-pow((diag - band) * 6.8, 2.0)) * (0.20 + 0.80 * hover);
	float rim = (1.0 - smoothstep(0.0, 0.08, min(min(UV.x, 1.0 - UV.x), min(UV.y, 1.0 - UV.y))));

	vec3 rgb = tex.rgb * tint_col.rgb;
	rgb += vec3(0.92, 0.96, 1.0) * sweep * sheen_power * 0.35;
	rgb += vec3(0.08, 0.24, 1.0) * rim * (blue_rim * 0.35 + hover * 0.42);
	rgb *= mix(1.0, 0.86, pressed);
	rgb *= mix(1.0, 1.08, hover * (1.0 - pressed));
	COLOR = vec4(clamp(rgb, 0.0, 1.0), tex.a * tint_col.a * COLOR.a);
}
