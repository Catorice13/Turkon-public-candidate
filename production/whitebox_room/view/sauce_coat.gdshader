shader_type spatial;
render_mode cull_back;
// 裹在武器外面的一层酱，按长度分头、中、尾三截。画在原来的材质之上，所以换什么武器都能用。
// tints 的第 0 个是头。透明度为 0 表示这个槽是空的，露出武器本来的样子。
uniform mat4 to_weapon;
/** 武器沿自身方向的起止位置。 */
uniform vec2 ends = vec2(0.0, 1.0);
uniform vec4 tints[3] : source_color;
uniform vec4 specks[3] : source_color;
uniform float thickness = 0.009;
varying vec3 spot;

float hash(vec3 p) { return fract(sin(dot(p, vec3(41.3, 289.1, 113.7))) * 43758.5); }
float noise(vec3 p) {
	vec3 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	float a = mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y);
	i.z += 1.0;
	float b = mix(mix(hash(i), hash(i + vec3(1, 0, 0)), f.x), mix(hash(i + vec3(0, 1, 0)), hash(i + vec3(1, 1, 0)), f.x), f.y);
	return mix(a, b, f.z);
}

void vertex() {
	VERTEX += NORMAL * thickness / max(length(MODEL_MATRIX[0].xyz), 0.001);
	spot = (to_weapon * MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float flow = noise(spot * vec3(17.0, 17.0, 9.0));
	float along = clamp((spot.z - ends.x) / (ends.y - ends.x), 0.0, 0.999) * 3.0 + (flow - 0.5) * 0.42;
	along = clamp(along, 0.0, 2.999);
	int slot = 2 - int(floor(along));
	// 两截之间留一道缝，淌下来的边缘是弯的，也有几处没抹匀。
	float inside = min(fract(along), 1.0 - fract(along));
	float cover = min(inside * 5.0, noise(spot * 31.0 + 7.0) + 0.42);
	if (tints[slot].a < 0.5 || cover < 0.5) {
		discard;
	}
	float grain = step(0.80, noise(spot * 95.0));
	vec3 tint = tints[slot].rgb * mix(0.62, 1.05, smoothstep(0.5, 0.9, cover));
	ALBEDO = mix(tint, specks[slot].rgb, grain * 0.7);
	ROUGHNESS = 0.22;
	SPECULAR = 0.6;
	EMISSION = tint * 0.10;
}
