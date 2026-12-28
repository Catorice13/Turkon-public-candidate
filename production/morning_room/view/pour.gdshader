shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "wet.gdshaderinc"

// Seconds relative to the first stream touching the tilted destination.
uniform float seconds;
uniform float fall_seconds;
uniform float grade;
uniform float direction;
varying vec2 sheet;

void vertex() {
	float h = VERTEX.y + 2.8;
	float x = VERTEX.x * direction;
	float fold = sin(4.8*x + h*0.6 + seconds*5.0) + 0.35*sin(11.0*x - h*1.2);
	sheet = vec2(x,h);
	VERTEX.x += direction * (0.105*fold + 0.048*h*h - 0.095*h);
	VERTEX.y = h + VERTEX.x * grade * (1.0-smoothstep(0.0, 3.3, h));
	VERTEX.z += 0.17*fold - 0.045*x*x + 0.44*exp(-h*5.0);
}

// Small parcels of the same falling water outlive the main sheet.
float drops(vec2 q) {
	vec2 cell = floor(q);
	vec2 uv = fract(q)-0.5;
	float rnd = fract(sin(dot(cell,vec2(89.2,34.6)))*4471.31);
	uv += 0.48*(fract(rnd*vec2(17.3,64.8))-0.5);
	return smoothstep(0.18,0.49,rnd)*(1.0-smoothstep(0.028+0.086*rnd,0.073+0.09*rnd,length(uv)));
}

void fragment() {
	float x = sheet.x;
	float h = sheet.y;
	float p = max(0.0, seconds/fall_seconds + 1.0);
	// Accelerate until contact, then carry the streaks past the floor at terminal speed.
	float fall = min(p,1.0);
	float travel = 4.55*(fall*(0.37+0.63*fall) + 1.63*(p-fall));
	vec2 flow = vec2(x*0.33, (h+travel)*0.08);
	float roll = mist(flow);
	float grain = mist(vec2(x*0.96 + 0.32*roll, (h+travel)*0.18));
	float hair = mist(vec2(x*3.2 + roll, (h+travel)*0.38));
	float lag = x*x*0.28 + 0.21*(1.0-cos(x*4.7)) + 0.075*(1.0-cos(x*9.0));
	float front = h - (4.55-travel+lag + (0.5-roll)*0.47*min(1.0,lag));
	float release = max(0.0, seconds-0.038 + 0.009*x*x);
	float tail = 5.65 - 64.0*release*release - h + 0.34*sin(5.1*x) + (roll-0.5)*1.9;
	float width = 1.89 + 0.16*h + 0.28*sin(1.28*h + 1.4) - abs(x-0.18);
	float depth = 0.58*roll + 0.30*grain + 0.12*hair;
	float side = min(width + (depth-0.53)*1.85, (depth-0.26)*3.5 + 0.17 - abs(x)*0.13);
	side -= 0.90*smoothstep(0.17,0.37,seconds);
	float edge = min(side, min(front,tail));
	float bead = drops(vec2(x*3.15,(h+0.53*travel)*1.61)) * smoothstep(-0.78,-0.03,side);
	bead *= smoothstep(-0.52,0.25,front) * smoothstep(-4.5,-1.0,tail);
	bead *= 1.0-smoothstep(-0.18,0.12,edge);
	float coverage = max(smoothstep(-0.089,0.06,edge),bead) * (1.0-smoothstep(3.85,5.56,h));
	coverage *= smoothstep(0.0,0.29,p) * (1.0-smoothstep(0.43,0.56,seconds));
	coverage *= smoothstep(-0.055,0.12,h + (grain-0.53)*0.27);
	float rim = exp(-abs(edge-0.052)*12.0) + 0.44*exp(-abs(edge-0.21)*15.0);
	float gloss = smoothstep(0.56,0.8,0.61*grain+0.39*hair);
	vec3 water = mix(vec3(0.007,0.11,0.17),vec3(0.11,0.53,0.56),depth);
	float foam = 0.79*rim + 0.62*gloss + 0.41*smoothstep(1.4,4.8,h) + 0.43*bead;
	foam += (0.28+0.52*hair)*exp(-abs(h-0.37*grain)*6.7);
	foam += 0.18*exp(-abs(roll-0.47)*39.0);
	ALBEDO = mix(water, vec3(0.75,1.10,1.03), clamp(foam,0.0,1.0));
	ALPHA = coverage * clamp(0.39 + 0.72*depth + 0.36*rim + 0.2*gloss,0.0,0.94);
}
