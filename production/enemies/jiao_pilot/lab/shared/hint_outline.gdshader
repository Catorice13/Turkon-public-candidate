shader_type spatial;
render_mode unshaded, shadows_disabled, fog_disabled, cull_back, depth_draw_never;

uniform vec3 pivot_local;
uniform float depth_offset = .45;
uniform float line_px = 1.35;
uniform vec4 pigment : source_color;

void vertex(){
    vec4 view = MODELVIEW_MATRIX * vec4(VERTEX, 1.0);
    vec4 center = MODELVIEW_MATRIX * vec4(pivot_local, 1.0);
    vec4 clip = PROJECTION_MATRIX * view;
    vec2 radial = (clip.xy / clip.w -
        (PROJECTION_MATRIX * center).xy / clip.w) * VIEWPORT_SIZE;
    // Orthographic trial. Draw the enlarged copy behind its opaque food model.
    view.z -= depth_offset;
    POSITION = PROJECTION_MATRIX * view;
    POSITION.xy += radial / max(length(radial), 0.001) *
        (2.0 * line_px / VIEWPORT_SIZE) * POSITION.w;
}

void fragment(){
    ALBEDO = pigment.rgb;
    ALPHA = pigment.a;
}
