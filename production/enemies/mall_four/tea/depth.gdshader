shader_type spatial;
render_mode unshaded, depth_draw_always, cull_back, shadows_disabled;
// Seal transparent PET after its highlights but before the shared enlarged edge.
void fragment() {
    ALBEDO = vec3(0.);
    ALPHA = .0001;
}
