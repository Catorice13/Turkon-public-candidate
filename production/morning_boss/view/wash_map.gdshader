shader_type canvas_item;
render_mode unshaded, blend_add;
// 冲击波底下的水：前面先陷下去一点，浪身把水推起来，后面跟着一串余波。
// 每个实例：半径、浪身多宽、多高、后面的余波拖多长，单位米。
varying flat vec4 wave;
varying vec2 at;

void vertex() {
	wave = INSTANCE_CUSTOM;
	at = VERTEX * (wave.z > 0.0 ? wave.x + 1.2 : 0.0);
	VERTEX = at;
}

float lift(float r) {
	float s = r - wave.x;
	float swell = exp(-pow(s / (wave.y * 0.9), 2.0)) - 0.45 * exp(-pow((s - wave.y * 1.7) / (wave.y * 1.1), 2.0));
	float tail = s < 0.0 ? cos(s * TAU / 0.62) * exp(s / max(wave.w, 0.05)) * smoothstep(0.0, wave.y, -s) * 0.34 : 0.0;
	return (swell + tail) * wave.z * smoothstep(0.0, 0.25, r);
}

void fragment() {
	float r = length(at);
	float slope = (lift(r + 0.02) - lift(r - 0.02)) / 0.04;
	COLOR = vec4(at / max(r, 0.001) * slope, lift(r), 1.0);
}
