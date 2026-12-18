shader_type canvas_item;
render_mode unshaded;

uniform vec4 threat : source_color;
uniform vec4 ink : source_color;
uniform float flash : hint_range(0.0, 1.0) = 0.0;

varying float opacity;

void vertex() {
    opacity = COLOR.a;
}

void fragment() {
    vec4 src = texture(TEXTURE, UV);
    // Separate the Klein spot plate from the neutral silver and etched shadows.
    float plate = clamp((src.b - src.r) / (1.0 - 14.0 / 255.0), 0.0, 1.0);
    vec3 print_rgb = vec3(src.b - plate) + threat.rgb * plate;

    // The leading edge is red, the trailing edge carbon. Keep the rim a pixel
    // wide even when the same plate is scaled down for portrait play.
    vec2 step_uv = max(TEXTURE_PIXEL_SIZE, fwidth(UV));
    vec2 dx = vec2(step_uv.x, 0.0);
    vec2 dy = vec2(0.0, step_uv.y);
    float front = texture(TEXTURE, UV + dx).a;
    float back = texture(TEXTURE, UV - dx).a;
    float sides = max(texture(TEXTURE, UV - dy).a, texture(TEXTURE, UV + dy).a);
    float edge = max(max(front, back), sides);
    vec3 rim = mix(ink.rgb, threat.rgb, front);
    vec3 plate_rgb = mix(rim, print_rgb, smoothstep(0.0, 0.85, src.a));
    vec3 overprint = mix(vec3(0.9, 0.78, 0.74), vec3(1.0), smoothstep(0.04, 0.45, src.b));
    COLOR = vec4(mix(plate_rgb, overprint, flash), max(src.a, edge * 0.90) * opacity);
}
