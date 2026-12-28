shader_type spatial;
render_mode unshaded, depth_draw_never, shadows_disabled;
#include "../../morning_room/view/wet.gdshaderinc"
uniform float spread;
uniform bool passage = false;
uniform float gather : hint_range(0.0,1.0) = 0.0;

void fragment() {
	vec2 p = UV * 2.0 - 1.0;
	float radius = length(p);
	float wave = sin(radius*31.0 - TIME*6.0) * (0.006 + 0.014*(1.0-spread));
	float r = radius + 0.115*(mist(p * 0.65)-0.5);
	vec3 image = reflected(SCREEN_UV, p * wave);
	float rim = smoothstep(spread-0.11,spread-0.025,r);
	ALBEDO = vec3(0.008, 0.068, 0.073) + image * vec3(0.47,0.54,0.57) + vec3(0.19,0.32,0.29)*rim;
	ALPHA = (1.0-smoothstep(spread-0.055,spread,r))*0.89*level;
	if (passage) {
		// The fine waterline is the playable boundary; only the wet fringe wanders.
		float shore = abs(radius-spread);
		float line = 1.0-smoothstep(0.005,0.021+fwidth(radius),shore);
		float wash = mist(p*0.77 + vec2(TIME*0.025,0.0));
		float ring = fract(radius*2.3+TIME*0.44+0.10*wash);
		float curl = exp(-abs(ring-0.5)*19.0)*smoothstep(0.22,0.74,wash);
		float pulse = exp(-abs(radius-spread*(1.0-gather))*30.0)*smoothstep(0.0,0.10,gather);
		vec3 deep = vec3(0.007,0.105,0.12) + vec3(0.012,0.10,0.11)*wash;
		vec3 tint = mix(vec3(0.49,0.88,0.82),vec3(1.42,0.94,0.35),gather);
		ALBEDO = mix(deep + 0.34*image, tint, clamp(line+0.43*curl+0.93*pulse,0.0,1.0));
		ALPHA = (1.0-smoothstep(spread+0.015,spread+0.085,r)) * 0.94 * level;
	}
}
