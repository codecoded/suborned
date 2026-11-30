shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back;
varying flat int foam;
void vertex() { foam=int(UV2.x+.5); }
void fragment() {
    float fresnel=pow(1.-clamp(abs(dot(normalize(NORMAL),normalize(VIEW))),0.,1.),3.);
    float flow=.5+.5*sin(UV.x*52.-TIME*8.);
    float bead=pow(.5+.5*sin(UV.x*19.-TIME*6.64),6.);
    if (foam==1) {
        float r=length(UV-.5)*2.;
        ALBEDO=vec3(.68,.84,.73);
        ALPHA=.36*(.45+.55*(.5+.5*sin(r*20.-TIME*6.)))*clamp((1.-r)*3.,0.,1.);
    } else {
        ALBEDO=vec3(.59,.78,.83)*(.90+.10*flow+.20*bead);
        ALPHA=.43+.21*fresnel+.11*bead;
    }
    ROUGHNESS=.16;
    SPECULAR=.86;
}
