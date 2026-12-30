shader_type spatial;
render_mode cull_back;
// 青团的皮：上了油的水墨团子。颜色像淡墨一层层铺上去，大块、软边，暗部边上积一道稍深的颜色；
// 油光是一笔扫过去的留白，一头实，一头干笔破开；轮廓靠里有一道断续的淡墨边。只用大块变化，不加颗粒和细纹。
// 青团家所有的颜色和光泽都在这里调，别处不再写。粘脚地毯读 shade、body、bright、gleam 四个，名字别改。
group_uniforms color;
uniform vec3 shade : source_color = vec3(0.080, 0.170, 0.160);
uniform vec3 body : source_color = vec3(0.245, 0.365, 0.190);
uniform vec3 bright : source_color = vec3(0.435, 0.540, 0.250);
// 油光的颜色，像留出来的纸白。
uniform vec3 gleam : source_color = vec3(0.95, 0.98, 0.94);
group_uniforms ink;
// 一层层淡墨有多分明，0 是平滑过渡；每层的边歪扭多少；边上积多深的颜色。
uniform float wash = 0.75;
uniform float wander = 0.15;
uniform float pool = 0.42;
// 轮廓里那道淡墨边有多深、多宽。
uniform float rim = 0.70;
uniform float rim_width = 0.52;
group_uniforms gloss;
// 那一笔留白半长、半宽多少（法线偏开多少弧度），多亮。
uniform vec2 stroke = vec2(0.50, 0.125);
uniform float stroke_power = 1.0;
// 笔头旁边那一小点。个子小的只留一笔，写 0。
uniform float dab = 1.0;
// 留白外面那圈很淡的缎光。
uniform float satin = 0.06;
// 手捏的起伏有多深。
uniform float dimple = 0.05;
// 搓成长条几成：油光断成两截，中间一大截是哑光的。
uniform float rolled = 0.0;
group_uniforms;
// 裂缝里透出来的光有多亮。
uniform vec3 ember : source_color = vec3(1.0, 0.69, 0.29);
uniform float crack = 0.0;
uniform sampler2D cracks : filter_linear, repeat_enable;
// 从顶上裂开了几成：里面那一侧没有油，沾着馅；撕开的边薄，透着浅色。
uniform float torn = 0.0;
// 拉成丝、飞在半空的小团更薄，整体更透。
uniform float thin = 0.0;

varying vec3 way;
varying float broad;
varying float line;
varying float spread;
varying vec3 wet;
varying float raw;
varying float brim;
// 裂开以后外墙上自己的浓淡，1 是最浅的一层。
varying float wall;

// 平滑的起伏，没有格子感。三个方向各取一份。
vec3 swell(vec3 p) {
	p += 0.55 * sin(p.yzx * 1.7 + vec3(0.4, 2.1, 4.3));
	return sin(p.zxy * 1.3 + vec3(1.0, 3.7, 5.2)) * cos(p.yzx * 1.1 + vec3(2.6, 0.3, 4.9));
}

// 一排笔毛，每根伸出去多少不一样。
float hair(float x) {
	float i = floor(x);
	float f = smoothstep(0.0, 1.0, x - i);
	return mix(fract(sin(i * 91.7 + 3.1) * 4375.85), fract(sin((i + 1.0) * 91.7 + 3.1) * 4375.85), f);
}

void vertex() {
	// 按球面上的朝向取花纹，团子压扁、摊开、裂开时，墨色跟着皮走，不会游动。
	float down = UV.y * PI;
	float turn = UV.x * TAU;
	way = vec3(sin(down) * cos(turn), cos(down), sin(down) * sin(turn));
}

void fragment() {
	vec3 w = normalize(way);
	// 手捏出来的几处浅坑，只歪油层的反光，底下的皮仍是圆的。
	wet = normalize(NORMAL + (VIEW_MATRIX * vec4(swell(w * 4.2), 0.0)).xyz * dimple);
	broad = swell(w * 2.3 + 11.0).x * 0.75 + swell(w * 4.7 + 30.0).y * 0.25;
	// 裂开以后，球面靠上的一截翻进去成了内壁。
	float down = acos(clamp(w.y, -1.0, 1.0)) / PI;
	raw = torn * (1.0 - smoothstep(0.40, 0.46, down + 0.012 * broad));
	brim = torn * exp(-pow((down - 0.475 + 0.010 * broad) / 0.035, 2.0));
	// 顺着长条的位置，按皮上原来的地方算，搓长、转起来都不会游动；1 是直的那段到头。
	float s = asin(clamp(w.x, -1.0, 1.0)) / (PI * 0.5) / 0.6;
	spread = min(min(abs(s + 0.62) / 0.20, abs(s - 0.70) / 0.12), max(1.12 - abs(s), 0.0) / 0.10);
	// 淡墨边：粗细跟着皮上的大起伏走，细到没有就断开。
	float brink = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	float press = swell(w * 2.9 + 47.0).z * 0.8 + 0.45;
	float wide = rim_width * clamp(press, 0.0, 1.3);
	line = rim * smoothstep(0.0, 0.25, press) * smoothstep(1.0 - wide - 0.14, 1.0 - wide * 0.5, brink) * (1.0 - raw);
	ALBEDO = mix(shade, body, 0.45 + 0.4 * thin + 0.4 * brim) * mix(1.0, 0.45 + 0.55 * smoothstep(0.30, 0.43, down), raw);
	// 裂开以后外面是一圈直墙，多半只有天光照着，天光不分深浅，所以墨色的层次直接画在皮上：上浅下深，大块软边，每层边上积一道。
	vec3 blot = swell(w * vec3(2.6, 3.4, 2.6) + 21.0);
	float ground = 0.49 + 0.52 * blot.x + 0.30 * blot.y + 0.75 * (w.y + 0.42);
	float pale = smoothstep(0.20, 0.38, ground);
	float paler = smoothstep(0.58, 0.78, ground);
	float gather = exp(-pow((ground - 0.23) / 0.07, 2.0)) + 0.6 * exp(-pow((ground - 0.61) / 0.07, 2.0));
	wall = 0.45 * pale + 0.55 * paler;
	vec3 layered = mix(mix(shade * 0.70, body * 0.85, pale), bright * 0.82, paler) * (1.0 - pool * gather);
	ALBEDO = mix(ALBEDO, layered, torn * (1.0 - raw) * (1.0 - brim));
	ALBEDO = mix(ALBEDO, shade * 0.45, line);
	// 光泽都在 light() 里做，这里不另要环境反射。
	ROUGHNESS = 0.9;
	SPECULAR = 0.2;
	EMISSION = ember * texture(cracks, UV).r * crack;
}

void light() {
	float facing = dot(NORMAL, LIGHT);
	float soak = clamp((facing + 0.25) / 1.25, 0.0, 1.0) * ATTENUATION;
	float through = pow(clamp(dot(VIEW, -normalize(LIGHT + NORMAL * 0.6)), 0.0, 1.0), 3.0) * mix(0.05, 0.6, thin);
	// 补光写明不出高光的，也不另铺一层墨。
	float key = clamp(SPECULAR_AMOUNT, 0.0, 1.0);
	// 三层淡墨，边是软的，宽窄不匀。
	// 裂开以后外皮是一面直墙，光照得匀，墨色的深浅就看皮上自己的浓淡。
	float w = soak + mix(wander * broad, 0.34 * wall - 0.17, torn);
	float first = smoothstep(0.17, 0.31, w);
	float second = smoothstep(0.42, 0.60, w);
	float third = smoothstep(0.70, 0.88, w);
	float tone = mix(soak * soak, 0.10 + 0.22 * first + 0.32 * second + 0.26 * third, wash * key) * ATTENUATION;
	float edge = exp(-pow((w - 0.19) / 0.045, 2.0)) + 0.55 * exp(-pow((w - 0.44) / 0.05, 2.0));
	vec3 rice = mix(mix(shade, body, mix(1.0, 0.35 + 0.65 * first, key)), bright, clamp(0.35 * second + 0.65 * third + (thin + brim) * 0.25, 0.0, 1.0));
	rice *= (1.0 + 0.35 * brim) * mix(1.0, 0.70, raw) * (1.0 - pool * edge * key);
	rice = mix(rice, shade * 0.35, line);
	DIFFUSE_LIGHT += rice / max(ALBEDO, vec3(0.001)) * (tone + through) * LIGHT_COLOR / PI;

	vec3 half_way = normalize(LIGHT + VIEW);
	vec3 aside = normalize(cross(half_way, vec3(0.0, 1.0, 0.001)));
	vec3 along = cross(aside, half_way);
	vec2 q = vec2(dot(wet, aside), dot(wet, along));
	// 一笔从左上扫到右下，微微带弯。u 顺着笔画走，v 横着。
	float u = (dot(q, vec2(-0.70, -0.71)) - 0.04) / stroke.x;
	float v = (dot(q, vec2(-0.71, 0.70)) + 0.24 * u * u * stroke.x) / stroke.y;
	// 笔头圆而实，往后渐渐收窄；尾巴每根笔毛断在不同的地方。
	float body_of = 1.0 - smoothstep(0.86, 1.0, abs(v) / mix(1.0, 0.80, smoothstep(-0.8, 1.0, u)) + pow(max(-u - 0.62, 0.0) / 0.38, 2.0) + 0.10 * broad);
	// 粗毛里夹着细毛，越往后空隙越多。
	float bristle = smoothstep(0.15, 0.85, hair(v * 3.4 + 2.0) * 0.6 + hair(v * 7.7 + 17.0) * 0.4);
	float tail = -0.30 + 1.45 * bristle;
	float mark = body_of * (1.0 - smoothstep(tail, tail + 0.14, u + 0.10 * broad));
	// 旁边一小点。
	vec2 d = (vec2(u, v) - vec2(-1.42, 0.35)) * vec2(stroke.x / stroke.y, 1.0);
	mark = max(mark, dab * 0.85 * (1.0 - smoothstep(0.34, 0.44, length(d) + 0.06 * broad)));
	// 长条上断成两截。
	float bar = 1.0 - smoothstep(0.82, 1.0, length(vec2(length(q) / 0.20, spread)) + 0.12 * broad);
	mark = mix(mark, bar, rolled) * step(0.0, dot(wet, half_way));
	float soft = pow(max(dot(NORMAL, half_way), 0.0), 7.0);
	// 太阳偏暖，留白仍留着一点冷。
	vec3 cool = mix(LIGHT_COLOR, vec3(dot(LIGHT_COLOR, vec3(0.2126, 0.7152, 0.0722))), 0.6);
	SPECULAR_LIGHT += SPECULAR_AMOUNT * gleam * (mark * stroke_power * mix(0.62, 0.40, torn) + soft * satin) * (1.0 - 0.8 * raw) * smoothstep(0.0, 0.2, facing) * ATTENUATION * cool / PI;
}
