// 木叶的手绘着色。贴图只存“东西本来是什么样”，怎么画全在这里，换主题画风时改参数，不用重画贴图。
//   albedo_map  本来的颜色，不带明暗
//   normal_map  褶皱、发丝的起伏
//   mask_map    R 缝隙遮蔽，G 粗糙度，B 手绘光（0 背光，1 受光）
//   UV2.x 材料种类，UV2.y 墨线浓淡；下摆那一件（HEM）改记离布边多远，1 在腰上，0 在布边

group_uniforms maps;
uniform sampler2D albedo_map : source_color, filter_linear_mipmap_anisotropic;
uniform sampler2D normal_map : hint_normal, filter_linear_mipmap_anisotropic;
uniform sampler2D mask_map : filter_linear_mipmap_anisotropic;

group_uniforms look;
/// 手绘明暗占多少：0 完全听房间的灯，1 完全是画上去的光。
uniform float painted : hint_range(0.0, 1.0) = 0.45;
/// 缝隙里的积色。
uniform float crease : hint_range(0.0, 1.0) = 0.6;
/// 轮廓边上收进去的一圈墨色。
uniform float edge : hint_range(0.0, 1.0) = 0.6;
/// 背光面最少留多少光。角色在暗处和褶皱里不会糊成一团黑。
uniform float fill : hint_range(0.0, 0.5) = 0.20;
/// 灯光过渡：0 平滑，1 硬分两块。
uniform float banding : hint_range(0.0, 1.0) = 0.25;
uniform vec3 shade_tint : source_color = vec3(0.60, 0.64, 0.78);
uniform vec3 skin_shade_tint : source_color = vec3(0.86, 0.52, 0.42);
uniform vec3 skin_warmth = vec3(1.12, 1.0, 0.90);
uniform vec3 crease_ink : source_color = vec3(0.34, 0.27, 0.29);
uniform vec3 edge_ink : source_color = vec3(0.42, 0.33, 0.30);
/// 整体浓淡。
uniform float saturation : hint_range(0.0, 2.0) = 1.0;
uniform float brightness : hint_range(0.0, 3.0) = 1.15;

#ifdef HEM
group_uniforms hem;
/// 布边最薄的地方还剩多不透明。
uniform float hem_thin : hint_range(0.0, 1.0) = 0.52;
/// 从腰往下走到哪里开始变薄。
uniform float hem_from : hint_range(0.0, 1.0) = 0.30;

float hem_hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float hem_wash(vec2 p) {
	vec2 i = floor(p);
	vec2 f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hem_hash(i), hem_hash(i + vec2(1.0, 0.0)), f.x), mix(hem_hash(i + vec2(0.0, 1.0)), hem_hash(i + 1.0), f.x), f.y);
}
#endif

varying flat int kind;
varying float skin;

void vertex() {
	kind = int(UV2.x * 8.0);
	skin = kind == 1 ? 1.0 : 0.0;
}

// 源文件的上色曲线：背光偏冷、受光偏暖。
vec3 cloth_ramp(float t) {
	vec3 c = mix(vec3(0.292, 0.305, 0.356), vec3(0.468, 0.445, 0.474), smoothstep(0.0, 0.35, t));
	c = mix(c, vec3(0.745, 0.701, 0.651), smoothstep(0.35, 0.56, t));
	c = mix(c, vec3(0.956, 0.863, 0.745), smoothstep(0.56, 0.80, t));
	return mix(c, vec3(1.0, 0.982, 0.913), smoothstep(0.80, 1.0, t));
}

vec3 skin_ramp(float t) {
	vec3 c = mix(vec3(0.665, 0.25, 0.165), vec3(0.863, 0.445, 0.287), smoothstep(0.0, 0.38, t));
	c = mix(c, vec3(1.0, 0.73, 0.565), smoothstep(0.38, 0.50, t));
	return mix(c, vec3(1.0, 0.95, 0.88), smoothstep(0.50, 0.75, t));
}

void fragment() {
	vec3 mask = texture(mask_map, UV).rgb;
	vec3 base = texture(albedo_map, UV).rgb;
	vec3 toward = PROJECTION_MATRIX[3][3] > 0.5 ? vec3(0.0, 0.0, 1.0) : VIEW;
	float away = 1.0 - clamp(dot(normalize(NORMAL), toward), 0.0, 1.0);
	bool eye = kind == 5;
	vec3 ramp = mix(cloth_ramp(mask.b), skin_ramp(mask.b), skin);
	// 除以中间值，画上去的光只改变明暗分布，不把整个人压暗。
	base *= mix(vec3(1.0), ramp / mix(vec3(0.80), vec3(0.98, 0.86, 0.78), skin), eye ? 0.0 : painted);
	// 皮肤本身偏暖，冷色环境光下也不发灰。
	base *= mix(vec3(1.0), skin_warmth, skin);
	float gap = smoothstep(0.0, 0.9, mask.r);
	base *= mix(vec3(1.0), mix(mix(crease_ink, vec3(0.75, 0.38, 0.26), skin), vec3(1.0), gap), eye ? 0.0 : crease);
	float rim = smoothstep(0.58, 0.98, away) * edge * (eye ? 0.0 : mix(1.0, 0.6, skin));
	base *= mix(vec3(1.0), edge_ink * mix(vec3(1.0), vec3(1.5, 0.95, 0.85), skin), rim);
	float grey = dot(base, vec3(0.2126, 0.7152, 0.0722));
	ALBEDO = max(mix(vec3(grey), base, saturation), vec3(0.0)) * brightness;
	NORMAL_MAP = texture(normal_map, UV).rgb;
	ROUGHNESS = mask.g;
	METALLIC = kind == 4 ? 0.15 : 0.0;
	SPECULAR = kind == 5 ? 0.6 : (kind == 2 ? 0.22 : (kind == 3 || kind == 4 ? 0.5 : 0.22));
	AO = mix(1.0, mask.r, 0.6);
	AO_LIGHT_AFFECT = 0.0;
#ifdef HEM
	// 越往下越薄，像墨在纸边淡开；最边上不整齐地化掉，和背后的墨雾接上。
	float down = 1.0 - UV2.y;
	float blot = hem_wash(UV * 70.0) * 0.6 + hem_wash(UV * 210.0) * 0.4;
	float worn = down + (blot - 0.5) * 0.34;
	ALPHA = mix(1.0, hem_thin, smoothstep(hem_from, 0.92, worn)) * (1.0 - smoothstep(0.90, 1.06, worn));
	ALBEDO = mix(ALBEDO, ALBEDO * 0.55, smoothstep(0.45, 0.95, worn));
#endif
}

void light() {
	float facing = dot(NORMAL, LIGHT);
	// 明暗交界往背光面多绕一点，布和皮肤都不会突然断黑。
	float wrap = mix(0.18, 0.55, skin);
	float t = clamp((facing + wrap) / (1.0 + wrap), 0.0, 1.0);
	t = mix(t, smoothstep(0.12, 0.42, t) * mix(0.8, 1.0, t), banding);
	vec3 tint = mix(mix(shade_tint, skin_shade_tint, skin), vec3(1.0), smoothstep(0.0, 0.55, t));
	DIFFUSE_LIGHT += (tint * t * ATTENUATION * (1.0 - fill) + shade_tint * fill * (LIGHT_IS_DIRECTIONAL ? 1.0 : ATTENUATION)) * LIGHT_COLOR / PI;
	vec3 half_way = normalize(LIGHT + VIEW);
	float power = mix(140.0, 6.0, sqrt(ROUGHNESS));
	float shine = pow(max(dot(NORMAL, half_way), 0.0), power) * (power + 8.0) / 25.0;
	SPECULAR_LIGHT += shine * SPECULAR_AMOUNT * 0.08 * max(facing, 0.0) * ATTENUATION * LIGHT_COLOR * mix(vec3(1.0), ALBEDO * 6.0, METALLIC) / PI;
}
