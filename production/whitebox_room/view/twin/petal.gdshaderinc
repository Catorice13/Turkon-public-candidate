// 一片花瓣的形状，大花、水上的小花和浪尖上的花瓣共用。
// u 从根到尖 0 到 1，v 从左到右 -1 到 1；side 是 1 的那一面朝里朝上，-1 是背面，两面在边上合拢，所以是有厚度的一整块。
// 花瓣朝 +x 伸出去，y 朝上。lean 是根部抬起多少，curl 是到尖上又往上弯了多少，都是弧度；far 多长，wide 半宽，cup 两边兜起几成，thick 最厚处的一半。
vec3 petal(float u, float v, float side, float lean, float curl, float far, float wide, float cup, float thick) {
	float k = abs(curl) < 0.002 ? 0.002 : curl;
	float turn = lean + k * u;
	vec3 spine = vec3((sin(turn) - sin(lean)) / k, (cos(lean) - cos(turn)) / k, 0.0) * far;
	vec3 up = vec3(-sin(turn), cos(turn), 0.0);
	// 中段偏前最宽，尖是尖的。
	float half_width = wide * pow(max(sin(PI * pow(clamp(u, 0.0, 1.0), 0.74)), 0.0), mix(0.72, 1.35, u));
	float body = thick * sqrt(max(1.0 - v * v, 0.0)) * smoothstep(0.0, 0.12, u) * (1.0 - smoothstep(0.72, 1.0, u));
	return spine + vec3(0.0, 0.0, 1.0) * v * half_width + up * (cup * v * v * half_width + side * body);
}

vec3 petal_normal(float u, float v, float side, float lean, float curl, float far, float wide, float cup, float thick) {
	float a = clamp(u, 0.03, 0.95);
	float b = clamp(v, -0.93, 0.93);
	vec3 along = petal(a + 0.02, b, side, lean, curl, far, wide, cup, thick) - petal(a - 0.02, b, side, lean, curl, far, wide, cup, thick);
	vec3 over = petal(a, b + 0.04, side, lean, curl, far, wide, cup, thick) - petal(a, b - 0.04, side, lean, curl, far, wide, cup, thick);
	return normalize(cross(over, along)) * side;
}
