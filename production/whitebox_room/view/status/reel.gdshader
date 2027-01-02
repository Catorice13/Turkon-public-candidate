shader_type canvas_item;
render_mode unshaded;
// 单人反胃：整个画面慢慢地歪一下、挤一下。正中间几乎不动，越往边上晃得越多；界面在上一层，不受影响。
uniform sampler2D screen : hint_screen_texture, repeat_disable, filter_linear;
uniform float amount = 0.0;
uniform float now = 0.0;

void fragment() {
	vec2 from = SCREEN_UV - 0.5;
	float wide = SCREEN_PIXEL_SIZE.y / SCREEN_PIXEL_SIZE.x;
	vec2 p = vec2(from.x * wide, from.y);
	float away = smoothstep(0.08, 0.75, length(p));
	// 两道慢波叠着，周期对不上，看不出重复。最慢的一道五秒多一个来回。
	vec2 push = vec2(
		sin(p.y * 5.2 + now * 1.15) + 0.6 * sin(p.y * 2.9 - now * 0.73 + 1.7),
		sin(p.x * 4.1 - now * 0.97 + 0.6) + 0.6 * sin(p.x * 2.3 + now * 0.61)) * 0.0085;
	float turn = 0.016 * sin(now * 0.83) * away;
	vec2 to = p * mat2(vec2(cos(turn), sin(turn)), vec2(-sin(turn), cos(turn)));
	to = mix(p, to, amount) + push * amount * mix(0.22, 1.0, away);
	// 往里收一点点，边上不会露出画面外面。
	to *= 1.0 - 0.030 * amount;
	COLOR = vec4(texture(screen, vec2(to.x / wide, to.y) + 0.5).rgb, 1.0);
}
