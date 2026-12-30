// 整片水面共用的涟漪图：从正上方看下去的一张小图，由 pond.gd 每步画一次。
// r、g 是水面在 x、z 两个方向上的坡度，b 是比平时高出多少米。
uniform sampler2D ripples : repeat_disable, filter_linear, hint_default_black;
// 图盖住的范围：左上角 x、z，宽、高，单位米。
uniform vec4 ripple_box = vec4(-14.0, -12.0, 28.0, 28.0);

vec3 stir(vec2 p) {
	vec2 uv = (p - ripple_box.xy) / ripple_box.zw;
	vec2 inside = smoothstep(vec2(0.0), vec2(0.02), uv) * smoothstep(vec2(0.0), vec2(0.02), 1.0 - uv);
	return textureLod(ripples, uv, 0.0).rgb * inside.x * inside.y;
}
