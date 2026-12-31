shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled, fog_disabled, world_vertex_coords;
// 热浪：把后面的画面推歪。两种用法，都是朝着镜头的一片：
//   ring 小于 0    火舌的尖端和它上方：跟着同一团火往上窜，火尖在哪，哪里就扭
//   ring 0 到 1    猛地炸开时推出去的一圈，走到 1 就没了；整片往镜头前挪，不会被地面切掉
// 只折射不透明的东西；地上的红色预警画在它后面，照样看得清。
#include "flame.gdshaderinc"
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
// 火尖最多推歪多少米。
uniform float power = 0.23;
uniform float push = 0.030;
// 推出去的那一圈带一点什么颜色。
instance uniform vec3 glint : source_color = vec3(1.0, 0.86, 0.46);
instance uniform float ring = -1.0;
varying vec2 raw;

void vertex() {
	vec2 at = vec2(UV.x - 0.5, 0.5 - UV.y);
	if (ring >= 0.0) {
		VERTEX = MODEL_MATRIX[3].xyz + INV_VIEW_MATRIX[0].xyz * at.x * length(MODEL_MATRIX[0].xyz) + INV_VIEW_MATRIX[1].xyz * at.y * length(MODEL_MATRIX[1].xyz) + INV_VIEW_MATRIX[2].xyz * 6.0;
	} else {
		vec2 p;
		VERTEX = flame_card(vec2(at.x, at.y + 0.5), vec2(4.2, flame_top() + 1.7), 0.0, -0.12, 0.0, MODEL_MATRIX, INV_VIEW_MATRIX, p);
		raw = vec2(at.x * 4.2, p.y);
	}
}

void fragment() {
	vec2 off;
	float mask;
	float lift = 0.0;
	if (ring >= 0.0) {
		vec2 p = UV * 2.0 - 1.0;
		float r = length(p);
		float at = mix(0.10, 0.92, 1.0 - pow(1.0 - ring, 2.4));
		float band = 1.0 - smoothstep(0.0, 0.075, abs(r - at));
		mask = clamp(band * (1.0 - ring) * 2.5, 0.0, 1.0);
		off = -normalize(p + vec2(0.0001)) * band * sign(r - at + 0.001) * push * (1.0 - ring) * vec2(VIEWPORT_SIZE.y / VIEWPORT_SIZE.x, 1.0);
		lift = pow(band, 7.0) * 0.55 * (1.0 - ring) * (1.0 - ring);
	} else {
		vec2 p = raw;
		p.x -= dot(drift, INV_VIEW_MATRIX[0].xyz) * p.y * p.y * 0.28;
		vec2 stir;
		float f = flame(p, false, stir);
		// 火边内外各一截，越往尖上越重；贴地的根部不扭。
		float tip = smoothstep(-1.15, -0.10, f) * smoothstep(0.55, 1.7, p.y) * smoothstep(2.1, 1.3, abs(raw.x)) * smoothstep(flame_top() + 1.6, flame_top() + 0.5, p.y);
		mask = clamp(tip * 1.6, 0.0, 1.0) * smoothstep(0.05, 0.4, blaze);
		off = stir * power * tip * min(blaze, 1.7) * vec2(PROJECTION_MATRIX[0][0], -PROJECTION_MATRIX[1][1]) * 0.5;
	}
	ALBEDO = texture(screen, SCREEN_UV + off).rgb + glint * lift;
	ALPHA = mask;
}
