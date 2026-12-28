shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform float t;
uniform float radius;
uniform vec3 forward;
uniform bool friendly;
varying vec4 ink;

void vertex() {
	vec3 dir = vec3(UV.x,0.,UV.y);
	float lead = friendly ? max(0.,dot(dir,forward)) : 0.5;
	float seed = UV2.y;
	vec3 tone = friendly ? pow(COLOR.rgb,vec3(2.2)) : mix(vec3(1.,0.10,0.032),vec3(1.,0.70,0.23),seed);
	float alpha;
	if (UV2.x < 1.5) {
		float life = clamp((t-0.09*seed)/(0.67+0.21*seed),0.,1.);
		float curl = sin(life*3.14159);
		float grow = 1.-pow(1.-life,4.);
		VERTEX *= (0.32+1.21*curl)*(0.83+0.45*seed);
		VERTEX += dir*radius*(0.30+lead*0.25+seed*0.27)*grow;
		VERTEX.y += 0.31+life*(0.49+seed*0.77)+0.21*curl;
		if (friendly) {
			tone = mix(seed>0.73 ? vec3(1.0,0.31,0.012) : vec3(0.005,0.52,0.49),tone,smoothstep(0.,0.83,NORMAL.y));
		}
		tone *= 0.75+0.42*NORMAL.y;
		alpha = smoothstep(0.,0.08,life)*(1.-smoothstep(0.21,1.,life))*0.79;
	} else if (UV2.x < 2.5) {
		float life = clamp((t-0.11*seed)/(0.74+0.15*seed),0.,1.);
		float a = 8.*life+seed*13.;
		VERTEX.xy = mat2(vec2(cos(a),sin(a)),vec2(-sin(a),cos(a)))*VERTEX.xy;
		VERTEX *= (1.-life)*(0.84+seed*1.39);
		VERTEX += dir*radius*(0.55+seed*0.4+0.46*lead)*(1.-pow(1.-life,3.));
		VERTEX.y += 0.22+life*(1.-life)*(1.44+5.45*seed+lead);
		tone *= 1.8;
		alpha = smoothstep(0.,0.05,life)*(1.-smoothstep(0.54,0.99,life));
	} else if (UV2.x < 3.5) {
		float p = clamp(t*2.94,0.,1.);
		vec3 ray = normalize(dir+vec3(0.,0.11+seed*0.83,0.));
		vec3 wing = normalize(cross(ray,vec3(0.,0.,1.)));
		VERTEX = wing*VERTEX.x*(2.3-p*2.)+ray*(VERTEX.y*(1.-p)*(1.0+lead)+radius*(0.09+0.89*p)*(0.65+0.54*lead));
		VERTEX.y += 0.33;
		tone *= 2.9;
		alpha = 1.-smoothstep(0.18,1.,p);
	} else {
		VERTEX *= radius*(1.-pow(1.-min(1.,0.16+t*2.2),3.));
		alpha = 1.-smoothstep(0.12,0.48,t);
		tone *= 1.67;
	}
	ink = vec4(tone,alpha);
}
void fragment() {
	ALBEDO = ink.rgb;
	ALPHA = ink.a;
}
