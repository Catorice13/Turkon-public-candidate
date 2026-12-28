shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform sampler2D scene : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform sampler2D cloud : repeat_enable, filter_linear_mipmap;
uniform vec2 focus;
uniform vec2 mouth;
uniform float phase;
uniform float direction;
uniform float pull;
uniform float crest;
uniform bool two_banks = false;

void fragment() {
	vec2 aspect = vec2(SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x, 1.0);
	vec2 d = (SCREEN_UV - focus) * aspect;
	float r = length(d);
	float angle = direction * (phase - 0.5) * 3.8;
	vec2 axis = vec2(cos(angle), sin(angle));
	vec2 cross_axis = vec2(-axis.y, axis.x);
	vec2 q = vec2(dot(d, axis), dot(d, cross_axis));
	vec2 mist_uv = q * vec2(0.47, 1.05) + vec2(0.19, phase * 0.36);
	float tide = texture(cloud, mist_uv).r;
	float silk = texture(cloud, mist_uv * vec2(2.3, 5.5) - vec2(phase * 0.32, 0.0)).r;
	float wash = 0.72 * tide + 0.28 * silk;
	float plane = q.y + (phase - 0.49) * 1.7 + (wash - 0.5) * 0.34;
	float sheet = exp(-abs(plane) * 9.0);
	float center = exp(-r * r * 7.0);
	vec2 swirl = vec2(-d.y, d.x) * direction;
	vec2 bend = (cross_axis * (wash - 0.5) * 0.105 + swirl * (0.23 * center + 0.065)) * crest;
	bend += cross_axis * 0.034 * sheet * pull;
	vec2 uv = SCREEN_UV + (bend - d * (0.11 * pull + 0.16 * crest)) / aspect;
	vec2 motion = (swirl * 0.19 - d * 0.22 + cross_axis * 0.028) * crest / aspect;
	float lod = (1.85 + 2.35 * center) * crest + 0.56 * pull * sheet;
	vec3 light = vec3(0.0);
	for (int i = -3; i <= 3; i++) {
		light += textureLod(scene, uv + motion * (float(i) / 6.0), lod).rgb / 7.0;
	}
	// A moving, backlit water surface, not a uniform fade over the image.
	vec3 fog = mix(vec3(0.19, 0.52, 0.57), vec3(0.86, 0.96, 0.90), smoothstep(0.18, 0.77, wash));
	fog += vec3(0.18, 0.11, 0.04) * smoothstep(-0.4, 0.35, q.x);
	float veil = crest * (0.08 + 0.60 * center + 0.18 * wash) + 0.12 * sheet * pull;
	light = mix(light, fog, min(0.95, veil));
	if (two_banks) {
		// Two skies meet edge-on at the crest. Refract through the body of
		// the wave here, then let the destination emerge through its foam.
		float depth = 1.0 - smoothstep(.048, .235, abs(phase-.51)+.084*(wash-.49));
		light = mix(light, fog + .09*silk, depth);
	}
	float lip = exp(-abs(plane) * 150.0) + 0.4 * exp(-abs(plane - 0.023 * silk) * 260.0);
	light += vec3(0.62, 0.83, 0.78) * (0.42 * lip + sheet * 0.13) * pull * smoothstep(0.28, 0.59, silk);
	if (phase > 0.61 && phase < 0.87) {
		vec2 flow = (SCREEN_UV - mouth) * aspect;
		float thread = texture(cloud, vec2(flow.x*4.4+flow.y*0.83*direction,flow.y*0.59-phase*1.75)).r;
		float fall = smoothstep(0.61,0.72,phase)*(1.0-smoothstep(0.72,0.87,phase));
		float mask = exp(-flow.x*flow.x*6.4) * (1.0-smoothstep(0.0,0.32,flow.y-(phase-0.67)*2.0));
		vec3 stream = mix(vec3(0.21,0.60,0.65),vec3(0.84,0.99,0.96),smoothstep(0.30,0.71,thread));
		light = mix(light, stream, mask*fall*0.46);
	}
	COLOR = vec4(light, 1.0);
}
