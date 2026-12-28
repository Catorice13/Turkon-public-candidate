shader_type spatial;
render_mode unshaded, cull_disabled, shadows_disabled, depth_draw_never;

// One mesh at the axle: millrace, lip, overflowing scoops, beads, then river foam.
uniform sampler2D cloud : repeat_enable, filter_linear_mipmap, hint_default_white;
uniform float age;
uniform float turn;
uniform float river;
varying flat float part;
varying flat float seed;
varying float density;
varying vec2 wash;

void vertex() {
	part = VERTEX.z;
	seed = UV2.x;
	float u = UV.x-.5;
	float v = UV.y;
	density = 1.0;
	wash = vec2(u,v-age*.69);
	if (part < .5) {
		VERTEX = vec3(.24+.469*u,1.96-.155*v,-3.324+2.834*v);
	} else if (part < 1.5) {
		float n = textureLod(cloud,vec2(u,v-age*.88),0.0).r-.5;
		VERTEX = vec3(.24+u*(.469-.117*v)+.132*v+.052*n*v,
			1.805-.071*v-.534*v*v,-.49+.642*v+.096*n*v);
		wash = vec2(u,v-age*1.86);
	} else if (part < 3.5) {
		// A scoop leaves a short trailing sheet. Released drops keep their initial velocity.
		bool bead = part > 2.5;
		float t = bead ? fract(age*(1.17+seed*.58)+seed*33.0) : v;
		float a = mod(turn-UV2.y-.157*t,TAU);
		vec2 radial = vec2(sin(a),cos(a));
		float n = textureLod(cloud,vec2(seed+age*.37,t*.39-age*.72),0.0).r;
		density = smoothstep(.12,.5,a)*(1.0-smoothstep(1.25,2.22,a));
		vec2 xy = radial*1.361 + vec2(radial.y,-radial.x)*(.216*t);
		float z = .387 + t*(.171+.256*seed);
		xy.y -= (1.12+.63*seed)*t*t;
		if (bead) {
			xy.x += (.561*seed-.28)*t+.042*u;
			xy.y += (.086+.059*t)*(v-.5);
			density *= 1.0-smoothstep(.68,1.0,t);
		} else {
			// Adjacent pockets unload at different rates; keep their leading edges attached.
			float load = .55+.42*seed+.26*(textureLod(cloud,vec2(seed,age*.15),0.0).r-.5);
			xy.x += (.16+.127*n)*u*(1.0-.673*t)*load+t*(n-.5)*.14;
			z -= u*.127;
			density *= load*(1.0-smoothstep(.27*load,load,t));
		}
		density *= smoothstep(river,river+.13,xy.y);
		VERTEX = vec3(xy,z);
		wash = vec2(u+seed*7.0,t-age*1.62);
	} else if (part < 4.5) {
		VERTEX = vec3(u*3.32,river+.023,(v-.5)*1.61+.14);
		wash = vec2(u*2.0,v-.5);
	} else {
		// Short spray at the point where the headrace strikes the paddles.
		float t = fract(seed*19.+age*(2.15+seed*.9));
		VERTEX = vec3(.38+.39*(seed-.23)*t+.046*u,
			1.298+(.54+.39*seed)*t*(1.-t)-.13*t+.061*(v-.5),
			.013+.38*t*fract(seed*7.31));
		density = .8*smoothstep(.0,.18,t)*(1.-smoothstep(.42,1.,t));
	}
}

void fragment() {
	float n = texture(cloud,wash*vec2(1.63,.63)).r;
	float streak = texture(cloud,wash*vec2(4.2,.61)+n*.16).r;
	float light = smoothstep(.41,.76,streak*.56+n*.44);
	float edge = abs(UV.x-.5)*2.0;
	float coat = 1.0-smoothstep(.68,1.02,edge);
	vec3 blue = mix(vec3(.052,.219,.231),vec3(.41,.746,.699),light);
	vec3 white = vec3(1.29,1.53,1.42);
	float alpha = .81;
	if (part < 1.5) {
		float lip = part>.5 ? smoothstep(.58,.89,UV.y) : 0.0;
		blue = mix(blue,white,clamp(.24*edge+.62*light+.58*lip,0.,1.));
		alpha *= .74+.26*coat;
	} else if (part < 2.5) {
		float cut = smoothstep(.22,.53,streak*.46+.54*n-.21*UV.y);
		alpha = coat*cut*(.71+.26*light);
		blue = mix(blue,white,.19+.68*light);
	} else if (part < 3.5 || part > 4.5) {
		alpha = 1.0-smoothstep(.22,.5,length(UV-.5));
		blue = white;
	} else {
		float d = length(wash);
		float foam = texture(cloud,wash*2.5-vec2(.14,.24)*age).r;
		float eddy = sin(d*38.-age*6.+foam*3.);
		alpha = (1.-smoothstep(.19,.49,d+.12*(foam-.5)))*
			(.12+.6*smoothstep(.44,.79,foam+.089*eddy));
		blue = mix(blue,white,smoothstep(.32,.65,foam));
	}
	ALBEDO = blue;
	ALPHA = alpha*density;
}
