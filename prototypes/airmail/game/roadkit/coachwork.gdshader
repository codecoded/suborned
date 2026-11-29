shader_type spatial;
render_mode cull_disabled;
uniform sampler2D harbour : source_color, filter_linear_mipmap;
uniform bool brakes = false;
uniform vec4 lacquer : source_color = vec4(0.);
varying vec3 pos;
varying vec3 world_normal;
void vertex(){pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;world_normal=MODEL_NORMAL_MATRIX*NORMAL;}
void fragment(){
    int part=int(UV.x*8.);
    vec3 paint=COLOR.rgb;
    if(OUTPUT_IS_SRGB){paint=pow(max(paint,vec3(0.)),vec3(1./2.2));}
    if(lacquer.r>0. && (part==0 || part==5)){
        float value=max(max(paint.r,paint.g),paint.b);
        float ivory=smoothstep(.56,.82,value)*(1.-smoothstep(.22,.48,value-min(min(paint.r,paint.g),paint.b)));
        float belt=1.-smoothstep(1.22,1.58,pos.y);
        paint=mix(paint,lacquer.rgb*(.70+.32*value),ivory*belt*.93);
    }
    if(part==1 || part==2){
        vec3 r=reflect(normalize(pos-CAMERA_POSITION_WORLD),normalize(world_normal));
        vec2 uv=vec2(atan(r.z,r.x)/TAU+.5,acos(clamp(r.y,-1.,1.))/PI);
        paint=mix(paint*.78,textureLod(harbour,uv,1.3).rgb,part==1?.17:.32);
    }
    if(part==3){EMISSION=paint*(brakes?1.7:.13);}
    if(part==4){EMISSION=paint*.32;}
    ALBEDO=paint;ROUGHNESS=part==1?.18:part==2?.28:part==5?.32:.61;
    METALLIC=part==2?.70:part==1?.32:part==5?.23:.04;
}
