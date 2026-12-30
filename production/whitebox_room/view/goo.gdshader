shader_type spatial;
render_mode cull_disabled, depth_draw_never, shadows_disabled;
// 铺在地上的一摊糯米：外沿就是粘脚的边，和判定是同一段、同一个半宽。边上鼓起一圈，中间有几道拉丝的光。
uniform vec3 dough : source_color = vec3(0.60, 0.72, 0.47);
uniform vec3 shade : source_color = vec3(0.36, 0.50, 0.33);
// 两端，单位米，相对面片中心；half_size 是面片半边长。
uniform vec2 from = vec2(0.0);
uniform vec2 to = vec2(0.0, 1.0);
uniform vec2 half_size = vec2(1.0);
uniform float half_width = 1.0;
uniform float presence = 1.0;

varying vec2 at;
varying vec2 world;

void vertex() {
	at = VERTEX.xz * 2.0 * half_size;
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xz;
}

void fragment() {
	vec2 way = to - from;
	float along = clamp(dot(at - from, way) / max(dot(way, way), 0.0001), 0.0, 1.0);
	vec2 out_way = at - from - way * along;
	float off = length(out_way);
	float depth = half_width - off;
	if (depth <= 0.0) {
		discard;
	}
	float lip = 1.0 - smoothstep(0.0, 0.22, depth);
	float bump = sin(world.x * 7.0 + 1.7 * sin(world.y * 3.1)) * sin(world.y * 6.0 + 1.3 * sin(world.x * 2.7));
	float strand = smoothstep(0.90, 1.0, sin(world.x * 5.0 - world.y * 8.0 + 1.8 * sin(world.y * 2.0)));
	vec2 lean = out_way / max(off, 0.001) * lip * 0.75 + vec2(bump, -bump) * 0.06;
	NORMAL = normalize(mat3(VIEW_MATRIX) * vec3(lean.x, 1.0, lean.y));
	ALBEDO = mix(dough, shade, 0.55 * smoothstep(0.10, 0.0, depth) + 0.10 * bump) + 0.10 * strand;
	ROUGHNESS = 0.30;
	SPECULAR = 0.6;
	ALPHA = presence * smoothstep(0.0, 0.03, depth) * 0.96;
}
