shader_type spatial;
render_mode unshaded, cull_disabled, blend_mix, depth_draw_never, fog_disabled;
uniform vec2 head;
uniform vec2 axis;
uniform vec2 tangent;
uniform vec2 extent;
uniform vec4 holes;
uniform float opening;
uniform float gap;
uniform float bank;
uniform float warm;
uniform float clock;
uniform bool echo;
uniform int band;
varying vec2 pos;
varying vec2 st;

void vertex() {
	float along = (UV.x-0.5)*39.0;
	float v = 1.0-UV.y;
	float across = (v-0.5)*(band==0 ? 1.28 : 0.64);
	pos = head+tangent*along+axis*(band==1 ? 0.0 : across);
	float h = band==0 ? 0.055 : (band==1 ? v*1.12 : 0.21+float(band-2)*0.365);
	// Spread the high strands slightly when the curtain is edge-on to the camera.
	float tilt = 0.21*axis.x*axis.x;
	VERTEX = vec3(pos.x-axis.x*tilt*h,h,pos.y);
	st = vec2(along,band==1 ? v : across);
}

void fragment() {
	if (abs(pos.x)>extent.x || abs(pos.y)>extent.y || (bank!=0.0 && pos.x*bank<0.59)) discard;
	vec4 d = abs(holes-st.x);
	float cut = min(min(d.x,d.y),min(d.z,d.w));
	float dist = min(abs(st.x-opening),cut)-gap;
	if (dist<0.0) discard;
	float a = st.x;
	float flow = (echo ? -1.0 : 1.0)*clock;
	float pulse = sin(5.8*a+3.4*flow+sin(9.0*a-2.1*flow));
	float crest = 0.5+0.5*cos(11.0*a+2.7*flow+0.57*sin(7.2*a));
	float fray = smoothstep(0.08,0.56,crest);
	float end = exp(-19.0*dist);
	vec3 dye = echo ? vec3(0.012,0.41,2.55) : vec3(2.6,0.016,0.009);
	vec3 glint = echo ? vec3(0.33,1.66,2.85) : vec3(3.6,0.54,0.22);
	if (band==0) {
		// A soft contact shadow pins the raised threads to the collision line.
		float r = abs(st.y);
		float pool = exp(-6.4*r);
		ALBEDO = dye*0.57+glint*end;
		ALPHA = (0.65*pool+0.21*end)*(1.0-smoothstep(0.3,0.55,r));
	} else if (band==1) {
		float v = st.y;
		float reed = smoothstep(0.88,1.0,crest)*(0.66+0.34*sin(16.0*v+flow*8.0));
		ALBEDO = dye*0.67+glint*(reed+end);
		ALPHA = (0.19+0.25*reed+0.59*end)*smoothstep(0.0,0.14,v)*(1.0-smoothstep(0.74,1.0,v));
	} else {
		float drift = 0.022*sin(8.2*a-4.0*flow+float(band))+0.026*pulse;
		float r = abs(st.y-(echo ? drift : 0.0));
		float hair = 1.0-smoothstep(0.009,0.038+0.5*fwidth(r),r);
		float halo = exp(-14.0*r);
		float bright = band==2 ? 1.0 : (band==3 ? 0.62 : 0.4);
		ALBEDO = dye*(0.65+0.51*halo)+glint*(0.68*hair+end+0.14*crest);
		ALPHA = min(1.0,hair+halo*0.50)*bright;
	}
	if (echo) {
		ALPHA *= (0.34+0.44*fray)*(0.91+0.09*pulse);
		ALBEDO += vec3(0.03,0.36,0.66)*crest;
	}
	ALPHA *= 1.0-warm;
}
