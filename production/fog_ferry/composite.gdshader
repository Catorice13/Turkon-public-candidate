shader_type canvas_item;
render_mode unshaded;
uniform sampler2D plate : source_color, filter_linear;
uniform vec2 pier;
void fragment() {
	vec4 live = texture(TEXTURE,UV);
	float side = max(pier.x-UV.x,UV.x-pier.y);
	float uncovered = smoothstep(-.00032,.00032,side);
	COLOR = vec4(mix(texture(plate,UV).rgb,live.rgb,live.a*uncovered),1.);
}
