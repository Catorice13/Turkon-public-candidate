// 台桌的石英：石头本身沿用 quartz.gdshaderinc，另外加上一块块板的深浅、倒角拼缝、台沿下的暗、踢脚灯往上的漫光和少量使用痕迹。
//   UV 是 [沿台桌走了多远, 高度]，沉下去时跟着台身走；UV2 是 [这块板的深浅 0..1, 离最近的拼缝多远（前负后正）]；COLOR.r 是 1 立面、0 台面
#include "quartz.gdshaderinc"
uniform float kick = 0.11;
uniform float brow = 0.676;
uniform vec3 lamp : source_color = vec3(0.68, 0.86, 1.0);
varying vec2 run;
varying vec2 slab;
varying float wall;
varying vec3 onward;

void vertex() {
	world = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	run = UV;
	slab = UV2;
	wall = COLOR.r;
	onward = mat3(MODEL_MATRIX) * TANGENT;
}

// 碎石粒：位置、大小各不相同，边上被噪声啃得不圆。比 quartz.gdshaderinc 里那层圆点更像真石英，颜色照旧。
float chips(vec3 at, float size, float many, float px) {
	vec3 p = at / size + 0.55 * (vec3(noise31(at * 2.1 / size), noise31(at * 2.1 / size + 7.0), noise31(at * 2.1 / size + 13.0)) - 0.5);
	vec3 cell = floor(p);
	float most = 0.0;
	float h = hash31(cell + 17.0);
	vec3 off = vec3(hash31(cell + 3.1), hash31(cell + 5.7), hash31(cell + 9.3)) * 0.5 + 0.25;
	vec3 d = abs(p - cell - off);
	float far = max(length(d), (d.x + d.y + d.z) * 0.66);
	float wide = px / size;
	float r = mix(0.12, 0.44, hash31(cell + 21.0));
	most = step(1.0 - many, h) * (1.0 - smoothstep(r - wide * 0.5, r + 0.06 + wide * 0.5, far));
	return mix(most, many * 0.10, smoothstep(0.5, 1.3, wide));
}
vec3 stone(vec3 at, float px, out float rough) {
	float cloud = noise31(at * 2.1) * 0.6 + noise31(at * 5.3 + 4.0) * 0.4;
	vec3 tint = pale * mix(0.92, 1.04, cloud);
	tint = mix(tint, grey, 0.62 * chips(at, 0.034, 0.46, px));
	tint = mix(tint, grey * 0.6, 0.55 * chips(at + 2.3, 0.015, 0.30, px));
	tint = mix(tint, warm, 0.55 * chips(at + 4.7, 0.047, 0.32, px));
	tint = mix(tint, vec3(0.98, 0.96, 0.93), 0.60 * chips(at + 9.1, 0.040, 0.45, px));
	rough = 0.13 + 0.05 * cloud;
	return tint;
}
vec3 counter_look(out float rough, out float lean, out vec3 glow) {
	float px = max(length(fwidth(world)) * 0.7, 0.0002);
	vec3 tint = stone(world, px, rough);
	vec3 still = pale * mix(0.84, 1.02, noise31(world * 1.3 + 2.0));
	// 立面颗粒退后一点，换成大片的云和几条游走的细脉；每块板深浅不同。
	float cloud = noise31(world * vec3(1.6, 2.6, 1.6) + slab.x * 40.0);
	float vein = abs(noise31(world * 1.15 + slab.x * 17.0 + 0.5 * noise31(world * 4.0)) - 0.5);
	vein = smoothstep(0.030 + px, 0.0, vein) * smoothstep(0.35, 0.7, noise31(world * 0.9 + 9.0));
	vec3 face = mix(tint, still * 0.90, 0.42) * mix(0.80, 1.02, cloud) * mix(0.90, 1.05, slab.x);
	face = mix(face, warm * 0.62, vein * 0.20);
	// 台沿底下压着一道暗，往下很快亮回来；底边接着踢脚灯的冷光。
	face *= mix(0.42, 1.0, smoothstep(0.0, 0.11, brow - run.y));
	face *= mix(0.80, 1.0, smoothstep(0.0, 0.22, run.y - kick));
	float foot = exp(-max(run.y - kick, 0.0) * 13.0);
	glow = lamp * foot * 0.075 * wall;
	// 拼缝：两边各倒一点角，中间一线深色。
	float near = abs(slab.y);
	float gap = max(0.0028, px * 0.6);
	float dark = smoothstep(gap * 1.7, gap * 0.5, near) * min(1.0, 0.0044 / gap);
	face *= 1.0 - 0.72 * dark;
	tint = mix(tint, face, wall);
	lean = -sign(slab.y) * wall * smoothstep(0.013, 0.006, near) * (1.0 - smoothstep(0.004, 0.012, px));
	// 台面：杯底留下的水圈和一点擦痕，只在反光里看得出来；圆边被手磨得更亮。
	vec2 cell = floor(world.xz * 1.35);
	vec2 at = world.xz * 1.35 - cell - vec2(0.3) - 0.4 * vec2(hash31(vec3(cell, 1.0)), hash31(vec3(cell, 2.0)));
	float ring = step(0.55, hash31(vec3(cell, 3.0))) * smoothstep(0.016 + px, 0.004, abs(length(at) - 0.085)) * smoothstep(0.25, 0.6, noise31(world * 9.0));
	float smear = smoothstep(0.55, 0.78, noise31(world * vec3(2.3, 1.0, 2.3) + 5.0));
	rough += (0.22 * ring + 0.07 * smear) * (1.0 - wall);
	tint *= 1.0 - 0.10 * ring * (1.0 - wall);
	rough = clamp(rough + 0.05 * wall, 0.05, 0.8);
	return max(tint, vec3(0.0));
}
