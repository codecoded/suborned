shader_type spatial;
render_mode cull_disabled, diffuse_lambert_wrap, specular_schlick_ggx;

uniform sampler2D nursery : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
varying flat int finish;
varying float leaf_tone;
varying vec3 leaf_normal;

void vertex(){
    finish=int(UV2.x*16.);
    leaf_tone=UV2.y;
    if(finish==0){
        bool trailing=UV.y>.398;
        float weight=trailing ? clamp((UV.y-.40)/.39,0.,1.) : clamp((.39-UV.y)/.39,0.,1.);
        vec3 world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
        float breeze=.027*sin(TIME*1.37+dot(world.xz,vec2(.67,.36)))+.011*sin(TIME*2.1+world.y*.8);
        VERTEX.xz+=vec2(1.,.41)*breeze*weight;
    }
    leaf_normal=normalize(MODELVIEW_NORMAL_MATRIX*NORMAL);
}

void fragment(){
    vec4 stock=texture(nursery,UV);
    bool leaf=finish==0;
    ALPHA=leaf ? stock.a : 1.;
    ALPHA_SCISSOR_THRESHOLD=.37;
    vec3 ink=stock.rgb;
    if(leaf){
        NORMAL=normalize(leaf_normal);
        ink*=mix(vec3(.69,.83,.79),vec3(.97,1.035,1.02),leaf_tone);
        BACKLIGHT=ink*vec3(.16,.23,.12);
    }
    ALBEDO=ink;
    ROUGHNESS=leaf ? .68 : (finish==2 ? .31 : (finish==5 ? .37 : .84));
    METALLIC=finish==2 ? .72 : 0.;
}
