shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
// 踩水和落地时溅起的一圈。ring 为 1 时是贴着地面的水纹，为 0 时是立起来的水冠。
uniform sampler2D cloud : repeat_enable, filter_linear_mipmap, hint_default_white;
uniform vec3 tint : source_color = vec3(0.90, 0.97, 1.0);
uniform float ring = 1.0;
// 0 到 1，走完就看不见了。
uniform float age = 1.0;

void fragment() {
	float left = 1.0 - age;
	ALBEDO = tint;
	if (ring > 0.5) {
		float r = length(UV * 2.0 - 1.0);
		float n = texture(cloud, UV * 0.8).r;
		float at = mix(0.12, 0.92, 1.0 - left * left);
		float line = exp(-pow((r - at) * 16.0, 2.0)) + 0.55 * exp(-pow((r - at * 0.68) * 20.0, 2.0)) + 0.3 * exp(-pow((r - at * 0.42) * 24.0, 2.0));
		ALPHA = clamp(line * (0.45 + 0.9 * n) * left * 1.2, 0.0, 1.0) * step(r, 1.0);
	} else {
		float up = 1.0 - UV.y;
		float n = texture(cloud, vec2(UV.x * 3.0, 0.2 + age * 0.15)).r * 0.6 + texture(cloud, vec2(UV.x * 9.0, up * 0.5 - age * 0.6)).r * 0.4;
		float tall = sin(clamp(age * 1.25, 0.0, 1.0) * PI) * smoothstep(0.32, 0.75, n) * 1.3;
		ALPHA = clamp((1.0 - smoothstep(tall * 0.5, tall + 0.02, up)) * (0.35 + 0.6 * n) * left * 1.5, 0.0, 1.0);
	}
}
