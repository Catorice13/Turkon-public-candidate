shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, shadows_disabled;

void fragment() {
	// The rebate shades the edges. Keep the centre clear over the payline.
	float edge = pow(abs(2.0*UV.y-1.0), 4.0);
	float band = UV.x + 0.18*UV.y;
	float reflection = (1.0-smoothstep(0.0,0.065,abs(band-0.27)))*0.08
		+ (1.0-smoothstep(0.0,0.011,abs(band-0.36)))*0.11;
	ALBEDO = mix(vec3(0.027,0.049,0.063),vec3(0.85,0.97,1.0),smoothstep(0.0,0.074,reflection));
	ALPHA = 0.015 + 0.43*edge + reflection;
}
