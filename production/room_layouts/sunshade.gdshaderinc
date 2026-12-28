// Only tall tea-house pieces use this cloth treatment. Keep shadows and water reflections solid.
#include "../mall_room/see_through/see_through.gdshaderinc"
uniform sampler2D cloud : repeat_enable, filter_linear_mipmap, hint_default_white;
varying vec3 world;
varying vec3 here;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	here = VERTEX;
}

void fragment() {
	// Only the main camera sees Mirror.REAL (2).
	bool main_view = (CAMERA_VISIBLE_LAYERS & 2u) != 0u;
#ifdef VEIL
	if (!main_view) discard;
	float fade = see_through(world, false);
	if (fade <= 0.004) discard;
	ALPHA = mix(1.0, see_keep(world, 0.14), fade);
#else
	if (!IN_SHADOW_PASS && main_view && see_through(world, false) > 0.004) discard;
#endif
	vec3 base = pow(COLOR.rgb, vec3(2.2));
	float weave = texture(cloud, here.xz * vec2(0.83, 1.62) + here.y * 0.25).r;
	float damp = smoothstep(0.43, 0.71, texture(cloud, here.xz * vec2(0.92, 0.22)).r);
	ALBEDO = base * (0.79 + 0.42 * weave);
	ROUGHNESS = 0.59;
	if (COLOR.a > 0.5 && COLOR.a < 0.58) {
		ALBEDO *= mix(vec3(1.0), vec3(0.56, 0.66, 0.72), damp);
		BACKLIGHT = base * 0.33;
		ROUGHNESS = 0.91 - 0.40 * damp;
	} else if (COLOR.a < 0.10) {
		EMISSION = base * 2.6;
	} else if (COLOR.a < 0.3) {
		ROUGHNESS = 0.18;
	}
}
