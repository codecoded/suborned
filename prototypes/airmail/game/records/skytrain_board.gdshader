shader_type spatial;
uniform sampler2D railway_print : source_color,filter_linear_mipmap_anisotropic,repeat_disable;
uniform vec4 clock_hands=vec4(0.,1.,0.,1.);
float hand(vec2 p,vec2 axis,float reach,float width){
    vec2 q=p-axis*clamp(dot(p,axis),-.09,reach);
    return 1.-smoothstep(width,width+max(fwidth(p.x),fwidth(p.y)),length(q));
}
void fragment(){
    vec3 enamel=texture(railway_print,UV).rgb;
    if(UV.x>.75){
        vec2 p=(UV*1024.-vec2(896.,128.))/109.*vec2(1.,-1.);
        float hands=max(hand(p,clock_hands.xy,.48,.034),hand(p,clock_hands.zw,.76,.023));
        enamel=mix(enamel,vec3(.065,.078,.093),hands);
    }
    ALBEDO=enamel; ROUGHNESS=.38; METALLIC=.08;
}
