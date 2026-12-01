shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
#include "res://records/architectural_finish.gdshaderinc"

varying vec3 world;
varying vec3 normal_world;
void vertex(){
    world=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    normal_world=normalize(MODEL_NORMAL_MATRIX*NORMAL);
}
float bar(float x,float halfsize){
    float aa=max(fwidth(x),.0001);
    return (1.-smoothstep(halfsize,halfsize+aa,abs(fract(x+.5)-.5)))*(1.-smoothstep(.28,.71,aa));
}
void fragment(){
    int finish=int(UV2.x*16.);
    vec3 n=normalize(normal_world);
    vec3 colour=vec3(.83,.74,.57);
    float metal=.07,rough=.52;
    vec3 glow=vec3(0.);
    if(finish==9){
        float u=UV.x/2.52;
        float floor_id=floor(world.y/3.42);
        float room=fract(sin(dot(floor(vec2(u,floor_id)),vec2(13.7,29.2)))*751.65);
        float warm=smoothstep(.65,.89,room);
        float sky=dot(n,normalize(vec3(-.58,.22,.78)))*.5+.5;
        colour=mix(vec3(.076,.18,.20),vec3(.26,.44,.45),sky);
        colour=mix(colour,vec3(.66,.46,.27),warm*.56);
        float rail=max(bar(world.y/3.42,.095),.67*bar(u,.042));
        colour=mix(colour,vec3(.71,.66,.52),rail*.77);
        glow=vec3(.19,.095,.023)*warm*(1.-rail);
        metal=.22;rough=.31;
    }else if(finish==8 && UV2.y>.07){
        colour=vec3(.81,.73,.59);rough=.51;metal=.035;
    }else if(finish==15){
        // Porcelain gores and fine tile joints follow the globe. Keep the long glancing highlight.
        float latitude=UV.y/2.15;
        float tile=max(bar(latitude,.013),bar(UV.x*144.+.5*mod(floor(latitude),2.),.012));
        colour=mix(vec3(.80,.727,.596),vec3(.68,.596,.469),tile*.12);
        rough=.30; metal=.115;
    }else if(finish==11){
        colour=vec3(.90,.64,.28);metal=.51;rough=.30;glow=vec3(.09,.048,.008);
    }else if(finish==1){
        colour=vec3(.66,.71,.68);metal=.52;rough=.29;
    }else if(finish==2 || finish==14){
        colour=finish==2?vec3(.12,.39,.40):vec3(.66,.28,.18);
        metal=.23;rough=.38;
    }else{
        float joint=bar(world.y/3.42,.014)*step(.67,1.-abs(n.y));
        colour*=1.-.16*joint;
    }
    if (finish!=9) {
        int stock=finish==11 ? 5 : finish==1 ? 4 : finish==15 || finish==2 || finish==14 ? 0 : 6;
        vec3 dye,shaped,reflected;
        float surface_rough,surface_metal;
        clad_surface(world,n,normalize(CAMERA_POSITION_WORLD-world),colour,stock,1.,vec2(-1.),
            dye,shaped,surface_rough,surface_metal,reflected);
        colour=dye;
        rough+=surface_rough-(stock==0?.46:stock==6?.71:.32);
        glow+=reflected*.24;
        NORMAL=normalize(mat3(VIEW_MATRIX)*shaped);
    }
    ALBEDO=colour;EMISSION=glow;METALLIC=metal;ROUGHNESS=rough;
}
