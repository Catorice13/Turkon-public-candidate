shader_type spatial;
render_mode unshaded, fog_disabled, depth_draw_never;
uniform sampler2D cloud : repeat_enable, filter_linear_mipmap;
uniform sampler2D scene : hint_screen_texture, repeat_disable, filter_linear;
uniform sampler2D depth_map : hint_depth_texture, repeat_disable, filter_nearest;
uniform float age;
uniform float splash;
varying vec2 plane;

void vertex(){
	plane=VERTEX.xz;
}

void fragment(){
	float radius=length(plane);
	vec2 grain=vec2(texture(cloud,plane*.79+vec2(.02,-.015)*age).r,
		texture(cloud,plane.yx*1.31+vec2(.018,.017)*age).r)-.5;
	float wind=texture(cloud,plane*vec2(1.22,5.4)+.24*grain+vec2(.023,-.089)*age).r-.5;
	float q=radius-.15-max(0.,splash)*1.21+grain.y*.056;
	float wake=exp(-q*q*61.)*step(0.,splash)*smoothstep(.0,.075,splash);
	vec2 slope=grain*.085+vec2(.016,.061)*wind+plane/max(.01,radius)*wake*.17*sin(29.*q);
	vec2 uv=SCREEN_UV+(VIEW_MATRIX*vec4(slope.x,0.,slope.y,0.)).xy*.107*(1.-smoothstep(.54,.705,radius));
	// Refract only geometry below the surface, never the passing face or the rim.
	float z=texture(depth_map,uv).r;
	vec4 hit=INV_PROJECTION_MATRIX*vec4(uv*2.-1.,z,1.);
	float path=VERTEX.z-hit.z/hit.w;
	if(path<0.){uv=SCREEN_UV;}
	vec3 bed=texture(scene,uv).rgb;
	float depth=max(0.,path);
	vec3 deep=mix(vec3(.002,.012,.023),vec3(.013,.084,.09),smoothstep(.03,.77,radius+grain.y*.11));
	vec3 through=mix(deep,bed,exp(-depth*vec3(1.48,.94,.86))*(1.-smoothstep(1.32,2.2,depth)));
	float sun=plane.x*.67-plane.y*.53+wind*.12+grain.x*.39+slope.y;
	float sky=smoothstep(-.08,.44,sun)*(1.-smoothstep(.46,.59,sun));
	float skim=smoothstep(.265,.316,wind+.18*grain.y);
	float rim=smoothstep(.669,.708,radius+.013*wind);
	float line=1.-smoothstep(.0,.007,abs(radius-.698+.008*wind));
	float sparkle=sky*skim*(.33+1.8*max(0.,wind));
	vec3 light=mix(vec3(.28,.61,.67),vec3(.98,.92,.67),smoothstep(.25,.47,sun));
	ALBEDO=through+light*(.013+.061*sky+.18*rim+.22*line+sparkle+(.13+.67*skim)*wake);
	ALPHA=1.;
}
