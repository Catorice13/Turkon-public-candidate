float granule(vec2 p) {
	vec3 p3=fract(vec3(p.xyx)*.1031);
	p3+=dot(p3,p3.yzx+33.33);
	return fract((p3.x+p3.y)*p3.z);
}
float pigment(vec2 p){
	vec2 i=floor(p),a=fract(p);
	a=a*a*(3.-2.*a);
	return mix(mix(granule(i),granule(i+vec2(1,0)),a.x),mix(granule(i+vec2(0,1)),granule(i+1.),a.x),a.y);
}
float luma(vec3 c){return dot(c,vec3(.24,.66,.1));}
vec3 to_paper(vec3 c){
	return mix(12.92*c,1.055*pow(max(c,vec3(.00001)),vec3(1./2.4))-.055,step(vec3(.0031308),c));
}
vec3 pool(vec3 color,float keep,float haze) {
	vec3 ink=mix(vec3(luma(color)),color,keep);
	float k=smoothstep(.16,.86,luma(ink));
	return mix(ink,mix(vec3(.32,.413,.437),vec3(.876,.843,.757),k),haze);
}
