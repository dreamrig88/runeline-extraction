shader_type canvas_item;
render_mode unshaded;

uniform vec4 threat : source_color;
uniform vec4 ink : source_color;
uniform vec4 bounce_col : source_color = vec4(0.055, 0.18, 1.0, 1.0);
uniform float bounce_amt : hint_range(0.0, 1.0) = 0.0;
uniform float flash : hint_range(0.0, 1.5) = 0.0;

varying float opacity;

void vertex() {
    opacity = COLOR.a;
}

void fragment() {
    vec4 src = texture(TEXTURE, UV);
    // Separate the Klein spot plate from the neutral silver and etched shadows.
    float plate = clamp((src.b - src.r) / (1.0 - 14.0 / 255.0), 0.0, 1.0);
    vec3 print_rgb = vec3(src.b - plate) + threat.rgb * plate;

    // The leading (left, gate-facing) edge gets subtle beam bounce light; trailing edge carbon.
    // Keep the rim a pixel wide even when scaled down for portrait play.
    vec2 step_uv = max(TEXTURE_PIXEL_SIZE, fwidth(UV));
    vec2 dx = vec2(step_uv.x, 0.0);
    vec2 dy = vec2(0.0, step_uv.y);
    float front = texture(TEXTURE, UV + dx).a;
    float back = texture(TEXTURE, UV - dx).a;
    float sides = max(texture(TEXTURE, UV - dy).a, texture(TEXTURE, UV + dy).a);
    float edge = max(max(front, back), sides);
    float left_inner = clamp((1.0 - texture(TEXTURE, UV - dx * 2.5).a) * src.a * 1.15, 0.0, 1.0);
    vec3 rim = mix(ink.rgb, threat.rgb, front);
    vec3 plate_rgb = mix(rim, print_rgb, smoothstep(0.0, 0.85, src.a));
    // Subtle left-facing bounce rim light driven by active beams / Gate C glow.
    float bounce_mask = max(left_inner, front * (1.0 - src.a) * 0.65) * bounce_amt;
    plate_rgb = mix(plate_rgb, mix(plate_rgb, bounce_col.rgb * 1.25 + vec3(0.18), 0.72), clamp(bounce_mask, 0.0, 0.85));
    vec3 overprint = mix(vec3(0.92, 0.80, 0.76), vec3(1.0), smoothstep(0.04, 0.45, src.b));
    float flash_mix = clamp(flash, 0.0, 1.0);
    vec3 flashed = mix(plate_rgb, overprint, flash_mix);
    // Allow crits (flash > 1.0) to punch noticeably brighter than normal hits.
    flashed += vec3(0.28, 0.24, 0.20) * max(0.0, flash - 1.0) * src.a;
    COLOR = vec4(flashed, max(src.a, edge * 0.90) * opacity);
}
