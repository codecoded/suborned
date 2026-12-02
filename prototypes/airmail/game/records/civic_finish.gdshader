shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D finishes : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D relief : filter_linear_mipmap, repeat_disable;
uniform sampler2D streets : source_color, filter_linear_mipmap, repeat_enable;
#include "res://records/window_rooms.gdshaderinc"
#include "res://records/wall_scuffs.gdshaderinc"
uniform bool occupied_office=false;
varying vec3 pos;
varying vec3 facing;
void vertex() {
    pos=(MODEL_MATRIX*vec4(VERTEX,1.0)).xyz;
    facing=MODEL_NORMAL_MATRIX*NORMAL;
}
float joint(float x) {
    float width=clamp(fwidth(x),.002,.35);
    float edge=.5-abs(fract(x)-.5);
    return (1.0-smoothstep(.002,.002+width,edge))*(1.0-smoothstep(.13,.35,width));
}
uniform bool interior_open=false;
uniform vec3 room_aim=vec3(0.);
void fragment() {
    if(interior_open && pos.y>.75){
        vec3 toward=room_aim-CAMERA_POSITION_WORLD;
        float reach=max(.01,length(toward));
        vec3 ray=toward/reach;
        vec3 relative=pos-CAMERA_POSITION_WORLD;
        float depth=dot(relative,ray);
        if(depth>0. && depth<reach+1.8 && length(relative-depth*ray)<2.5+.17*depth){discard;}
    }
    int kind=clamp(int(UV2.x*16.0),0,15);
    vec3 n=normalize(facing);
    vec2 wall=abs(n.z)>abs(n.x)?pos.xy:vec2(pos.z,pos.y);
    vec2 plane=abs(n.y)>.68?pos.xz:wall;
    bool mapped=(kind==8 || kind==9 || kind==10);
    vec2 uv=mapped?UV:plane*.47;
    vec2 base=vec2(float(kind%4),float(kind/4))*.25;
    vec2 sample_uv=base+.001+fract(uv)*.248;
    vec2 dx=dFdx(uv)*.248,dy=dFdy(uv)*.248;
    vec3 tint=COLOR.rgb;
    if(OUTPUT_IS_SRGB){tint=pow(max(tint,vec3(0.)),vec3(1./2.2));}
    vec3 albedo=textureGrad(finishes,sample_uv,dx,dy).rgb*tint;
    vec3 surface=textureGrad(relief,sample_uv,dx,dy).rgb;
    float rough=surface.b;
    float metal=.03;
    if(kind==0){
        vec2 coursing=vec2(plane.x/1.24,plane.y/.64);
        coursing.x+=mod(floor(coursing.y),2.)*.5;
        albedo*=.92-max(joint(coursing.x),joint(coursing.y))*.115;
    }
    if(kind==2 || kind==3){metal=kind==2?.64:.76;}
    if(kind==1 || kind==6 || kind==11){metal=.18;}
    if(kind==7 || kind==3 || kind==15){
        vec3 eye=normalize(pos-CAMERA_POSITION_WORLD);
        vec3 r=reflect(eye,n);
        vec2 envuv=vec2(atan(r.z,r.x)/TAU+.5,acos(clamp(r.y,-1.,1.))/PI);
        vec3 reflection=textureLod(streets,envuv,kind==7?1.9:1.2).rgb;
        float rim=pow(1.-abs(dot(-eye,n)),2.);
        if(kind==7){
            albedo=mix(albedo*.54,reflection*vec3(.79,.89,.90),.32+rim*.24);
            albedo*=.84+.16*smoothstep(.08,.5,fract(pos.y/3.15));
            if(occupied_office && distance(pos,CAMERA_POSITION_WORLD)<95. && pos.y>4.8 && pos.y<15.1 && abs(n.y)<.15){
                float along=abs(n.z)>abs(n.x)?pos.x*sign(n.z):-pos.z*sign(n.x);
                vec2 bay=vec2(along/2.75,(pos.y-.42)/3.18);
                float glow;
                vec3 room=room_view(-eye,n,bay,floor(bay),glow);
                float strength=.63*smoothstep(.06,.68,dot(-eye,n))*(1.-smoothstep(56.,95.,distance(pos,CAMERA_POSITION_WORLD)));
                albedo=mix(albedo,room,strength);
                EMISSION=room*glow*strength;
            }
            metal=.36;
        }else{
            albedo=mix(albedo,reflection,kind==15?.42:.34);
            if(kind==15){
                metal=.21;
                // The flat surface and the vertical spouts share a finish, but only the basin ripples.
                if(n.y>.70){
                    vec2 water=pos.xz-vec2(-57.5,-14.);
                    float radius=length(water);
                    float phase=radius*16.-TIME*2.25;
                    float band=(1.-smoothstep(.45,2.6,fwidth(phase)));
                    vec2 wave=water/max(radius,.05)*cos(phase)*.046*band;
                    wave+=vec2(sin(water.y*6.8+TIME*1.3),cos(water.x*5.2-TIME))*.018;
                    vec3 bent=normalize(n+vec3(wave.x,0.,wave.y));
                    vec3 rr=reflect(eye,bent);
                    vec2 uv_r=vec2(atan(rr.z,rr.x)/TAU+.5,acos(clamp(rr.y,-1.,1.))/PI);
                    vec3 sky=textureLod(streets,uv_r,1.4).rgb;
                    albedo=mix(albedo*vec3(.68,.95,.86),sky,.20+.36*rim);
                    albedo+=vec3(.025,.052,.042)*pow(.5+.5*cos(phase),6.)*band;
                    NORMAL=normalize(mat3(VIEW_MATRIX)*bent);
                    rough=.16;
                }
            }
        }
    }
    if(kind==13){
        albedo=mix(albedo,max(albedo,vec3(.064,.103,.039)),.69);
        if(tint.r>tint.g*1.24){
            float group=.5+.5*sin(pos.x*1.79+pos.z*.83);
            vec3 bloom=mix(vec3(.83,.38,.245),vec3(.98,.76,.39),smoothstep(.31,.70,group));
            albedo=mix(albedo,bloom,.68);
        }
    }
    if(kind==12){EMISSION=albedo*.46;}
    if(scuff_centre.w>0.) wall_contact(pos,n,kind==0,albedo,rough);
    ALBEDO=albedo;
    ROUGHNESS=rough;
    METALLIC=metal;
    NORMAL_MAP=vec3(surface.rg,1.);
    NORMAL_MAP_DEPTH=(kind==0 || kind==14)?.26:.085;
}
