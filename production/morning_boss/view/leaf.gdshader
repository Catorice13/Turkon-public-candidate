shader_type spatial;
render_mode cull_disabled, skip_vertex_transform;
// 漂在水面上的箬叶：跟着涟漪一起起伏、一起歪。
// 起伏只看得见，叶子始终算在水面那一层，所以地上的红圈、落点都画在它上面，不会被翘起来的叶子挡住。
#include "pond.gdshaderinc"
uniform sampler2D cloud : repeat_enable, filter_linear_mipmap, hint_default_white;
uniform vec3 fresh : source_color = vec3(0.35, 0.42, 0.33);
uniform vec3 dry : source_color = vec3(0.52, 0.52, 0.41);
// 大于 0 时是碎叶：自己绕着正中慢慢漂，数值是每秒多少米，和水面的水流一致。
uniform float drift = 0.0;
// 起伏放大多少，小叶子跟着水走，大叶子更重。
uniform float light = 1.0;
// 大箬叶上坐着青团的地方（x、z）。INSTANCE_CUSTOM.y 是被压下去几成，.z 是飞在半空几成。
uniform vec2 seat = vec2(-8.6, 3.0);
varying float under;
varying vec3 there;
varying vec2 grain;
varying flat float tone;

float mist(vec2 p) { return texture(cloud, p).r; }

void vertex() {
	tone = INSTANCE_CUSTOM.x;
	vec3 at = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	vec3 root = MODEL_MATRIX[3].xyz;
	if (drift > 0.0) {
		float r = length(root.xz);
		float turn = -TIME * drift / max(r, 0.6);
		mat2 spin = mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn)));
		vec2 on = spin * root.xz;
		on += stir(on).rg * 0.35;
		at.xz = on + spin * (at.xz - root.xz);
		root.xz = on;
	}
	// 叶子是一整片硬的，细波纹带不动它：大叶子把身边一圈的起伏抹平了再跟。
	vec3 wave = stir(at.xz);
	if (drift <= 0.0) {
		wave *= 0.2;
		for (int i = 0; i < 8; i++) {
			float a = float(i) * 0.7854;
			wave += stir(at.xz + vec2(cos(a), sin(a)) * (0.28 + 0.24 * float(i % 2))) * 0.1;
		}
	}
	wave *= light;
	at.y += wave.b * 1.6 + 0.02 * sin(TIME * 0.8 + root.x * 1.7 + at.x * 0.9) * light;
	// 身子往下沉：底下那一块压进水里，四周的叶尖翘起来。
	float sunk = drift > 0.0 ? 0.0 : INSTANCE_CUSTOM.y;
	float air = drift > 0.0 ? 0.0 : INSTANCE_CUSTOM.z;
	float off = distance(at.xz, seat);
	under = sunk * (1.0 - smoothstep(0.9, 1.75, off));
	at.y += sunk * (0.30 * smoothstep(1.05, 2.4, off) - 0.05 * (1.0 - smoothstep(0.7, 1.5, off)));
	there = at;
	grain = UV;
	NORMAL = normalize(vec3(-wave.r, 1.0, -wave.g) + (MODEL_NORMAL_MATRIX * NORMAL) * 0.6);
	// 沿着视线挪回贴近水面的高度：画面上还在原处，前后关系按水面算。
	vec3 sight = (INV_VIEW_MATRIX * vec4(0.0, 0.0, -1.0, 0.0)).xyz;
	at += sight * ((at.y - 0.008) / max(-sight.y, 0.08)) * (1.0 - air);
	VERTEX = (VIEW_MATRIX * vec4(at, 1.0)).xyz;
	NORMAL = (VIEW_MATRIX * vec4(NORMAL, 0.0)).xyz;
}

void fragment() {
	// UV.x 从叶柄到叶尖，UV.y 从左边到右边。箬叶的脉是顺着叶子走的直纹。
	float across = abs(grain.y - 0.5) * 2.0;
	float vein = 0.5 + 0.5 * cos(grain.y * 64.0);
	vein = mix(vein, 0.5, clamp(fwidth(grain.y * 64.0) * 0.45, 0.0, 1.0));
	float mid = exp(-pow(across * 13.0, 2.0));
	float broad = mist(there.xz * 0.21 + tone);
	vec3 color = mix(fresh, dry, clamp(tone * 0.75 + (broad - 0.5) * 0.9 + smoothstep(0.72, 1.0, across) * 0.45 + smoothstep(0.82, 1.0, grain.x) * 0.5, 0.0, 1.0));
	color *= 0.78 + 0.26 * vein;
	color = mix(color, dry * 1.18, mid * 0.75);
	// 边上浸着水，颜色深一圈。
	float soaked = smoothstep(0.45, 0.72, mist(there.xz * 0.37 + tone * 3.1));
	color *= mix(1.0, 0.72, soaked);
	color = mix(color, vec3(0.13, 0.24, 0.26), under * 0.75);
	ALBEDO = color;
	ROUGHNESS = mix(0.62, 0.24, soaked);
	SPECULAR = 0.45;
	NORMAL = normalize(FRONT_FACING ? NORMAL : -NORMAL);
}
