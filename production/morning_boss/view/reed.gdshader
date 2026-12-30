shader_type spatial;
render_mode cull_disabled;
// 水边的艾草：发灰的叶面，叶背带一层白绒，风一来轻轻摆。比青团灰得多，场上最绿的只能是青团。
uniform sampler2D cloud : repeat_enable, filter_linear_mipmap, hint_default_white;
uniform vec3 leaf : source_color = vec3(0.50, 0.56, 0.51);
uniform vec3 down : source_color = vec3(0.74, 0.77, 0.72);
varying vec3 there;

void vertex() {
	vec3 root = MODEL_MATRIX[3].xyz;
	float gust = textureLod(cloud, root.xz * 0.03 + TIME * vec2(0.03, 0.017), 0.0).r - 0.5;
	float bend = VERTEX.y * VERTEX.y;
	VERTEX.x += (gust * 0.75 + 0.035 * sin(TIME * 1.3 + root.x * 2.1 + VERTEX.y * 3.0)) * bend;
	VERTEX.z += gust * 0.40 * bend;
	there = VERTEX + INSTANCE_CUSTOM.xyz;
}

void fragment() {
	float n = texture(cloud, there.xz * 0.7 + there.y * 0.4).r;
	vec3 face = pow(max(COLOR.rgb, vec3(0.0)), vec3(2.2)) * leaf * 2.0;
	vec3 color = FRONT_FACING ? face : mix(face, down, 0.7);
	ALBEDO = color * (0.72 + 0.5 * n) * mix(0.45, 1.0, smoothstep(0.0, 0.35, there.y));
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
	BACKLIGHT = color * 0.45;
	NORMAL = normalize(FRONT_FACING ? NORMAL : -NORMAL);
}
