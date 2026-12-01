shader_type spatial;
render_mode diffuse_burley, specular_schlick_ggx;
uniform sampler2D atlas : source_color, filter_linear_mipmap_anisotropic, repeat_disable;
uniform sampler2D surface : filter_linear_mipmap, repeat_disable;
uniform sampler2D reflections : source_color, filter_linear_mipmap;
uniform vec2 crossing_walk = vec2(0.);
#include "res://records/window_rooms.gdshaderinc"
varying vec3 pos;
varying vec3 facing;
void vertex() {
    pos=(MODEL_MATRIX*vec4(VERTEX,1.)).xyz;
    facing=MODEL_NORMAL_MATRIX*NORMAL;
}
void fragment() {
    int k=clamp(int(UV2.x*16.),0,15);
    int circuit=int(UV2.y*16.);
    vec2 st=UV;
    if(k==9){st*=vec2(.43,.34);}
    if(k==8){st*=.55;}
    vec2 tile=vec2(float(k%4),float(k/4))*.25+.0015+fract(st)*.247;
    vec2 dx=dFdx(st)*.247,dy=dFdy(st)*.247;
    vec3 base=textureGrad(atlas,tile,dx,dy).rgb;
    vec3 detail=textureGrad(surface,tile,dx,dy).rgb;
    if(k==9 || k==1){
        vec3 reflected=reflect(normalize(pos-CAMERA_POSITION_WORLD),normalize(facing));
        vec2 env=vec2(atan(reflected.z,reflected.x)/TAU+.5,acos(clamp(reflected.y,-1.,1.))/PI);
        base=mix(base,textureLod(reflections,env,1.7).rgb,k==9?.27:.25);
    }
    bool bay_glass=k==9 && circuit==14 && -UV.y>4.35 && -UV.y<16.3;
    float room_weight=1.-smoothstep(52.,95.,distance(pos,CAMERA_POSITION_WORLD));
    if(bay_glass && room_weight>.001){
        vec3 normal=normalize(facing);
        vec3 eye=normalize(CAMERA_POSITION_WORLD-pos);
        float floor_index=floor((-UV.y-4.43)/3.12);
        vec2 bay=vec2(-UV.x/3.01,(-UV.y-4.495-floor_index*3.12)/1.98);
        float glow;
        vec3 rooms=room_view(eye,normal,bay,vec2(floor(bay.x),floor_index),glow);
        float light_bank=mod(floor(bay.x)+floor_index*2.,5.);
        float show=room_weight*smoothstep(.04,.63,dot(normal,eye))*mix(.34,.74,step(1.5,light_bank));
        base=mix(base,rooms,show);
        EMISSION=rooms*glow*show;
    }
    if(k==15 && circuit>=3){
        // These display windows are sealed. Use the same recessed room as the
        // upper storeys, with its front furniture silhouetted against the rear.
        vec3 n=normalize(facing),eye=normalize(CAMERA_POSITION_WORLD-pos);
        base=vec3(.14,.23,.24);
        if(room_weight>.001){
            float glow;
            vec3 room=room_view(eye,n,clamp(vec2(UV.x,1.-UV.y),.001,.999),
                                vec2(mod(float(circuit-3),4.),0.),glow);
            float show=room_weight*mix(.42,.86,smoothstep(.06,.68,dot(n,eye)));
            base=mix(base,room,show);
            EMISSION=room*glow*show;
        }
    }
    if(circuit>0 && (k==11 || k==4)){
        float walk=circuit==1?crossing_walk.x:crossing_walk.y;
        base=mix(vec3(.88,.44,.16),vec3(.49,.89,.72),walk)*(.78+.22*base);
        EMISSION=base*.35;
    }else if(k==4 || k==11){EMISSION=base*(k==11?.33:.13);}
    ALBEDO=base;
    METALLIC=k==1?.66:k==6?.40:(k==9 || k==2 || k==12)?.20:.025;
    ROUGHNESS=bay_glass?mix(.20,.30,detail.b):detail.b;
    NORMAL_MAP=vec3(detail.rg,1.);
    NORMAL_MAP_DEPTH=.56;
}
