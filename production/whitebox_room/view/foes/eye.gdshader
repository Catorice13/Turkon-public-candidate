shader_type spatial;
render_mode cull_back;
// 青团的眼珠：和芝麻馅一样又黑又亮。第二阶段里面多一团花生酱色的暖光，和花生之心同亮同暗。
uniform vec3 ink : source_color = vec3(0.020, 0.018, 0.022);
uniform vec3 depth : source_color = vec3(0.075, 0.050, 0.035);
uniform vec3 slit : source_color = vec3(1.0, 0.62, 0.20);
uniform vec3 catch_light : source_color = vec3(0.95, 0.98, 1.0);
// 看向哪：眼珠表面上横、竖各偏多少。
uniform vec2 gaze = vec2(0.0);
// 瞳光有多亮；散开了几成。
uniform float lit = 0.0;
uniform float loose = 0.0;
// 眼里那一点亮有多大。只有一点，干干净净的。
uniform float spark = 0.17;

varying vec3 spot;

void vertex() {
	spot = VERTEX;
}

void fragment() {
	vec2 p = spot.xy - gaze;
	// 眼珠里面一圈略浅的深褐，看得出它朝着哪边。
	float iris = 1.0 - smoothstep(0.28, 0.50, length(p));
	// 光沉在眼底，圆圆一团，边是软的，像琥珀里透出来的。
	float r = length((p + vec2(0.0, 0.18)) * vec2(1.0, 0.85));
	float line = 1.0 - smoothstep(mix(0.05, 0.10, loose), mix(0.46, 0.80, loose), r);
	line *= step(0.0, spot.z);
	ALBEDO = mix(ink, depth, iris * 0.35);
	ROUGHNESS = 0.80;
	SPECULAR = 0.15;
	// 眼里的一点亮，落在眼珠偏左、半睁时也露得出来的地方。
	float glint = (1.0 - smoothstep(spark * 0.75, spark, length(spot.xy - gaze * 0.25 - vec2(-0.30, 0.08)))) * step(0.0, spot.z);
	EMISSION = catch_light * glint * 0.95 + slit * (line * lit * mix(0.75, 0.25, loose));
}
