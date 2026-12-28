shader_type canvas_item;
render_mode unshaded;
uniform sampler2D cloud : repeat_enable, filter_linear_mipmap;
uniform vec2 source;
uniform float age : hint_range(0.0,1.0);
uniform float large : hint_range(0.0,1.0);

float hash(vec2 p) {
	vec3 q = fract(p.xyx * vec3(0.1031,0.11369,0.13787));
	q += dot(q,q.yzx+19.19);
	return fract((q.x+q.y)*q.z);
}

vec3 pigment(float k) {
	if (k < 0.20) { return vec3(0.29,0.44,0.48); }
	if (k < 0.42) { return vec3(0.22,0.59,0.57); }
	if (k < 0.56) { return vec3(0.81,0.53,0.43); }
	if (k < 0.71) { return vec3(0.84,0.68,0.43); }
	if (k < 0.84) { return vec3(0.57,0.48,0.59); }
	return vec3(0.46,0.68,0.59);
}

// Broken bundles of hairs in polar coordinates, with a dry pigment rim.
vec4 sweep(vec2 p, float t, float seed, float count, float scale, float tooth) {
	float r = length(p);
	float a = atan(p.y,p.x+0.00001) / TAU + 0.5;
	float bend = 0.067*r*sin(seed*4.3) + 0.025*sin(r*6.0+seed) + 0.017*tooth;
	float section = fract(a + bend + seed*0.34)*count;
	vec2 key = vec2(floor(section), seed);
	float pick = hash(key);
	float spread = hash(key+17.47);
	float tip = scale*(0.21+0.84*spread);
	float push = 1.0-pow(1.0-clamp(t*(2.5+pick),0.0,1.0),3.0);
	float u = r/max(0.001,tip);
	float side = fract(section)-0.5 + (pick-0.5)*0.31;
	float hairs = texture(cloud,vec2(side*1.86+seed,u*0.095+spread)).r;
	float taper = (0.28+0.56*pick)*(1.0-0.68*u) + 0.17*sin(u*4.4);
	float brush = min(taper-abs(side)*1.37,(push-u)*1.64);
	float line = brush+0.49*(hairs-0.49)+0.27*tooth;
	float bleed = smoothstep(-0.22,0.07,line);
	float body = smoothstep(-0.018,0.07,line);
	float dry = 1.0-smoothstep(0.16+0.28*u,0.49+0.29*u,t+tooth*0.36);
	float coverage = (0.32*bleed+0.68*body)*dry*smoothstep(0.0,0.065,t);
	vec3 colour = pigment(hash(key+7.1));
	colour *= 1.0-0.13*exp(-abs(line-0.02)*34.0);
	return vec4(colour,coverage);
}

// Dabs stay where they hit. The outer ones dry last, independent of camera motion.
vec4 stains(vec2 p, float r, float rim, float cells, float seed, float tooth) {
	vec2 grid = mat2(vec2(0.8,0.6),vec2(-0.6,0.8))*p*cells + seed;
	vec2 id = floor(grid);
	float key = hash(id);
	vec2 v = fract(grid)-0.5 + 0.47*(vec2(hash(id+3.0),hash(id+19.0))-0.5);
	vec2 axis = normalize(grid-seed+vec2(0.0001));
	v += axis*dot(axis,v)*(-0.52+rim*0.4);
	float reach = 0.02 + (0.21+rim*0.10)*pow(key,3.6);
	float d = length(v) / reach + 0.82*tooth;
	float paper = 0.33*(1.0-smoothstep(0.87,1.33,d)) + 0.67*(1.0-smoothstep(0.91,1.0,d));
	float arrival = min(0.31,0.045+0.18*r) + 0.075*hash(id+4.5);
	float life = smoothstep(arrival-0.048,arrival,age)*(1.0-smoothstep(0.31+0.34*rim,0.72+rim*0.27,age));
	vec3 colour = pigment(hash(id+2.3))*(1.0-0.19*exp(-abs(d-0.9)*15.0));
	return vec4(colour,paper*life);
}

void lay(inout vec4 sheet, vec4 paint, float amount) {
	float a = clamp(paint.a*amount,0.0,1.0);
	sheet.rgb = mix(sheet.rgb,paint.rgb,a);
	sheet.a = 1.0-(1.0-sheet.a)*(1.0-a);
}

void fragment() {
	vec2 aspect = vec2(SCREEN_PIXEL_SIZE.y/SCREEN_PIXEL_SIZE.x,1.0);
	vec2 p = (UV-source)*aspect;
	vec2 frame = min(UV,1.0-UV)*aspect;
	float rim = 1.0-smoothstep(0.0,0.22,min(frame.x,frame.y));
	float r = length(p);
	float broad = texture(cloud,p*1.15+0.24).r-0.5;
	float grain = texture(cloud,p*6.3).r-0.5;
	float fiber = texture(cloud,p*29.0).r-0.5;
	float tooth = 0.63*grain+0.34*fiber;
	float wide = length(max(source,1.0-source)*aspect);
	float size = wide*(0.86+large*0.21);
	vec2 offset = vec2(broad,texture(cloud,p*1.37+0.58).r-0.5);
	vec2 flow = p + offset*(0.13+0.17*exp(-r*5.0)) + grain*0.013;
	vec4 wash = vec4(0.79,0.76,0.66,0.0);
	lay(wash,sweep(flow,age,1.2,13.0,size,tooth),0.88);
	lay(wash,sweep(flow.yx-offset*0.19,age-0.045,2.8,17.0,size*0.85,tooth),0.78);
	lay(wash,sweep(p-offset*0.17,age-0.095,4.9,23.0,size*0.61,tooth),0.52+0.28*large);
	float bloom = (1.0-smoothstep(0.04,0.22,r+0.24*broad+0.11*tooth))*smoothstep(0.0,0.058,age);
	lay(wash,vec4(mix(vec3(0.30,0.45,0.49),vec3(0.44,0.67,0.61),smoothstep(-0.12,0.19,broad)),bloom),0.87*(1.0-smoothstep(0.15,0.39,age)));
	// A few broad, waterloaded stains carry beyond the edges of the frame.
	float pool = smoothstep(0.055,0.24,broad+0.62*tooth+0.36*rim-0.17);
	float linger = smoothstep(0.17,0.34,age)*(1.0-smoothstep(0.58,0.99,age));
	lay(wash,vec4(pigment(texture(cloud,p*0.81).r),pool*linger*rim),0.54);
	lay(wash,stains(p,r,rim,6.2,1.48,tooth),0.8);
	lay(wash,stains(p,r,rim,16.8,4.11,tooth),0.85);
	lay(wash,stains(p,r,rim,49.0,0.51,tooth),0.42+0.28*large);
	COLOR = vec4(wash.rgb + fiber*0.034, wash.a*(0.77+0.09*large));
}
