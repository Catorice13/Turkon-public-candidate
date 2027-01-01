shader_type spatial;
render_mode specular_schlick_ggx;

varying vec3 die;
uniform bool game_distance = false;

void vertex() {
	die = VERTEX;
}

// Two soft reflected strips keep the metal readable in rooms with no reflection probe.
void fragment() {
	vec3 reflected = reflect(-VIEW, NORMAL);
	vec2 p = die.xz;
	float polish = 0.5 + 0.5 * sin(p.x * 1050.0 + p.y * 60.0 + sin(p.y * 93.0));
	float sweep = dot(reflected, vec3(0.82, 0.39, 0.16)) + 2.75*p.x - 2.1*p.y;
	float broad = 1.0 - smoothstep(0.04, 0.48, abs(sweep-0.23));
	float strip = 1.0 - smoothstep(0.01, 0.126, abs(sweep+0.48));
	float edge = pow(1.0 - clamp(dot(VIEW, NORMAL), 0.0, 1.0), 2.3);
	float facet = smoothstep(0.13, 0.66, COLOR.g);
	vec3 tint = COLOR.rgb;
	ALBEDO = tint * 0.49;
	METALLIC = 0.87;
	ROUGHNESS = 0.40 - 0.13 * facet + 0.028 * polish;
	float ridge = 1.0 - smoothstep(0.025,0.31,abs(sweep-0.74));
	float energy = 0.074 + 0.17*facet + (0.26*broad + 0.47*strip + 0.23*ridge) * (0.24+facet);
	if (game_distance) {
		energy += 0.08 + 0.32*facet;
	}
	EMISSION = tint * energy + vec3(0.21,0.16,0.09) * facet * (strip + edge);
}
