shader_type spatial;
render_mode unshaded,cull_disabled,depth_draw_never;
uniform float readiness=0.0;
uniform float radius;
uniform float half_angle;
uniform float intervals;
varying vec2 point;
void vertex(){point=VERTEX.xz;}
void fragment(){
 float r=length(point);float a=atan(point.x,point.y);
 float n=sin(point.x*33.0+sin(point.y*29.0))*sin(point.y*24.0)*.007;
 float sector=1.-smoothstep(half_angle-.008,half_angle+.007,abs(a));
 float disk=1.-smoothstep(radius-.018,radius+.007,r);
 float rim=smoothstep(radius-.050+n,radius-.022+n,r)*disk;
 float side=smoothstep(half_angle-.031,half_angle-.009,abs(a))*sector*disk;
 float spokes=pow(max(0.,cos((a+half_angle)*PI*intervals/half_angle)),30.)*sector*disk*.14;
 float wave=(1.-smoothstep(.022,.065,abs(r-radius*readiness)))*sector*disk;
 float alpha=(.045+.065*readiness+rim*(.60+.20*readiness)+side*.42+spokes+wave*.09)*sector*disk;
 ALBEDO=mix(vec3(.66,.13,.09),vec3(.93,.34,.20),readiness);
 ALPHA=alpha*smoothstep(.07,.17,r);
}
