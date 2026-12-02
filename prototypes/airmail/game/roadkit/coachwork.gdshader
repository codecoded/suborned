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
    if(lacquer.r>0. && part==5) {
        // The livery shop paints the enamel belt. Porcelain roofs, whitewalls and rubber keep their own finishes.
        paint=mix(paint,lacquer.rgb,.90);
    }
    float rim=1.-clamp(dot(normalize(world_normal),normalize(CAMERA_POSITION_WORLD-pos)),0.,1.);
    if(part<=2 || part==5){
        vec3 r=reflect(normalize(pos-CAMERA_POSITION_WORLD),normalize(world_normal));
        vec2 uv=vec2(atan(r.z,r.x)/TAU+.5,acos(clamp(r.y,-.999,.999))/PI);
        vec3 skyline=textureLod(harbour,uv,part==2?1.1:2.).rgb;
        float horizon=exp(-abs(r.y+.068*r.x-.105)*9.);
        float glaze=part==2?.36:(part==1?.16:.071);
        EMISSION=(skyline*(glaze+.20*rim*rim)+vec3(1.,.93,.81)*horizon*glaze*.65);
        if(part==2) paint*=.75;
    }
    if(part==3){EMISSION=paint*(brakes?1.7:.13);}
    if(part==4){EMISSION=paint*.32;}
    ALBEDO=paint;ROUGHNESS=part==1?.18:part==2?.28:part==5?.24:part==0?.34:.65;
    METALLIC=part==2?.53:part==1?.32:part==5?.23:.04;
}
