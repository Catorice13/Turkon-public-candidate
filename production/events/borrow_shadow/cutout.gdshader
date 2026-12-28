shader_type spatial;
render_mode unshaded, cull_disabled, fog_disabled;

uniform sampler2D cloud : repeat_enable, filter_linear_mipmap;
uniform vec3 foot;
uniform vec4 dye : source_color = vec4(0.0);
varying vec2 paper;

void vertex() {
	// Project every overlapping part onto the same sheet, anchored at the feet.
	paper = (MODELVIEW_MATRIX*vec4(VERTEX,1.0)-VIEW_MATRIX*vec4(foot,1.0)).xy;
}

void fragment() {
	vec2 q = vec2(paper.x+paper.y*0.29,paper.y-0.17*paper.x);
	float bloom = texture(cloud,q*vec2(0.72,0.93)+0.51).r;
	float dry = texture(cloud,q*vec2(0.49,5.7)+0.13*bloom).r;
	float wash = 1.0-smoothstep(0.29,0.79,q.y+0.38*(bloom-0.5));
	float drag = smoothstep(0.59,0.76,dry)*smoothstep(0.39,0.64,bloom);
	vec3 ink = mix(vec3(0.004,0.003,0.009),vec3(0.024,0.021,0.036),bloom*bloom);
	ink = mix(ink,vec3(0.074,0.068,0.085),wash*(0.37+0.59*dry));
	float load = smoothstep(0.14,0.91,1.14-q.y+0.47*(bloom-0.5));
	ink += dye.rgb*dye.a*(0.11+0.17*bloom+load*0.93);
	ALBEDO = mix(ink,vec3(0.40,0.34,0.24),drag*(0.28+0.58*wash));
}
