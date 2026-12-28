shader_type canvas_item;
render_mode unshaded, blend_disabled;

uniform sampler2D shops : hint_screen_texture, filter_linear_mipmap, repeat_disable;
uniform vec2 corner;
uniform vec2 extent;
uniform float direction;

float band(float p, float a, float b, float feather) {
	return smoothstep(a-feather,a+feather,p)*(1.-smoothstep(b-feather,b+feather,p));
}

void fragment() {
	// Orthographic elevation of a bay window. Its opaque return is the joint
	// between cameras; the two panes never sample the other district.
	vec2 uv=SCREEN_UV;
	vec2 local=(uv-.5)*extent-corner;
	float x=direction*local.x;
	float y=local.y+.66;
	float r=abs(x);
	float h=y-.215*r;
	float glass=1.-smoothstep(.09,.46,r);
	float frost=glass*glass;
	float px=max(.0012,SCREEN_PIXEL_SIZE.y*extent.y);
	vec2 bend=vec2(sin(123.*x)*.0025+.007*sign(x),.003*cos(h*34.))*frost;
	vec3 c;
	if (x>0.) {
		vec2 v=uv+bend;
		vec2 dx=vec2(.008,.003)*frost;
		vec2 dy=vec2(-.004,.012)*frost;
		c=texture(TEXTURE,v).rgb*.32+.17*(texture(TEXTURE,v-dx).rgb+texture(TEXTURE,v+dx).rgb+
			texture(TEXTURE,v-dy).rgb+texture(TEXTURE,v+dy).rgb);
	} else {
		c=textureLod(shops,uv+bend,4.*frost).rgb;
	}
	vec3 daylight=mix(vec3(.51,.64,.71),vec3(.93,.84,.64),smoothstep(-.18,.2,x));
	c=mix(c,daylight,.32*glass);
	c+=.16*glass*band(h+.72*x,.43,.51,.017);
	c+=.07*glass*band(h+.72*x,.525,.54,.006);
	// A pair of receding soffits, light strips and a deep frame in front of
	// the glass. Only the bevel and return are solid across the full height.
	float brace=band(h,.245,.342,.003)+band(h,1.136,1.195,.003);
	c=mix(c,vec3(.18,.22,.27)+daylight*.19,brace*glass*.84);
	c+=glass*daylight*.67*(band(h,.315,.326,px)+band(h,1.15,1.156,px));
	float mullion=band(r,.228,.246,px);
	c=mix(c,vec3(.21,.25,.28),mullion*glass);
	c+=glass*.37*band(r,.226,.229,px);
	c*=1.-.37*exp(-max(0.,r-.065)*23.);
	float light=.07*cos(h*9.)+.055*sin(h*14.)+.08*band(h,.62,.96,.11);
	vec3 face=mix(vec3(.35,.37,.41),vec3(.73,.71,.66),smoothstep(-.006,.006,x));
	face+=light+vec3(.09,.071,.03)*exp(-r*81.);
	face*=1.-.49*band(fract(h*2.25),.485,.494,.003);
	face=mix(face,vec3(.13,.16,.19),band(r,.046,.067,px));
	face+=daylight*(.43*band(r,.064,.069,px)+.32*band(r,.041,.045,px));
	face+=vec3(.85,.76,.54)*band(r,.052,.058,px);
	face+=vec3(.16,.15,.12)*band(x,.002,.006,px);
	c=mix(c,face,1.-smoothstep(.067,.071,r));
	COLOR=vec4(c,1.);
}
