shader_type spatial;
// Brushed panels catch the long ceiling diffusers. Keep their reflected image
// in the hall's coordinates while the grain travels with each moving leaf.
uniform float night = 0.;
uniform mat4 car_space;
varying vec3 pos;
varying vec3 local;
varying vec3 side;

void vertex(){
	local = VERTEX;
	pos = (car_space * MODEL_MATRIX * vec4(VERTEX,1.)).xyz;
	side = mat3(car_space)*MODEL_NORMAL_MATRIX*NORMAL;
}

float glow(float x,float width){
	return exp(-abs(x)/width);
}

void fragment(){
	vec3 tint = pow(COLOR.rgb,vec3(2.2));
	float steel = UV.y;
	float lamp = UV2.x;
	float x = pos.x+.12*pos.y+.45*side.x;
	float line = local.y*832.+local.x*1.7;
	float grain = (fract(sin(floor(line)*17.43)*4734.772)-.5)/(1.+fwidth(line));
	float gleam = .17+.15*cos(4.43*x)+.09*cos(8.7*x-.47);
	gleam += 1.11*glow(x+.98,.32)+1.34*glow(x-1.49,.19)+.63*glow(x-.77,.098);
	gleam += .43*glow(abs(x)-2.63,.34)+.39*glow(pos.y-2.86,.16);
	gleam *= (.72+.32*smoothstep(0.,1.8,pos.y))*(1.+.24*grain);
	vec3 reflected = gleam*mix(vec3(.78,.89,1.05),vec3(1.17,1.1,.97),smoothstep(-1.8,1.9,x));
	float dim = mix(1.,.012,night);
	ALBEDO=tint*dim*(lamp>0.?.14:1.)*(1.-steel*.74);
	SPECULAR=.2;
	METALLIC=steel;
	ROUGHNESS=clamp(UV.x+.13*grain,.13,.95);
	EMISSION=reflected*tint*steel*dim+tint*lamp;
}
