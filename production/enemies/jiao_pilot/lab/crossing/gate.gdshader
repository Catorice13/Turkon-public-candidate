shader_type spatial;
render_mode cull_disabled, unshaded, depth_prepass_alpha;
#include "res://market/scenery/ink.gdshaderinc"

uniform float recede = 0.;
varying vec3 pos;

void vertex() {
	pos = VERTEX;
}

void fragment() {
	vec3 wash = pool(to_paper(COLOR.rgb), .68, .31);
	float light = dot(NORMAL, normalize(vec3(-.46, .61, .72)));
	vec2 grain = vec2(pos.x + pos.z*.6, pos.y);
	float ink = pigment(grain*4.2) - .5;
	ALBEDO = mix(wash,vec3(.38,.47,.474),.17) * (.74+.24*light+.08*ink);
	// Wash out foreground structure after passing under it. Retain the sill.
	ALPHA = 1. - recede * smoothstep(.06,.32,pos.y + .13*ink);
}
