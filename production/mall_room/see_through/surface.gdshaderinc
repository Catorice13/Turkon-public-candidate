// 实体和虚化两层共用的表面。一件东西的全部数值都写在顶点上，所以一整处场景只用一种材质：
//   COLOR   颜色（sRGB）
//   UV      粗糙度、金属度
//   UV2     发光强度、虚化后还留多少（0 到 1，棱边和灯留得多，墙面留得少）
// 用在没有这些顶点数据的普通模型上时，把 plain 打开，改读下面几个数值。
uniform bool plain = false;
uniform vec4 base : source_color = vec4(1.0);
uniform sampler2D base_picture : source_color, hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float plain_rough = 0.5;
uniform float plain_metal = 0.0;
uniform vec3 plain_glow : source_color = vec3(0.0);
uniform float plain_glow_power = 1.0;
uniform float plain_keep = 0.1;
// 顶点色发光的总倍率。
uniform float glow_power = 1.0;
varying vec3 world;
varying vec4 tint;
varying vec4 traits;

// 极窄的面上，抗锯齿会采到面外，颜色可能变成负数，换算后是无效值，画面上烧出一团白。打开就先压到 0 以上。默认关。
uniform bool safe_tint = false;

vec3 to_linear(vec3 c) {
	if (safe_tint) c = max(c, vec3(0.0));
	return mix(c / 12.92, pow((c + 0.055) / 1.055, vec3(2.4)), step(0.04045, c));
}

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	tint = plain ? vec4(1.0) : COLOR;
	traits = plain ? vec4(plain_rough, plain_metal, 0.0, plain_keep) : vec4(UV, UV2);
}
