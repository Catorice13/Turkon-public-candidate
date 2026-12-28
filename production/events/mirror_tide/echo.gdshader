shader_type spatial;
render_mode unshaded, cull_disabled, depth_test_disabled, depth_draw_never, fog_disabled;
uniform sampler2D pose : repeat_disable, filter_linear;
uniform float clock;
uniform float linked;
uniform vec4 scar;

void vertex() {
	POSITION = vec4(VERTEX.xy*2.0,1.0,1.0);
}

void fragment() {
	vec2 uv = vec2(1.0-SCREEN_UV.x,SCREEN_UV.y);
	float wash = sin(uv.y*91.0-clock*4.3)+0.31*sin(uv.y*303.0+clock*6.0);
	float d = length((SCREEN_UV-scar.xy)*VIEWPORT_SIZE)/max(1.0,scar.z);
	float flash = scar.w*(1.0-smoothstep(0.43,1.0,d));
	uv.x += 0.00082*wash+flash*0.008*sin(uv.y*470.0+clock*33.0);
	vec2 px = 1.42/vec2(textureSize(pose,0));
	vec4 ink = textureLod(pose,uv,0.0);
	float rim = max(textureLod(pose,uv+vec2(px.x,0.0),0.0).a,textureLod(pose,uv-vec2(px.x,0.0),0.0).a);
	rim = max(rim,max(textureLod(pose,uv+vec2(0.0,px.y),0.0).a,textureLod(pose,uv-vec2(0.0,px.y),0.0).a));
	vec3 body = vec3(0.008,0.041,0.095)+ink.rgb*vec3(0.18,0.72,0.86);
	body += vec3(0.006,0.093,0.16)*(0.72+0.57*wash);
	body += vec3(0.42,1.5,2.21)*flash;
	ALBEDO = mix(vec3(0.49,1.65,2.18),body,ink.a);
	ALPHA = linked*max(rim*0.60,ink.a*0.74);
}
