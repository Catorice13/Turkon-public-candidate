shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
void fragment(){vec2 p=2.0*(UV-vec2(0.5));float d=length(p);ALBEDO=vec3(.13,.18,.15);ALPHA=(1.0-smoothstep(.22,1.,d))*.36;}
