shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never;
uniform sampler2D fibres : repeat_enable, filter_linear_mipmap;
uniform bool steam = false;

void fragment() {
    vec3 grain = texture(fibres,UV*.68).rgb-.5;
    if(steam) {
        float height=1.-UV.y;
        float x=UV.x-.5+.085*sin(height*9.-TIME*1.5)*height;
        vec2 drift=vec2(x*.62,UV.y*.54+TIME*.078);
        float ink=texture(fibres,drift).r;
        float wisps=.5+.5*cos(41.*x+3.4*ink+sin(10.*height-2.*TIME));
        float edge=1.-smoothstep(.04,.23+.27*height,abs(x));
        ALBEDO=vec3(1.,.964,.85);
        ALPHA=ink*(.16+.48*wisps)*edge*smoothstep(.01,.27,height)*(1.-smoothstep(.41,.94,height));
    } else {
        float d = length(UV-.5)+grain.r*.036;
        ALBEDO=vec3(.095,.071,.05);
        ALPHA=.63*(1.-smoothstep(.09,.49,d));
    }
}
