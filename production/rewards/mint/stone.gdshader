shader_type spatial;
varying vec2 pos;
void vertex() {
	pos = VERTEX.xz;
}
void fragment() {
	vec2 uv = pos * mat2(vec2(1.5, 0.63),vec2(-0.3, 1.0));
	float strand = uv.y + sin(uv.x*4.0 + sin(uv.x*13.0)*0.75)*0.03 + sin(uv.x*27.0+uv.y*12.0)*0.012;
	float grain = fract(sin(dot(uv,vec2(37.4,92.9)))*19412.0);
	float vein = pow(abs(cos(9.0*strand+0.016*grain)),290.0);
	float shade = smoothstep(-0.9,0.6,uv.y-0.45*uv.x);
	ALBEDO = mix(vec3(0.003,0.009,0.012),vec3(0.018,0.044,0.051), shade) *
			(0.87 + grain*0.09 + 0.09*sin(38.0*strand) + 0.18*vein);
	// Soft contact under the two suspended pieces on the turntable.
	vec2 coin = (pos - vec2(-0.35,0.0))*vec2(5.4,13.0);
	vec2 bar = (pos - vec2(0.199,0.0))*vec2(2.8,5.4);
	ALBEDO *= 1.0 - 0.69 * max(exp(-dot(coin,coin)),exp(-dot(bar,bar)));
	ROUGHNESS = .61 + .08 * grain;
	SPECULAR = .19;
}
