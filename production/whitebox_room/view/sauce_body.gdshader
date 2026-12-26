shader_type spatial;
// 一团有厚度的酱：油亮，里面有颗粒或气泡。飞行物都用它。
uniform vec3 tint : source_color = vec3(0.8, 0.1, 0.05);
uniform vec3 speck : source_color = vec3(1.0, 0.6, 0.4);
uniform float grains = 34.0;
varying vec3 spot;

float hash(vec3 p) { return fract(sin(dot(p, vec3(41.3, 289.1, 113.7))) * 43758.5); }

void vertex() { spot = VERTEX; }

void fragment() {
	vec3 cell = floor(spot * grains);
	float dot_size = length(fract(spot * grains) - 0.5);
	float grain = step(0.80, hash(cell)) * (1.0 - smoothstep(0.26, 0.36, dot_size));
	float rim = pow(1.0 - clamp(dot(NORMAL, VIEW), 0.0, 1.0), 2.0);
	ALBEDO = mix(tint * (1.0 - rim * 0.45), speck, grain * 0.8);
	ROUGHNESS = 0.16;
	SPECULAR = 0.65;
	EMISSION = tint * 0.16;
}
