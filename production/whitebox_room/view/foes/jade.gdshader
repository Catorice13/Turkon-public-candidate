shader_type spatial;
render_mode cull_back;
// 青团的皮，两层：底下是哑光的艾草糯米皮，上面抹了薄薄一层油。
// 油光不是整面一样亮：高光是一大块、边缘清楚的亮斑，顺着手捏出来的起伏弯，没抹到油的地方断开，其余保持哑光。
// 青团家所有的颜色和光泽都在这里调，别处不再写。色相在照片里量的是 85 到 95 度。
group_uniforms color;
uniform vec3 shade : source_color = vec3(0.082, 0.165, 0.008);
uniform vec3 body : source_color = vec3(0.176, 0.365, 0.014);
uniform vec3 bright : source_color = vec3(0.265, 0.465, 0.020);
// 油光的颜色，略冷的白。
uniform vec3 gleam : source_color = vec3(0.88, 0.96, 1.0);
group_uniforms gloss;
// 亮斑有多大（法线偏开多少弧度以内）、边缘多软、多亮。
uniform float patch_size = 0.30;
uniform float patch_edge = 0.035;
uniform float patch_power = 1.0;
// 亮斑外面那圈很淡的缎光。
uniform float satin = 0.07;
// 手捏的起伏有多深，油抹得多不匀。
uniform float dimple = 0.16;
uniform float uneven = 0.20;
// 大亮斑旁边那窄窄一条有多亮。个子小的只留一整块，写 0。
uniform float strip = 0.42;
// 搓成长条几成：油斑断成几块，中间一大截是哑光的。
uniform float rolled = 0.0;
// 眼皮边那圈薄皮透亮多少，背光时也看得出眼睛的形。
uniform float lash = 0.30;
group_uniforms;
// 裂缝里透出来的光有多亮。
uniform vec3 ember : source_color = vec3(1.0, 0.69, 0.29);
uniform float crack = 0.0;
uniform sampler2D cracks : filter_linear, repeat_enable;
// 从顶上裂开了几成：里面那一侧没有油，沾着馅；撕开的边薄，透着浅色。
uniform float torn = 0.0;
// 拉成丝、飞在半空的小团更薄，整体更透。
uniform float thin = 0.0;

// 眼皮也用这张皮：lid 是 1 时，按下面几个数把平铺着做的眼皮弯到身子上，花纹也接着身子的走。
// seat 是眼睛正中朝哪，横、竖各挪一份时朝向变多少；bend 是右、左两边各弯下去多少，上、下两边每挪一份转过多少弧度。
uniform float lid = 0.0;
// 挨打闪白几成。眼皮弯过，套不了通用的那层闪白，自己来。
uniform float flash = 0.0;
uniform vec3 seat = vec3(0.0, 0.0, 1.0);
uniform vec3 seat_right = vec3(0.24, 0.0, 0.0);
uniform vec3 seat_up = vec3(0.0, 0.24, 0.0);
uniform vec4 bend = vec4(0.12);
// 眼珠三个方向的半径，和它埋了多深。眼皮怎么动都盖在眼珠外面。
uniform vec4 ball = vec4(1.0, 0.92, 0.40, 0.18);

// 两只眼睛各自的 seat、seat_right、seat_up。眼窝边上不留油斑，身子和眼皮按同一条线让开。没有眼睛就都是 0。
uniform vec3 eyes_at[6];

varying vec3 way;
varying float film;
varying float lashes;
varying float apart;
varying float brow;
varying float spread;
varying vec3 wet;
varying float raw;
varying float brim;

// 平滑的起伏，没有格子感。三个方向各取一份。
vec3 swell(vec3 p) {
	p += 0.55 * sin(p.yzx * 1.7 + vec3(0.4, 2.1, 4.3));
	return sin(p.zxy * 1.3 + vec3(1.0, 3.7, 5.2)) * cos(p.yzx * 1.1 + vec3(2.6, 0.3, 4.9));
}

// 离最近那只眼睛有几个眼睛那么远。
float to_eye(vec3 w) {
	float best = 9.0;
	for (int i = 0; i < 2; i++) {
		vec3 across = eyes_at[i * 3 + 1];
		vec3 rise = eyes_at[i * 3 + 2];
		// 眼睛按镜头转正以后，横和竖在球面上不一定垂直，要一起解。
		float aa = dot(across, across);
		float bb = dot(rise, rise);
		float ab = dot(across, rise);
		float room = aa * bb - ab * ab;
		if (room > 0.00000001 && dot(w, eyes_at[i * 3]) > 0.3) {
			vec3 off = w - eyes_at[i * 3];
			float a = dot(off, across);
			float b = dot(off, rise);
			best = min(best, length(vec2(a * bb - b * ab, b * aa - a * ab)) / room);
		}
	}
	return best;
}

// 眼珠大一圈的壳，在 (x, y) 处多高。
float shell(vec2 p) {
	vec2 on_ball = p / ball.xy * 0.86;
	return ball.z * sqrt(max(1.0 - dot(on_ball, on_ball), 0.0)) - ball.w;
}

void vertex() {
	lashes = lid * COLOR.g;
	// 按球面上的朝向取花纹，团子压扁、摊开、裂开时，油斑跟着皮走，不会游动。
	float down = UV.y * PI;
	float turn = UV.x * TAU;
	way = vec3(sin(down) * cos(turn), cos(down), sin(down) * sin(turn));
	if (lid > 0.5) {
		// 按比眼珠大一圈的球面垫着，两点之间拉直了也不会切进眼珠。
		// 顶点色的红：眼皮外面是 1，往眼珠里收的那条边是 0。
		float over = mix(-0.06, 0.05, COLOR.r);
		VERTEX.z = max(VERTEX.z, shell(VERTEX.xy) + over);
		way = normalize(seat + seat_right * VERTEX.x + seat_up * VERTEX.y);
		float side = VERTEX.x > 0.0 ? bend.x : bend.y;
		float drop = side * VERTEX.x * VERTEX.x;
		NORMAL.x += 2.0 * side * VERTEX.x * NORMAL.z;
		// 上下按圆弧卷过去，开口沿那么窄的地方也裹得住；卷够了就顺着直下去。
		float roll = VERTEX.y > 0.0 ? bend.z : bend.w;
		roll = abs(roll) < 0.01 ? 0.01 : roll;
		float most = 1.9 / abs(roll);
		float run = clamp(VERTEX.y, -most, most);
		float spin = roll * run;
		vec2 rise = vec2(sin(spin), cos(spin));
		vec2 skin = vec2(rise.x, rise.y - 1.0) / roll + (VERTEX.y - run) * vec2(rise.y, -rise.x);
		VERTEX = vec3(VERTEX.x, skin + VERTEX.z * rise);
		VERTEX.z -= drop;
		// 搓成细长条时眼皮弯得厉害，眼珠不跟着弯，弯完再垫一次。
		if (length(VERTEX.xy / ball.xy) < 1.0) {
			VERTEX.z = max(VERTEX.z, shell(VERTEX.xy) + over);
		}
		NORMAL = normalize(vec3(NORMAL.x, NORMAL.y * rise.y + NORMAL.z * rise.x, NORMAL.z * rise.y - NORMAL.y * rise.x));
	}
}

void fragment() {
	// 手捏出来的几处浅坑，只歪油层的反光，底下的皮仍是圆的。
	vec3 dent = swell(way * 4.2) + 0.5 * swell(way * 9.0 + 7.0);
	wet = normalize(NORMAL + (VIEW_MATRIX * vec4(dent, 0.0)).xyz * dimple);
	film = swell(way * 3.4 + 20.0).x * 0.7 + swell(way * 11.0 + 30.0).y * 0.3;
	// 裂开以后，球面靠上的一截翻进去成了内壁。
	float down = acos(clamp(normalize(way).y, -1.0, 1.0)) / PI;
	raw = torn * (1.0 - lid) * (1.0 - smoothstep(0.40, 0.46, down + 0.012 * film));
	brim = torn * exp(-pow((down - 0.475 + 0.010 * film) / 0.035, 2.0)) * (1.0 - lid);
	// 大亮斑让开眼窝就行；旁边那一小条离眼睛近了像眉毛，让得更远。
	float gap = to_eye(normalize(way));
	apart = 1.0 - smoothstep(1.25, 1.75, gap);
	brow = 1.0 - smoothstep(2.6, 3.6, gap);
	// 顺着长条的位置，按皮上原来的地方算，搓长、转起来都不会游动；1 是直的那段到头。
	float s = asin(clamp(normalize(way).x, -1.0, 1.0)) / (PI * 0.5) / 0.6;
	spread = min(min(abs(s + 0.62) / 0.20, abs(s - 0.70) / 0.12), max(1.12 - abs(s), 0.0) / 0.10);
	float brink = 1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0);
	ALBEDO = mix(shade, body, 0.35 + 0.4 * thin + 0.5 * brim) * mix(1.0, 0.45 + 0.55 * smoothstep(0.30, 0.43, down), raw);
	// 光泽都在 light() 里做，这里不另要环境反射。
	ROUGHNESS = 0.9;
	SPECULAR = 0.25;
	// 天光在油上只留一道很窄的边。
	EMISSION = gleam * 0.04 * pow(brink, 4.0) + ember * texture(cracks, UV).r * crack * (1.0 - lid);
	EMISSION += bright * lash * lashes;
	EMISSION = mix(EMISSION, vec3(1.35, 1.2, 1.0), flash);
	ALBEDO *= 1.0 - flash;
}

void light() {
	float facing = dot(NORMAL, LIGHT);
	float soak = clamp((facing + 0.18) / 1.18, 0.0, 1.0) * ATTENUATION;
	float through = pow(clamp(dot(VIEW, -normalize(LIGHT + NORMAL * 0.6)), 0.0, 1.0), 3.0) * mix(0.08, 0.7, thin);
	vec3 rice = mix(body, bright, smoothstep(0.25, 1.0, soak + (thin + brim) * 0.25)) * (1.0 + 0.35 * brim) * mix(1.0, 0.70, raw);
	DIFFUSE_LIGHT += rice * (1.0 - flash) / max(ALBEDO, vec3(0.001)) * (soak * soak + through) * LIGHT_COLOR / PI;
	vec3 half_way = normalize(LIGHT + VIEW);
	vec3 aside = normalize(cross(half_way, vec3(0.0, 1.0, 0.001)));
	vec3 along = cross(aside, half_way);
	// 竖着长一点的一块亮斑，像窗子映在上面。旁边另有窄窄一条。
	vec2 q = vec2(dot(wet, aside), dot(wet, along));
	float front = step(0.0, dot(wet, half_way));
	float off = length(q * vec2(1.45, 0.85)) + film * uneven * patch_size;
	off = mix(off, length(vec2(off, spread * patch_size)), rolled) + apart * patch_size * 1.6;
	float block = 1.0 - smoothstep(patch_size - patch_edge, patch_size + patch_edge, off);
	block *= mix(1.0, 0.50, smoothstep(0.15, 1.0, off / patch_size));
	float narrow = length((q - vec2(patch_size * 1.35, patch_size * -0.2)) * vec2(3.4, 0.95)) + film * uneven * patch_size + brow * patch_size * 1.6;
	block = max(block, strip * (1.0 - rolled) * (1.0 - smoothstep(patch_size * 0.7 - patch_edge, patch_size * 0.7 + patch_edge, narrow)));
	float soft = pow(max(dot(NORMAL, half_way), 0.0), 8.0);
	// 太阳偏暖，油光仍留着一点冷。
	vec3 cool = mix(LIGHT_COLOR, vec3(dot(LIGHT_COLOR, vec3(0.2126, 0.7152, 0.0722))), 0.75);
	// 补光写明不出高光的，这里也不映，免得身上碎成好几块。
	SPECULAR_LIGHT += SPECULAR_AMOUNT * (1.0 - flash) * gleam * (block * front * patch_power + soft * satin) * (1.0 - 0.8 * raw) * smoothstep(0.0, 0.2, facing) * ATTENUATION * cool / PI;
}
