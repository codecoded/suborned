shader_type spatial;
render_mode unshaded, blend_add, depth_draw_never, cull_disabled, shadows_disabled;
#include "res://roadkit/crossings/signal.gdshaderinc"
void fragment() {
    int finish = int(UV2.x+.5);
    float power;
    if (finish==9) {
        power = (.014+.17*pow(clamp(1.-UV.y,0.,1.),2.4))*pow(abs(dot(normalize(NORMAL),VIEW)),2.);
    } else if (finish==10) {
        float r = length(vec2(UV.x,1.-UV.y));
        power = .17*pow(clamp(1.-abs(r-.515)/.38,0.,1.),2.);
    } else if (finish==13) {
        float r = length(UV);
        power = stud_lit(UV2.y) ? .19*pow(clamp((1.-r)*2.,0.,1.),2.4)*smoothstep(.46,.53,r) : 0.;
    } else {
        power = stud_lit(UV2.y) ? .19*pow(clamp(1.+UV.y,0.,1.),2.4) : 0.;
    }
    ALBEDO = signal_colour();
    ALPHA = power;
}
