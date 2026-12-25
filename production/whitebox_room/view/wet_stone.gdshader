shader_type spatial;
// 早市白板地面：微潮的石板，凹处积一层薄水。顶点色给不同房间染色，没有顶点色时不变。
uniform vec3 stone : source_color = vec3(0.56, 0.60, 0.62);
uniform vec3 grout : source_color = vec3(0.36, 0.41, 0.44);
uniform float tile = 1.2;
varying vec3 world;

float hash(vec2 p) { return fract(sin(dot(p, vec2(41.3, 289.1))) * 43758.5); }
float noise(vec2 p) {
	vec2 i = floor(p), f = fract(p);
	f = f * f * (3.0 - 2.0 * f);
	return mix(mix(hash(i), hash(i + vec2(1, 0)), f.x), mix(hash(i + vec2(0, 1)), hash(i + vec2(1, 1)), f.x), f.y);
}

void vertex() { world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz; }

void fragment() {
	vec2 p = world.xz / tile;
	p.x += 0.5 * mod(floor(p.y), 2.0);
	vec2 cell = floor(p), f = fract(p);
	float line = min(min(f.x, 1.0 - f.x), min(f.y, 1.0 - f.y));
	float w = fwidth(line);
	float seam = 1.0 - smoothstep(0.018 - w, 0.030 + w, line);
	float pool = smoothstep(0.52, 0.74, noise(world.xz * 0.55) * 0.6 + noise(world.xz * 1.7) * 0.4);
	vec3 base = stone * (0.93 + 0.14 * hash(cell));
	ALBEDO = mix(base, grout, seam * 0.8) * mix(1.0, 0.84, pool) * COLOR.rgb;
	ROUGHNESS = mix(0.52, 0.07, pool);
	SPECULAR = mix(0.4, 0.6, pool);
}
