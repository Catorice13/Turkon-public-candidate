shader_type spatial;
render_mode cull_disabled, diffuse_lambert, specular_disabled;
#include "ink.gdshaderinc"
uniform sampler2D paving : source_color, filter_linear_mipmap_anisotropic,repeat_disable;
uniform sampler2D puddles : filter_linear_mipmap,repeat_disable;
uniform float phase;
varying vec2 p;
void vertex(){p=VERTEX.xz;}
void fragment(){
	vec2 uv=p/vec2(24.,16.)+.5;
	float wet=texture(puddles,uv).r;
	vec3 base=texture(paving,uv).rgb;
	float streak=dot(p,vec2(-.669,.743));
	float broken=pigment(p*vec2(3.,6.7));
	float reflection=smoothstep(.71,.97,sin(streak*23.4+broken*5.+phase*.37));
	float shine=pow(wet,3.)*reflection*smoothstep(.44,.8,broken);
	base+=vec3(.078,.076,.064)*shine;
	ALBEDO=base*.78;
	EMISSION=base*vec3(.211,.239,.254);
	ROUGHNESS=1.;
}
