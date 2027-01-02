// 双生花一族共用的厚玻璃：透过它看得见后面，往边上看时后面的东西会歪，边沿一道亮白，朝灯的一面有高光。
// 颜色自己算，不吃房间的灯，所以在哪间房都是同一种干净的粉和蓝。
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;

vec3 through(vec2 uv, vec2 bend) {
	// 三种颜色歪得差一点点，厚玻璃的边上才有那一线彩。
	return vec3(textureLod(screen, uv + bend * 0.88, 0.0).r, textureLod(screen, uv + bend, 0.0).g, textureLod(screen, uv + bend * 1.14, 0.0).b);
}

// n 是视空间法线，view 指向镜头；dye 染成什么颜色；body 这里有多厚，edge 离边沿多近，都是 0 到 1。
// 返回颜色，a 是盖住几成。
vec4 glass(vec2 uv, vec3 n, vec3 view, vec3 dye, float body, float edge) {
	float rim = pow(1.0 - clamp(abs(dot(n, view)), 0.0, 1.0), 2.6);
	vec3 behind = through(uv, vec2(n.x, -n.y) * mix(0.010, 0.040, body));
	vec3 color = min(behind, vec3(2.0)) * mix(vec3(1.0), dye, 0.45 + 0.45 * body);
	// 光在里面走了一段，自己也透着一点亮。
	color += dye * (0.13 + 0.17 * body);
	vec3 away = reflect(-view, n);
	float key = pow(max(dot(away, normalize(vec3(-0.45, 0.78, 0.44))), 0.0), 70.0);
	float sky = smoothstep(0.55, 0.95, dot(away, normalize(vec3(0.30, 0.86, 0.42))));
	color += mix(dye, vec3(1.0), 0.75) * sky * 0.22 + vec3(1.0, 0.99, 0.97) * key * 1.5;
	float line = clamp(edge * 0.88 + rim * 0.42, 0.0, 1.0);
	color = mix(color, mix(dye, vec3(1.0), 0.72) * 1.12, line);
	return vec4(color, clamp(0.70 + 0.30 * line + 0.15 * body + key, 0.0, 1.0));
}

float speck(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }

// 里面的切面：一块一块平的，块与块之间一道细亮线。返回法线往两边偏多少和亮线。
vec3 facets(vec2 p) {
	vec2 cell = floor(p);
	vec2 part = fract(p);
	float first = 9.0;
	float second = 9.0;
	vec2 mine = vec2(0.0);
	for (int y = -1; y <= 1; y++) {
		for (int x = -1; x <= 1; x++) {
			vec2 near = vec2(float(x), float(y));
			vec2 id = cell + near;
			float d = length(near + 0.15 + 0.7 * vec2(speck(id), speck(id + 7.3)) - part);
			if (d < first) {
				second = first;
				first = d;
				mine = id;
			} else if (d < second) {
				second = d;
			}
		}
	}
	return vec3(speck(mine + 2.1) - 0.5, speck(mine + 5.7) - 0.5, 1.0 - smoothstep(0.02, 0.07, second - first));
}
