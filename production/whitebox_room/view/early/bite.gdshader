shader_type spatial;
render_mode unshaded, depth_draw_always, cull_disabled, shadows_disabled;
// 尖牙夹的暴击：上下两排馍牙在目标身上咬合一下。朝着镜头摆，age 从 0 到 1。
uniform vec3 crumb : source_color = vec3(0.95, 0.88, 0.73);
uniform vec3 baked : source_color = vec3(0.62, 0.36, 0.16);
uniform vec3 oil : source_color = vec3(0.70, 0.27, 0.09);
uniform vec3 ink : source_color = vec3(0.23, 0.13, 0.07);
uniform float age = 0.0;
uniform float seed = 0.0;
varying vec2 cell;
varying vec3 part;

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1)) + seed) * 43758.5); }

void vertex() {
	float jaw = UV2.y;
	float gum = COLOR.b;
	// 张开、猛地合上、咬住颤两下。
	float come = smoothstep(0.0, 0.14, age);
	float snap = smoothstep(0.14, 0.30, age);
	snap *= snap;
	float shut = mix(0.50, 0.035, snap) + (age > 0.30 ? 0.05 * sin((age - 0.30) * 34.0) * exp(-(age - 0.30) * 9.0) : 0.0);
	float bow = UV2.x * 1.25;
	vec3 root = vec3(sin(bow) * 0.46, 0.0, cos(bow) * 0.30 - 0.05);
	vec3 along = normalize(vec3(cos(bow) * 0.46, 0.0, -sin(bow) * 0.30));
	vec3 out_way = vec3(along.z, 0.0, -along.x) * -1.0;
	float turn = UV.x * TAU;
	vec3 p;
	if (gum > 0.5) {
		float thick = 0.105 * sqrt(max(1.0 - pow(abs(UV2.x), 6.0), 0.02));
		p = root + (out_way * cos(turn) * 1.15 + vec3(0.0, sin(turn), 0.0)) * thick;
		NORMAL = normalize(out_way * cos(turn) + vec3(0.0, sin(turn), 0.0));
		p.y += jaw * 0.05;
	} else {
		// 根粗尖细，中间鼓一点，是掰开的馍不是瓷牙。
		float tall = mix(0.14, 0.30, COLOR.g);
		float fat = mix(0.078, 0.010, pow(UV.y, 1.35));
		p = root + (along * cos(turn) + out_way * sin(turn) * 0.85) * fat + vec3(0.0, -jaw * UV.y * tall, 0.0);
		NORMAL = normalize(along * cos(turn) + out_way * sin(turn) + vec3(0.0, -jaw * 0.35, 0.0));
	}
	// 越靠前张得越开，像真的下颌。
	p.y += jaw * (shut * (0.75 + 0.9 * root.z) + 0.10);
	VERTEX = p * mix(0.6, 1.0, come);
	cell = vec2(UV.x, UV.y);
	part = vec3(gum, COLOR.r, jaw);
}

void fragment() {
	vec3 n = normalize(FRONT_FACING ? NORMAL : -NORMAL);
	float rough = hash(floor(cell * vec2(7.0, 9.0)) + part.y * 40.0);
	float gone = smoothstep(0.62, 1.0, age);
	if (rough < gone * 1.05) {
		discard;
	}
	float light = 0.74 + 0.30 * dot(n, normalize(vec3(-0.45, 0.72, 0.53)));
	vec3 tooth = mix(mix(baked, crumb, smoothstep(0.0, 0.35, cell.y)), vec3(0.99, 0.94, 0.80), smoothstep(0.6, 1.0, cell.y));
	tooth = mix(tooth, oil, (1.0 - smoothstep(0.10, 0.46, cell.y + (rough - 0.5) * 0.1)) * 0.75);
	// 馍边朝外烤得焦黄，朝里是白瓤。
	vec3 bread = mix(baked, crumb, 0.12 + 0.20 * rough + 0.45 * smoothstep(0.2, -0.9, n.y * part.z));
	vec3 color = mix(tooth, bread, step(0.5, part.x)) * light;
	// 轮廓一道墨边。
	color = mix(color, ink, smoothstep(0.60, 0.90, 1.0 - abs(n.z)) * 0.8);
	ALBEDO = color;
	ALPHA = smoothstep(0.0, 0.08, age);
}
