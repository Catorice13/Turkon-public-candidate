// 水面、积水和石板共用：噪声、涟漪和镜面反射。
// mirror 是镜像镜头拍到的画面，左右一致、上下颠倒，四周多拍了一圈（mirror_zoom 倍）。
uniform sampler2D cloud : repeat_enable, filter_linear_mipmap, hint_default_white;
uniform sampler2D mirror : repeat_disable, filter_linear, hint_default_black;
uniform float mirror_zoom = 1.2;
// 反射还剩多少。翻转途中地面不再水平，要收掉。
uniform float level = 1.0;
// 1 是风停了，水面平得像镜子。
uniform float still = 0.0;
// 翻转以后换了地方，花纹要接得上。
uniform vec2 shift = vec2(0.0);

float mist(vec2 p) { return texture(cloud, p).r; }

float swell(vec2 p, float t) {
	return mist(p * 0.043 + vec2(t * 0.0060, t * 0.0043)) * 1.0 + mist(p * 0.131 - vec2(t * 0.0105, -t * 0.0071)) * 0.42 + mist(p * 0.37 + vec2(-t * 0.017, t * 0.021)) * 0.13;
}

// 水面在两个方向上的坡度。
vec2 slope(vec2 p, float t, float gap) {
	float here = swell(p, t);
	return vec2(swell(p + vec2(gap, 0.0), t) - here, swell(p + vec2(0.0, gap), t) - here) / gap;
}

vec3 reflected(vec2 screen, vec2 push) {
	vec2 uv = vec2(screen.x, 1.0 - screen.y);
	uv = (uv - 0.5) / mirror_zoom + 0.5 + push;
	return textureLod(mirror, clamp(uv, vec2(0.002), vec2(0.998)), 0.0).rgb;
}
