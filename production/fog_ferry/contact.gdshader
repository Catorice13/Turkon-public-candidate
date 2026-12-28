shader_type spatial;
render_mode unshaded, shadows_disabled, depth_draw_never;
uniform float weight;

void fragment() {
	vec2 d=UV*2.-1.;
	ALBEDO=vec3(.022,.014,.012);
	ALPHA=weight*.43*pow(max(0.,1.-dot(d,d)),3.);
}
