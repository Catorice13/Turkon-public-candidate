shader_type spatial;
render_mode unshaded, blend_mix, depth_draw_never, cull_disabled, shadows_disabled;
uniform float progress;

void fragment() {
	vec2 p = UV*2.0-1.0;
	float r = length(p);
	float w = max(fwidth(r),0.003);
	float rim = smoothstep(0.945-w,0.945+w,r)*(1.0-smoothstep(1.0-w,1.0,r));
	float wave = 1.0-smoothstep(0.012,0.022+w,abs(1.0-progress-r));
	float ticks = step(0.55,cos(atan(p.y,p.x)*32.0))*smoothstep(0.84,0.86,r)*step(r,0.93);
	float heat = progress*progress;
	ALBEDO = mix(vec3(1.0,0.03,0.014),vec3(1.7,0.53,0.07),max(wave,ticks));
	ALPHA = clamp((0.18+heat*0.24+0.95*rim+0.66*wave+0.8*ticks)*step(r,1.0),0.0,1.0);
}
