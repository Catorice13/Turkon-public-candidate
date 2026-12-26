shader_type spatial;
render_mode cull_back, depth_prepass_alpha;
// 外衣下摆：和身体同一套画法，只是越往下越透。
#define HEM
#include "muye_paint.gdshaderinc"
