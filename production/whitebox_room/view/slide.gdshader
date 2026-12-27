shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;
uniform bool ice = true;
uniform float ice_opacity : hint_range(0., 1.) = .52;
uniform float ice_feather : hint_range(.01, .5) = .15;
const float ICE_HEIGHT = .005;
uniform vec4 spots[128];
uniform int count;
varying vec2 at;

void vertex() {
	at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	float edge = -1.;
	float strength = 0.;
	vec2 outward = vec2(0.);
	for (int i = 0; i < count; i++) {
		vec2 delta = at - spots[i].xy;
		float d = spots[i].z - length(delta);
		if (ice && d > edge) { outward = delta; }
		edge = max(edge, d);
		strength = max(strength, smoothstep(.0, ice ? ice_feather : .07, d) * spots[i].w);
	}
	if (edge <= 0.) { discard; }
	if (ice) {
		// Slope of a 5 mm smoothstep bevel, inside the union of the patches.
		float t = min(edge / ice_feather, 1.);
		float lip = 4. * t * (1. - t);
		float slope = 1.5 * ICE_HEIGHT * lip / ice_feather;
		// A continuous ice surface reflects the ceiling independently of the tile grid.
		vec2 dir = outward / max(length(outward), .001);
		vec2 lean = vec2(.019, .016) + .007 * vec2(sin(dot(at, vec2(1.7, .8))), cos(dot(at, vec2(-.9, 2.1))));
		lean += slope * dir;
		NORMAL = normalize(mat3(VIEW_MATRIX) * vec3(lean.x, 1., lean.y));
		// The near cut catches less light than the shallow, far-facing edge.
		float facing = dot(dir, (mat3(INV_VIEW_MATRIX) * VIEW).xz);
		vec3 bevel = mix(vec3(.52,.91,1.), vec3(.025,.29,.54), smoothstep(-.8, .6, facing));
		ALBEDO = mix(vec3(.105,.66,1.), bevel, lip);
		ROUGHNESS = .006 + .035 * lip;
		METALLIC = .48;
		SPECULAR = 1.;
		ALPHA = (ice_opacity + .08 * lip * (1. - ice_opacity)) * strength;
	} else {
		float rim = 1. - smoothstep(.05, .15, edge);
		float streak = smoothstep(.94, 1., sin(at.x * 16. + at.y * 9. + sin(at.y * 3.)));
		vec3 base = vec3(.94,.75,.40);
		ALBEDO = mix(base, vec3(.99,.93,.88), rim * .72 + streak * .13);
		ROUGHNESS = .15;
		EMISSION = base * .11;
		ALPHA = (.48 + rim * .24) * strength;
	}
}
