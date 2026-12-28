shader_type spatial;
render_mode unshaded, blend_mix, cull_disabled, depth_draw_never, fog_disabled;
// Only the opaque pass is reflected. Neither mouth can feed itself back.
uniform sampler2D scene : hint_screen_texture, filter_linear, repeat_disable;
uniform vec2 here;
uniform vec2 there;
uniform vec2 aim;
uniform bool sun;
uniform bool paired;
uniform bool cursor;
uniform bool allowed;
uniform float age;
uniform float clock;
varying vec2 offset;

void vertex() {
	offset = VERTEX.xz;
}

float line(float d, float w) {
	return 1.0-smoothstep(w,w+0.019,abs(d));
}

void fragment() {
	float t = clock*(sun ? -1.0 : 1.0);
	vec2 p = offset;
	float r = length(p);
	float a = atan(p.y,p.x);
	vec3 dye = sun ? vec3(1.0,0.38,0.025) : vec3(0.015,0.78,0.84);
	vec3 ink = sun ? vec3(0.26,0.035,0.008) : vec3(0.004,0.062,0.13);
	float flow = sin(a*3.0-3.0*t+sin(a*7.0+t))*0.019+sin(a*6.0+t*3.0)*0.011;
	float radius = r+flow;
	float forward = dot(p,aim);
	float side = abs(p.x*aim.y-p.y*aim.x);
	float fin = smoothstep(0.62,0.72,forward)*(1.0-smoothstep(1.03,1.08,forward+side*1.72));
	if (cursor) {
		float dash = smoothstep(-0.35,0.1,cos(a*14.0-clock*1.9));
		float edge = line(r-0.77,0.013);
		vec3 tone = allowed ? (paired ? dye*2.0 : vec3(0.85,1.0,0.9)) : vec3(1.0,0.22,0.095);
		ALBEDO = tone+fin*0.65;
		ALPHA = max(fin,edge*(paired ? 0.96 : 0.62)*(allowed ? 0.52+dash*0.48 : 0.58*dash));
	} else {
		float wave = sin(34.0*r-t*8.0+sin(3.0*a))*0.037;
		vec2 uv = there+(SCREEN_UV-here)*(1.92+wave+flow*4.0);
		vec3 glimpse = textureLod(scene,uv,0.0).rgb;
		float depth = smoothstep(0.08,0.69,radius);
		vec3 pool = mix(paired ? glimpse*0.87 : dye*0.27,ink,0.13+0.8*depth);
		pool += dye*0.10*(wave*16.0+0.5)*depth;
		float leaf = pow(0.5+0.5*cos(a*12.0+t*1.6),4.0);
		float edge = sun ? 0.736+0.105*leaf : 0.77+0.052*sin(a+t*2.1);
		float filament = line(radius-edge,0.015)+line(radius-0.593,0.009);
		float stroke = smoothstep(0.51,0.68,radius)*(1.0-smoothstep(edge-0.03,edge,radius));
		float glint = pow(0.5+0.5*sin(a*3.0-3.2*t+4.0*r),5.0);
		float halo = exp(-8.0*abs(radius-0.708));
		float wake = max(0.0,1.0-age*2.2)*line(radius-0.6-age*1.2,0.019);
		vec3 color = pool+dye*(0.77*halo+stroke+filament*1.84+glint*halo*1.9+wake);
		color += (sun ? vec3(1.0,0.8,0.32) : vec3(0.54,1.0,0.92))*(filament*0.63+glint*stroke+fin*1.5);
		ALBEDO = color+dye*fin;
		ALPHA = max(max(fin,wake),max(1.0-smoothstep(edge,edge+0.055,radius),halo*0.58));
	}
}
