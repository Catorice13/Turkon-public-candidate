shader_type spatial;
render_mode unshaded, cull_disabled, depth_draw_never, shadows_disabled;

uniform float half_run = 0.0;
uniform float radius = 0.84;
uniform float readiness = 0.0;
uniform bool locked = false;
uniform int mark_style = 0;

void fragment(){
    vec2 meters = (UV - .5) * vec2(2.0 * radius, 2.0 * (half_run + radius));
    meters.y = sign(meters.y) * max(0.0, abs(meters.y) - half_run);
    float d = length(meters) / radius;
    float ink = sin(UV.x * 81.0 + 2.0 * cos(UV.y * 37.0));
    float rim = smoothstep(.81, .96, d) * (1.0 - smoothstep(.97, 1.0, d));
    float fill = (1.0 - smoothstep(.89, .96, d));
    float core = smoothstep(0.0, .90, readiness);
    vec3 dry = vec3(.48,.12,.08);
    vec3 hot = locked ? vec3(1.0,.33,.19) : vec3(.96,.26,.15);
    ALBEDO = mix(dry, hot, .15 + .77 * core);
    ALPHA = (.12 + .68 * core + (locked ? .13 : 0.0)) * rim * (.89 + .11 * ink) +
        (.035 + .22 * core) * fill * (.90 + .10 * ink);
    if (mark_style != 0) {
        float stroke = smoothstep(.925,.963,d)*(1.-smoothstep(.982,1.,d));
        float accent = 0.;
        if (mark_style == 1) {
            // The landing ring closes toward its fixed center when the bun leaves the floor.
            float angle = atan(meters.y,meters.x+.00001);
            float nib = smoothstep(.55,.97,cos(angle*4.));
            accent = nib*smoothstep(.69,.89,d)*(1.-smoothstep(.89,.96,d));
            accent += (locked ? .78 : .48)*(1.-smoothstep(.012,.042,abs(d-(.88-.51*core))));
        } else {
            accent = .36*rim;
        }
        ALBEDO = mix(vec3(.63,.13,.075),vec3(.96,.26,.12),core);
        ALPHA = clamp((.023+.064*core)*fill + (.52+.4*core)*stroke + accent,0.,.97);
    }
}

