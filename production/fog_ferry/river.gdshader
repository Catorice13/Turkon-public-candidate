shader_type spatial;
render_mode unshaded, cull_back, shadows_disabled;
#include "../morning_room/view/wet.gdshaderinc"

uniform vec2 boat;
uniform vec2 escort;
uniform vec2 second_hit;
uniform vec4 trail[24]; // x, radius, decayed velocity, heading
uniform vec3 impact;
uniform float age;
uniform float inside;
uniform float mall;
uniform float lift;
varying vec2 here;
varying vec3 ripple;

// Travelling packet: height and its horizontal derivatives share phase.
vec3 packet(vec2 d, float radius, float strength) {
	float r = max(.015,length(d));
	float q = r-radius;
	float envelope = strength*exp(-q*q*5.);
	float phase = q*10.5;
	float h = cos(phase)*envelope;
	return vec3(d/r*(-10.5*sin(phase)*envelope-10.*q*h),h);
}

void vertex() {
	// Fixed 8 cm grid in the shipping lane, stretching only beyond the visible wake.
	vec2 edge = max(abs(VERTEX.xz)-vec2(13.,6.),vec2(0.));
	VERTEX.xz += sign(VERTEX.xz)*edge*edge*vec2(9.,20.);
	here = (MODEL_MATRIX * vec4(VERTEX,1.0)).xz;
	ripple=vec3(0.);
	if (abs(here.y)<6. && abs(here.x-boat.x)<13.) {
		for(int i=0; i<24; i++){
			vec4 source=trail[i];
			vec2 d=here-vec2(source.x,0.);
			ripple+=packet(d-vec2(2.40*source.w,0.),source.y+.47,.035*source.z);
			ripple+=packet(d+vec2(2.69*source.w,0.),source.y+.39,.024*source.z);
			if (escort.y>0.) {
				d-=escort-boat;
				ripple+=packet(d-vec2(2.40*source.w,0.),source.y+.47,.032*source.z);
				ripple+=packet(d+vec2(2.69*source.w,0.),source.y+.39,.022*source.z);
			}
		}
		if (impact.y>0. && impact.y<3.3) {
			vec2 d=vec2((here.x-impact.x)*.65,here.y);
			float force=.073*impact.z*smoothstep(0.,.112,impact.y)*exp(-1.09*impact.y);
			float radius=.92+impact.y*1.56;
			vec3 ring=packet(d,radius,force)-packet(d,radius-.44,force*.54);
			ring+=packet(d+vec2(0.,3.12),radius,force*.46);
			ripple+=ring*vec3(.65,1.,1.);
		}
		if (escort.y>0. && second_hit.y>0. && second_hit.y<3.3) {
			vec2 d=vec2((here.x-second_hit.x)*.65,here.y-escort.y);
			float force=.067*impact.z*smoothstep(0.,.112,second_hit.y)*exp(-1.09*second_hit.y);
			ripple+=packet(d,.92+second_hit.y*1.56,force)*vec3(.65,1.,1.);
		}
		VERTEX.y+=ripple.z;
	}
}

void fragment() {
	vec2 p = here - boat;
	vec2 wave = slope(here,age,.22);
	vec2 chop = slope(here * 3.7,age*1.9,.24);
	float streak = mist(here * vec2(.13, .51) - vec2(age*.019,0.0));
	float wash = exp(-abs(length(p*vec2(.28,1.))-.91)*6.);
	if (escort.y>0.) {
		wash=max(wash,exp(-abs(length((here-escort)*vec2(.28,1.))-.91)*6.));
	}
	vec2 bend = wave*.53+chop*(.033+.078*streak)+ripple.xy*.76;
	bend.y += sign(p.y)*.049*wash;
	vec2 offset = (VIEW_MATRIX * vec4(bend.x,0.,bend.y,0.)).xy;
	vec2 uv = SCREEN_UV-vec2(0.,lift);
	vec3 sky = reflected(uv,offset*vec2(.075,.21));
	vec3 smear = (reflected(uv,offset*.15+vec2(0.,.011))+reflected(uv,offset*.13-vec2(0.,.011)))*.5;
	float depth = smoothstep(.41,1.,SCREEN_UV.y);
	vec3 jade = mix(vec3(.115,.253,.23),vec3(.047,.127,.16),mall);
	vec3 water = mix(mix(sky,smear,.27),jade,.14+.24*depth);
	water *= (1.+clamp(bend.y*.62,-.18,.25))*(1.-.44*inside);
	float crest=smoothstep(.002,.032,ripple.z+chop.x*.007);
	float foam=smoothstep(.25,.71,streak+.51*chop.y+.37*chop.x);
	water += vec3(.86,.96,1.)*(crest*(.22+.63*foam)+.084*wash)*(.26+streak);
	water += vec3(.66,.52,.34)*smoothstep(.63,.77,streak)*smoothstep(.027,.12,chop.x)*.52;
	ALBEDO = water;
}
