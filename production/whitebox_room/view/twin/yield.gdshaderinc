// 给玩家、敌人和出招的地方让路：(x, z, 半径, 几成)。由 lilies.gd 每步给。
uniform vec4 clear_of[24];

float yielding(vec2 p) {
	float most = 0.0;
	for (int i = 0; i < 24; i++) {
		most = max(most, clear_of[i].w * (1.0 - smoothstep(clear_of[i].z * 0.72, clear_of[i].z, distance(p, clear_of[i].xy))));
	}
	return most;
}
