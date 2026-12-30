shader_type spatial;
render_mode cull_back, depth_draw_always, shadows_disabled;
// 花生之心的水晶壳：半透明，正着看几乎是清的，侧着看发白；背面的棱隔着壳看得见，边上有切面的反光。
// 写进深度，好让描边和地上的提示照旧被它挡在后面。
uniform vec3 clear : source_color = vec3(1.0, 0.96, 0.86);
uniform vec3 warm : source_color = vec3(1.0, 0.80, 0.46);
uniform vec2 shape = vec2(0.36, 0.72);
uniform float lit = 1.0;

varying vec3 spot;
varying vec3 ray;
varying flat vec3 side;

void vertex() {
	spot = VERTEX;
	side = NORMAL;
	mat4 back = inverse(MODELVIEW_MATRIX);
	ray = PROJECTION_MATRIX[3][3] > 0.5 ? (back * vec4(0.0, 0.0, -1.0, 0.0)).xyz : VERTEX - (back * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
}

void fragment() {
	// 视线折进壳里，先碰到背后哪一面、离第二近的一面差多少：差得少的地方就是背后的一条棱。
	vec3 bent = refract(normalize(ray), normalize(side), 0.72);
	float first = 10.0;
	float second = 10.0;
	float glint = 0.5;
	for (int i = 0; i < 8; i++) {
		float across = i % 2 == 0 ? 1.0 : -1.0;
		float high = i < 4 ? 1.0 : -1.0;
		vec3 face = (i / 2) % 2 == 0 ? vec3(across / shape.x, high / shape.y, 0.0) : vec3(0.0, high / shape.y, across / shape.x);
		float toward = dot(face, bent);
		if (toward > 0.001) {
			float hit = max((1.0 - dot(face, spot)) / toward, 0.0);
			if (hit < first) {
				second = first;
				first = hit;
				glint = 0.5 + 0.5 * dot(normalize(face), vec3(0.42, 0.79, 0.45));
			} else {
				second = min(second, hit);
			}
		}
	}
	float ridge = 1.0 - smoothstep(0.0, 0.045, second - first);
	float brink = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.2);
	ALBEDO = mix(clear, warm, 0.35 * (1.0 - glint)) * mix(0.5, 1.0, lit);
	EMISSION = clear * lit * (0.10 * ridge + 0.16 * brink + 0.10 * glint * glint);
	ALPHA = clamp(0.09 + 0.50 * brink + 0.26 * ridge + 0.14 * glint * glint, 0.0, 0.92);
	ROUGHNESS = mix(0.35, 0.05, lit);
	SPECULAR = 0.9;
}
