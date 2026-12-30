shader_type spatial;
render_mode cull_back;
// 花生酱结晶。材质本身不透明；透光感是算出来的：视线从这一面折进去，走到对面那一面有多厚，厚处浓、薄处亮，
// 对面换了一个切面，里面的深浅也跟着跳一下。
uniform vec3 thick : source_color = vec3(0.47, 0.24, 0.07);
uniform vec3 thin : source_color = vec3(0.98, 0.80, 0.46);
// 菱形腰上多宽、半高多高，按模型自己的米算。
uniform vec2 shape = vec2(0.36, 0.72);
// 1 是亮着，0 是暗下去。
uniform float lit = 1.0;

varying vec3 spot;
varying vec3 ray;
varying flat vec3 side;
varying flat vec4 tone;

void vertex() {
	spot = VERTEX;
	side = NORMAL;
	// 每一片自己的深浅；a 是额外多亮。
	tone = COLOR;
	mat4 back = inverse(MODELVIEW_MATRIX);
	// 正交镜头每一点的视线都平行，透视镜头从镜头发散。
	ray = PROJECTION_MATRIX[3][3] > 0.5 ? (back * vec4(0.0, 0.0, -1.0, 0.0)).xyz : VERTEX - (back * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
}

void fragment() {
	vec3 bent = refract(normalize(ray), normalize(side), 0.72);
	float far = 10.0;
	float glint = 0.5;
	for (int i = 0; i < 8; i++) {
		float across = i % 2 == 0 ? 1.0 : -1.0;
		float up = i < 4 ? 1.0 : -1.0;
		vec3 face = (i / 2) % 2 == 0 ? vec3(across / shape.x, up / shape.y, 0.0) : vec3(0.0, up / shape.y, across / shape.x);
		float toward = dot(face, bent);
		if (toward > 0.001) {
			float hit = (1.0 - dot(face, spot)) / toward;
			if (hit < far) {
				far = hit;
				glint = 0.5 + 0.5 * dot(normalize(face), vec3(0.42, 0.79, 0.45));
			}
		}
	}
	float deep = 1.0 - exp(-2.4 * max(far, 0.0));
	vec3 inside = mix(thin, thick, deep) * mix(0.72, 1.30, glint) * tone.rgb;
	float brink = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 3.0);
	ALBEDO = inside * mix(0.42, 1.0, lit);
	EMISSION = inside * lit * (0.10 + 0.45 * (1.0 - deep)) + thin * (0.18 * brink * lit + 1.1 * (tone.a - 1.0));
	ROUGHNESS = mix(0.55, 0.12, lit);
	SPECULAR = 0.7;
}
