shader_type spatial;
render_mode diffuse_lambert;
uniform sampler2D pavers : source_color,filter_linear_mipmap_anisotropic,repeat_enable;
varying vec2 street;
void vertex(){
    street=(MODEL_MATRIX*vec4(VERTEX,1.)).xz;
}
void fragment(){
    vec2 crossing=abs(mod(street-vec2(36.,14.5)+vec2(38.,24.),vec2(76.,48.))-vec2(38.,24.));
    float to_kerb=min(crossing.x-3.25,crossing.y-2.55);
    float aa=max(fwidth(to_kerb),.09);
    vec3 paver=texture(pavers,street*.16).rgb;
    vec3 stone=mix(paver,vec3(.49,.48,.41),.30);
    vec3 road=vec3(.22,.255,.25)*(.88+.32*paver.r);
    vec3 finish=mix(road,stone,smoothstep(-aa,aa,to_kerb));
    float kerb=1.-smoothstep(.07,.07+aa,abs(to_kerb-.15));
    finish=mix(finish,vec3(.68,.65,.54),kerb*.65);
    float rail=min(abs(crossing.y-.67),abs(crossing.y-.78));
    finish=mix(finish,vec3(.29,.35,.35),(1.-smoothstep(.032,.032+aa,rail))*(1.-smoothstep(.1,.9,aa)));
    ALBEDO=finish;
    ROUGHNESS=.89;
}
