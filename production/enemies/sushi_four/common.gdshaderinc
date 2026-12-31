// 四只寿司的材质共用的部分。
// rage 狂暴 0 到 1：料的边缘烤焦、焦边里透出火光。flash 挨打那一下整体发亮。都是每个实例各写各的，材质可以共用。
instance uniform float rage : hint_range(0.0, 1.0) = 0.0;
instance uniform float flash : hint_range(0.0, 1.0) = 0.0;
// 主光从哪边来（指向光源），和商场的天窗一致。假折射、透光都按它算。
uniform vec3 sun = vec3(-0.267, 0.889, 0.373);

float hash21(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
float noise21(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash21(i), hash21(i + vec2(1, 0)), f.x), mix(hash21(i + vec2(0, 1)), hash21(i + vec2(1, 1)), f.x), f.y);
}
// 烤焦：edge 是离边多近（1 在最边上），rough_edge 是一点参差。返回 x 焦的程度、y 火光。
vec2 toast(float edge, float rough_edge, float time) {
	float reach = edge + 0.35 * (rough_edge - 0.5);
	float burnt = smoothstep(1.02 - 0.24 * rage, 1.12 - 0.18 * rage, reach) * step(0.001, rage);
	float ember = smoothstep(0.86 - 0.34 * rage, 1.0 - 0.18 * rage, reach) * (1.0 - burnt) * rage;
	return vec2(burnt, ember * (0.75 + 0.25 * sin(time * 7.0 + rough_edge * 9.0)));
}
