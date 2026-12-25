// 虚化的计算部分：离镜头比人更近、又正好盖在人身上的地方，返回 0 到 1，1 是虚化得最厉害的正中间。
// 数值由 see_through.gd 每个画面步写进材质。任何着色器都可以引用它，用法见 solid.gdshader 和 faded.gdshader。
const int SEE_MOST = 12;
// 影子里、反射探头里不开洞：带这个层的镜头是反射探头，不是玩家的镜头。
const uint SEE_MIRROR_LAYER = 1024u;

// xyz 是要露出来的人（胸口位置），w 是强度。
uniform vec4 see_spots[12];
// 椭圆的半宽、半高（米）；z 是中间全虚的部分占多大；w 是脚在 see_spots 下面多少米。
uniform vec4 see_reach[12];
// 哪个方向算“在人前面”：平常就是朝镜头，乘扶梯时是朝镜头那一侧的墙，这样身后的墙不会跟着变淡。
uniform vec4 see_front[12];
uniform int see_count = 0;
// w 为 0 时 xyz 是指向镜头的方向（正交镜头），为 1 时是镜头位置（透视镜头）。
uniform vec4 see_eye = vec4(0.0, 0.0, 1.0, 0.0);
uniform vec3 see_up = vec3(0.0, 1.0, 0.0);

// 墙和柱子传 false；地面和楼板传 true，这样自己站的那一层不会变淡。
float see_through(vec3 at, bool is_floor) {
	float most = 0.0;
	for (int i = 0; i < min(see_count, SEE_MOST); i++) {
		vec3 spot = see_spots[i].xyz;
		vec3 away = at - spot;
		vec3 eye = normalize(see_eye.xyz - spot * see_eye.w);
		float ahead = dot(away, eye);
		vec3 side = away - eye * ahead;
		float up = dot(side, see_up);
		float across = length(side - see_up * up);
		float r = length(vec2(across / see_reach[i].x, up / see_reach[i].y));
		float here = (1.0 - smoothstep(see_reach[i].z, 1.0, r)) * smoothstep(0.15, 0.6, dot(away, see_front[i].xyz)) * see_spots[i].w;
		// 楼板比脚高才会挡住人；自己脚下和更低的地面永远是实的。
		if (is_floor) here *= smoothstep(0.10, 0.45, away.y + see_reach[i].w) * smoothstep(0.25, 0.9, ahead);
		most = max(most, here);
	}
	return most;
}

// 虚化以后还留多少。keep 是这种表面平常的残留；正好叠在人身上的那一小圈再淡掉大半，
// 几层灯带、压条叠在一起也不会把人糊住，圈外的轮廓照旧。
float see_keep(vec3 at, float keep) {
	float body = 0.0;
	for (int i = 0; i < min(see_count, SEE_MOST); i++) {
		vec3 away = at - see_spots[i].xyz;
		vec3 eye = normalize(see_eye.xyz - see_spots[i].xyz * see_eye.w);
		vec3 side = away - eye * dot(away, eye);
		float up = dot(side, see_up);
		float r = length(vec2(length(side - see_up * up) / 0.95, up / 1.35));
		body = max(body, (1.0 - smoothstep(0.55, 1.0, r)) * see_spots[i].w);
	}
	return clamp(keep, 0.0, 1.0) * (1.0 - 0.85 * body);
}
