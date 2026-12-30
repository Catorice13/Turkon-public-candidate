shader_type canvas_item;
render_mode unshaded, blend_add;
// 一圈涟漪盖一个章，全部叠加在涟漪图上，几圈相遇自然互相穿过去。
// 每个实例：哪一刻起的、多久散完、多高（米）、波长（米）。时刻只存 0 到 SPAN 的一段，精度才够。
const float SPAN = 32.0;
uniform float now = 0.0;

varying flat vec4 ring;
varying vec2 at;

void vertex() {
	float age = mod(now - INSTANCE_CUSTOM.x + SPAN, SPAN);
	float life = INSTANCE_CUSTOM.y;
	float wave = INSTANCE_CUSTOM.w;
	// 波长越长跑得越快，荡开以后越来越矮。
	float speed = 0.75 + 1.9 * wave;
	float front = wave * 0.35 + speed * age * (1.0 - 0.22 * age / max(life, 0.01));
	float t = age / max(life, 0.01);
	float high = INSTANCE_CUSTOM.z * (1.0 - t) * (1.0 - t) * smoothstep(0.0, 0.05, age) / sqrt(1.0 + front / max(wave, 0.01) * 0.30);
	if (t >= 1.0) { high = 0.0; }
	ring = vec4(front, wave, high, t);
	float reach = high > 0.0 ? front + wave * 1.4 : 0.0;
	at = VERTEX * reach;
	VERTEX = at;
}

// 外沿干脆，里面拖着越来越弱的几道。
float lift(float r) {
	float s = (r - ring.x) / ring.y;
	float body = s > 0.0 ? exp(-s * s * 5.0) : exp(-s * s * mix(0.55, 0.16, ring.w));
	return cos(s * TAU) * body * ring.z;
}

void fragment() {
	float r = length(at);
	float gap = ring.y * 0.06;
	float slope = (lift(r + gap) - lift(r - gap)) / (2.0 * gap);
	COLOR = vec4(at / max(r, 0.001) * slope, lift(r), 1.0);
}
