shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, shadows_disabled, fog_disabled;
// 火映在地上的一摊暖光，跟着火一跳一跳。黑石地几乎不吃漫射光，单靠灯照不亮。
#include "flame.gdshaderinc"

void fragment() {
	float r = length(UV * 2.0 - 1.0);
	float beat = 0.85 + 0.30 * (noise21(vec2(clock * 7.0, 3.0)) - 0.5);
	ALBEDO = vec3(1.0, 0.42, 0.06) * pow(max(1.0 - r, 0.0), 2.2) * 0.30 * min(blaze, 2.0) * beat;
}
