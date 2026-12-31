// 稠的烤鳗酱汁：深琥珀色，透得出后面，越厚越深；表面油亮，薄的地方被光打得发金。怒涛、冲锋的尾浪共用。
// 挡在后面的画面取自屏幕，所以自己是“不透明”地画上去的，前后不会叠错。
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear_mipmap;
uniform vec3 amber : source_color = vec3(1.0, 0.55, 0.13);
uniform vec3 dark : source_color = vec3(0.20, 0.050, 0.012);

// 负数不能用 pow(x, 2.0)，会整片消失。
float sq(float x) { return x * x; }
float sauce_hash(vec2 p) { return fract(sin(dot(p, vec2(127.1, 311.7))) * 43758.5453); }
float sauce_grain(vec2 p) {
	vec2 i = floor(p), f = smoothstep(0.0, 1.0, fract(p));
	return mix(mix(sauce_hash(i), sauce_hash(i + vec2(1, 0)), f.x), mix(sauce_hash(i + vec2(0, 1)), sauce_hash(i + vec2(1, 1)), f.x), f.y);
}
// 光穿过 thick 米厚的酱还剩多少。
vec3 sauce_through(float thick) { return exp(-thick * vec3(1.3, 4.2, 11.0)); }
