shader_type spatial;
render_mode cull_back;
// 石栏、木器、布棚、竹屉、陶缸、灯笼共用一种材质，靠顶点色的透明度区分，见 shape.gd。
uniform sampler2D cloud : repeat_enable, filter_linear_mipmap, hint_default_white;
uniform vec3 moss : source_color = vec3(0.30, 0.37, 0.24);
uniform float lamp = 2.6;
varying vec3 here;
varying vec3 face;

float mist(vec2 p) { return texture(cloud, p).r; }

void vertex() {
	// 成批摆放的小件另带一个偏移，免得每根石柱花纹都一样。
	here = VERTEX + INSTANCE_CUSTOM.xyz;
	face = NORMAL;
}

void fragment() {
	float kind = COLOR.a;
	vec3 base = pow(COLOR.rgb, vec3(2.2));
	vec3 w = abs(face);
	vec2 q = w.y > 0.6 ? here.xz : (w.x > w.z ? here.zy : here.xy);
	float fine = mist(q * 1.3 + here.x * 0.07);
	float broad = mist(q * 0.21 + 0.31 + here.z * 0.013);
	float up = clamp(face.y, 0.0, 1.0);
	ROUGHNESS = 0.8;
	SPECULAR = 0.4;
	if (kind > 0.9) {
		base *= (0.72 + 0.56 * fine) * mix(0.82, 1.14, broad);
		if (here.y < -0.05 && up < 0.5) {
			// 岸壁的石层。越往下越湿、越绿。
			float course = fract(here.y / 0.27);
			float row = floor(here.y / 0.27);
			float joint = fract((w.x > w.z ? here.z : here.x) / 0.95 + row * 0.41);
			float line = max(1.0 - smoothstep(0.02, 0.09, min(course, 1.0 - course)), 1.0 - smoothstep(0.008, 0.03, min(joint, 1.0 - joint)));
			base *= 1.0 - 0.55 * line;
			float wet = smoothstep(-0.18, -0.50, here.y + (broad - 0.5) * 0.25);
			base = mix(base, base * vec3(0.42, 0.50, 0.46), wet);
			ROUGHNESS = mix(0.8, 0.28, wet);
		} else {
			base = mix(base, moss * (0.7 + 0.6 * fine), smoothstep(0.55, 0.75, broad) * (0.25 + 0.45 * up));
			ROUGHNESS = mix(0.78, 0.42, up * broad);
		}
	} else if (kind > 0.7) {
		float grain = mist(vec2(q.x * 0.35, q.y * 3.1));
		base *= 0.62 + 0.72 * grain;
		ROUGHNESS = 0.62 - 0.2 * up;
	} else if (kind > 0.5) {
		base *= 0.84 + 0.3 * fine;
		ROUGHNESS = 0.95;
		SPECULAR = 0.15;
		BACKLIGHT = base * 0.75;
	} else if (kind > 0.3) {
		base *= 0.70 + 0.55 * mist(vec2(q.x * 0.6, q.y * 5.0));
		ROUGHNESS = 0.55;
	} else if (kind > 0.1) {
		base *= 0.9 + 0.2 * fine;
		ROUGHNESS = 0.16;
		SPECULAR = 0.6;
	} else {
		EMISSION = base * lamp;
		base *= 0.4;
	}
	ALBEDO = base;
}
