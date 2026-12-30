shader_type spatial;
render_mode cull_back;
// 青团的皮：翡翠墨绿。背光的地方是深绿，照到光的地方透出淡黄绿。
// 材质不透明，晶莹感是算出来的：光能绕过边沿渗进来一点，里面有一层会随视角错动的絮，表面是湿亮的釉光。
uniform vec3 night : source_color = vec3(0.07, 0.27, 0.19);
uniform vec3 deep : source_color = vec3(0.14, 0.45, 0.29);
uniform vec3 mid : source_color = vec3(0.34, 0.62, 0.30);
uniform vec3 pale : source_color = vec3(0.78, 0.95, 0.56);
// 裂缝里透出来的光有多亮。
uniform vec3 ember : source_color = vec3(1.0, 0.69, 0.29);
uniform float crack = 0.0;
uniform sampler2D cracks : filter_linear, repeat_enable;
// 拉成丝、飞在半空的小团更薄，整体更透。
uniform float thin = 0.0;

varying vec3 way;
varying vec3 ray;
varying float cloud;

float bit(vec3 p) {
	return fract(sin(dot(p, vec3(127.1, 311.7, 74.7))) * 43758.5453);
}

float wisp(vec3 p) {
	vec3 c = floor(p);
	vec3 f = smoothstep(0.0, 1.0, fract(p));
	float near = mix(mix(bit(c), bit(c + vec3(1, 0, 0)), f.x), mix(bit(c + vec3(0, 1, 0)), bit(c + vec3(1, 1, 0)), f.x), f.y);
	float far = mix(mix(bit(c + vec3(0, 0, 1)), bit(c + vec3(1, 0, 1)), f.x), mix(bit(c + vec3(0, 1, 1)), bit(c + vec3(1, 1, 1)), f.x), f.y);
	return mix(near, far, f.z);
}

void vertex() {
	// 按球面上的朝向取絮，团子压扁、摊开、变成碗时，絮跟着皮走，不会游动。
	float down = UV.y * PI;
	float turn = UV.x * TAU;
	way = vec3(sin(down) * cos(turn), cos(down), sin(down) * sin(turn));
	mat4 back = inverse(MODELVIEW_MATRIX);
	ray = PROJECTION_MATRIX[3][3] > 0.5 ? (back * vec4(0.0, 0.0, -1.0, 0.0)).xyz : VERTEX - (back * vec4(0.0, 0.0, 0.0, 1.0)).xyz;
}

void fragment() {
	vec3 look = normalize(ray);
	// 浅处和深处两层，深的那层随视角错开，看着像在皮里面。
	float shallow = wisp(way * 4.0);
	float below = wisp((way + look * 0.35) * 2.3 + 7.0);
	cloud = shallow * 0.35 + below * 0.65;
	float brink = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = mix(mix(night, deep, cloud), mid, thin * 0.6) * COLOR.rgb;
	ROUGHNESS = mix(0.20, 0.32, shallow);
	SPECULAR = 0.6;
	// 背光面的轮廓薄，也透一点点绿，不会黑成一团。
	EMISSION = mid * 0.10 * pow(brink, 3.0) + ember * texture(cracks, UV).r * crack;
}

void light() {
	float facing = dot(NORMAL, LIGHT);
	// 光绕过边沿往里渗一截。
	float soak = clamp((facing + 0.30) / 1.30, 0.0, 1.0);
	// 逆着光看，薄的地方亮起来。
	float through = pow(clamp(dot(VIEW, -normalize(LIGHT + NORMAL * 0.6)), 0.0, 1.0), 3.0) * mix(0.35, 0.8, thin);
	float glow = soak * soak * ATTENUATION + through * mix(0.3, 1.0, ATTENUATION);
	vec3 jade = mix(deep, mix(mid, pale, smoothstep(0.30, 0.85, glow + thin * 0.25)), smoothstep(0.02, 0.40, glow)) * mix(0.78, 1.12, cloud);
	DIFFUSE_LIGHT += jade / max(ALBEDO, vec3(0.001)) * glow * LIGHT_COLOR / PI * 0.85;
	vec3 half_way = normalize(LIGHT + VIEW);
	float spread = ROUGHNESS * ROUGHNESS;
	float tip = max(dot(NORMAL, half_way), 0.0);
	float round_off = tip * tip * (spread * spread - 1.0) + 1.0;
	float shine = spread * spread / (PI * round_off * round_off);
	float edge = 0.05 + 0.95 * pow(1.0 - max(dot(LIGHT, half_way), 0.0), 5.0);
	SPECULAR_LIGHT += shine * 0.25 * edge * max(facing, 0.0) * LIGHT_COLOR * ATTENUATION;
}
