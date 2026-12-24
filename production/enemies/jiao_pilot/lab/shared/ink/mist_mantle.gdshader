shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;
uniform vec3 centers[13];
uniform vec3 across[13];
uniform vec3 wind[13];
uniform float clock_s;
varying vec2 mote_corner;
varying float mote_opacity;
float hash21(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
float wash(vec2 p){vec2 i=floor(p),f=fract(p); f=f*f*(3.-2.*f);return mix(mix(hash21(i),hash21(i+vec2(1,0)),f.x),mix(hash21(i+vec2(0,1)),hash21(i+1.),f.x),f.y);}
void vertex(){
 float v=UV.y, x=UV.x*2.-1., phi=x*1.98;
 int row=int(round(v*12.)); vec3 side=across[row], back=cross(vec3(0,1,0),side);
 float fan=smoothstep(0.,.22,v);float rim=abs(x);float stream=length(wind[row].xz);
 float fold=sin(4.2*phi+1.7*v+.55*sin(clock_s*1.8+3.*v));
 float reach=.093+.122*fan+.135*v+.07*v*fold;
 float length_y=(.90-.48*pow(rim,2.4))*(.96+.055*sin(14.*x+1.1));
 vec3 local=side*(sin(phi)*reach+.032*fold*v)+back*(cos(phi)*(.073+.07*fan)+v*(.16+.08*fold));
 local.y=.026-v*length_y+.03*fan*fold + v*v*(.055*sin(2.*clock_s+phi*2.9)+min(.49,.58*stream));
 local+=wind[row]*v*v*.67+centers[row]*v;
 mote_opacity=-1.;
 if(UV2.x>.5){
   mote_corner=UV2-vec2(2.,0.);
   float seed=hash21(UV*112.);
   float age=fract(clock_s*(.50+.27*seed)+seed*17.);
   float spread=sin(phi)*(.06+.19*seed);
   local+=age*(side*spread+back*(.12+.18*seed)+vec3(0,.075+.10*seed,0)+.22*wind[row]);
   local+=side*.045*sin(4.*age+seed*20.)*age;
   float radius=(.012+.029*seed)*(.72+.55*age);
   local+=radius*(mote_corner.x*INV_VIEW_MATRIX[0].xyz*(1.5+.7*seed)+mote_corner.y*INV_VIEW_MATRIX[1].xyz);
   mote_opacity=sin(age*3.14159)*(.32+.30*seed);
 }
 VERTEX=local;
}
void fragment(){
 float x=UV.x,v=UV.y;float motion=clock_s*.22;
 float marbling=wash(vec2(5.*x+.6*sin(5.*v+motion),3.*v-motion*.20));
 float strokes=wash(vec2(26.*x+2.9*marbling,4.5*v-motion*.44));
 float fibres=wash(vec2(x*91.+6.*marbling,v*15.-motion));
 float torn=.72+.22*(strokes-.42)+.14*(marbling-.45)+.12*sin(22.*x+marbling*3.);
 float lower=v-torn;
 float feather=1.-smoothstep(-.12,.075,lower+.073*(.5-fibres));
 float dust=smoothstep(.51,.76,fibres)*smoothstep(.36,.65,strokes)*(1.-smoothstep(.04,.19,lower));
 float fringe=smoothstep(.24,.86,v);float edge=smoothstep(.0,.043,min(x,1.-x)+.024*(strokes-.5));
 float density=mix(.97,.65,fringe)*(1.-.50*fringe*smoothstep(.48,.78,strokes));
 float alpha=max(feather*density,dust*.53)*edge;
 if(mote_opacity>=0.){
   float broken=wash(mote_corner*3.+UV*31.);
   alpha=mote_opacity*(1.-smoothstep(.30,1.0,length(mote_corner)+.48*(broken-.47)));
 }
 if(alpha<.025)discard;
 float grain=clamp(.45*marbling+.45*strokes+.10*fibres,0.,1.);
 vec3 tone=mix(vec3(.066,.093,.084),vec3(.315,.365,.307),smoothstep(.17,.84,grain));
 tone=mix(tone,vec3(.41,.46,.37),fringe*.36+max(0.,lower)*.5);
 ALBEDO=OUTPUT_IS_SRGB?tone:pow(tone,vec3(2.2)); ALPHA=alpha;
}
