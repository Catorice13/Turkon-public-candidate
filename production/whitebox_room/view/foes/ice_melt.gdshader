shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;

uniform float age : hint_range(0., 1.) = 0.;

void fragment() {
	// The scoop flattens first; the heavier folds creep outward and settle.
	vec2 p = UV * 2. - 1.;
	float spread = 1. - pow(1. - age, 6.);
	float settle = smoothstep(.08, .78, age);
	float a = atan(p.y, p.x + .00001);
	float r = length(p);
	float folds = .08 * sin(3. * a + .6) + .06 * sin(5. * a - .8) + .024 * cos(8. * a);
	float radius = .22 + .28 * spread + .095 * settle + folds * spread * (1. - .55 * settle);
	float d = radius - r;
	// A few small drops land just beyond the main pool.
	vec2 q = p / (.42 + .58 * spread);
	d = max(d, .077 - length(q - vec2(.74, .23)));
	d = max(d, .049 - length(q - vec2(-.24, -.79)));
	d = max(d, .063 - length(q - vec2(-.69, .41)));
	if (d < -.016) { discard; }
	float rim = 1. - smoothstep(.0, .065, d);
	float swirl = smoothstep(-.35, .65, sin(2. * a + 8. * r - spread)) * smoothstep(.04, .34, r);
	vec3 cream = mix(vec3(1., .78, .65), vec3(1., .37, .42), swirl * .78);
	ALBEDO = mix(cream, vec3(.83, .28, .34), rim * .48);
	NORMAL_MAP = vec3(.5 + .32 * rim * vec2(cos(a), -sin(a)), 1.);
	ROUGHNESS = .22;
	SPECULAR = .72;
	ALPHA = .89 * smoothstep(-.016, .016, d) * (1. - smoothstep(.25, 1., age));
}
