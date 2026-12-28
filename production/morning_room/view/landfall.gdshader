shader_type spatial;
render_mode unshaded, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled;
#include "wet.gdshaderinc"

uniform float age : hint_range(0.0, 1.0) = 1.0;
uniform float direction;
varying vec2 offset;
varying float lip;

float reach(vec2 d) {
	float ripple = textureLod(cloud, d * 0.38 + 0.51, 0.0).r;
	float curl = textureLod(cloud, d * 1.21 - age * 0.07, 0.0).r;
	float eased = 1.0 - pow(1.0 - min(1.0, age * 1.52), 3.1);
	return 0.15 + eased * (2.02 + (ripple - 0.5) * 1.32 + (curl - 0.5) * 0.45);
}

void vertex() {
	// A broad contact line drains across the floor, not a radial hit at the player's feet.
	float moved = 1.0 - exp(-age*4.2);
	offset = VERTEX.xz*vec2(direction,1.0) - vec2(1.29,0.93)*moved;
	offset.x /= 1.11 + 2.15*exp(-age*7.4);
	vec2 d = offset / max(length(offset),0.001);
	lip = reach(d) - length(offset);
	VERTEX.y += (0.016+0.09*exp(-age*3.2)) * exp(-pow(abs(lip-0.115)*7.4,2.0));
}

void fragment() {
	float r = length(offset);
	vec2 d = offset / max(r, 0.001);
	float grain = mist(offset * 0.64 + age * 0.17);
	float wave = sin(r * 9.0 - age * 19.0 + grain * 4.0);
	vec2 bend = d * (wave * 0.012 + 0.026 * exp(-abs(lip)*3.5));
	vec3 sky = reflected(SCREEN_UV,bend);
	vec3 water = mix(vec3(0.018,0.155,0.185),vec3(0.065,0.39,0.42),grain);
	water += min(sky, vec3(1.25)) * (0.13 + 0.07*wave);
	vec3 foam = vec3(0.62,0.94,0.91);
	float edge = lip + (grain-0.5)*0.15;
	float line = exp(-abs(edge-0.05)*27.0) + 0.55*exp(-abs(edge-0.26)*41.0);
	float contact = abs(offset.y + 0.93*(1.0-exp(-age*4.2)) - 0.19 - (grain-0.5)*0.54);
	line += exp(-contact*5.0) * smoothstep(0.22,0.62,grain) * (1.0-smoothstep(0.18,0.48,age));
	float outer = smoothstep(-0.045,0.045,edge);
	float beads = smoothstep(0.60,0.73,mist(offset*1.8)) * smoothstep(-0.39,-0.13,edge);
	float fade = 1.0-smoothstep(0.40,1.0,age);
	float drying = 1.0-smoothstep(0.45,0.91,age - 0.13*grain - r*0.04);
	ALBEDO = mix(water,foam,clamp(line * (0.40+grain) + 0.13*pow(max(0.0,wave),8.0),0.0,1.0));
	ALPHA = max(outer,beads) * fade * drying * (0.84 + 0.12*grain);
}
