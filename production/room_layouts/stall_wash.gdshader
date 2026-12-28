shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform sampler2D cloud : repeat_enable, filter_linear_mipmap, hint_default_white;
varying vec3 local;
varying vec2 stone;

void vertex() {
	local = VERTEX;
	stone = (MODEL_MATRIX * vec4(VERTEX,1.0)).xz;
}

void fragment() {
	float wet = texture(cloud, stone * .47).r;
	if (COLOR.r < .5) {
		// A feathered contact wash. The stone and the reflected scene still show through.
		vec2 d = abs(local.xz) - vec2(COLOR.g * 4.0, COLOR.b);
		float shade = 1.0 - smoothstep(-.29, .34, max(d.x,d.y) + .28 * (wet-.5));
		ALBEDO = vec3(.018,.033,.037);
		ALPHA = shade * (.32 + .18 * wet);
	} else {
		float h = local.y / .48;
		float drift = texture(cloud, vec2(stone.x+stone.y, h)*vec2(.24,.43)
			- vec2(TIME*.065,TIME*.091)).r;
		float veil = smoothstep(.28,.77,.7*drift+.3*wet) * smoothstep(.0,.22,h)
			* (1.0-smoothstep(.26,1.0,h)) * (1.0-smoothstep(.55,1.0,abs(local.x)/(4.0*COLOR.g)));
		ALBEDO = vec3(.76,.84,.82);
		ALPHA = .19 * veil;
	}
}
